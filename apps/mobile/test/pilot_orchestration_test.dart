import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/blob_transport.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart' show ApiException;
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/crypto/group_sender_key.dart';
import 'package:tokengate_mobile/core/session/message_codec.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// LOCAL PILOT orkestrasyonu — owner ELLE onaylar + guest waiting-status poll ile
// iki taraf uçtan uca E2EE'ye ulaşır. Fake API + replay yapan fake gateway
// (local-pilot-server davranışını aynalar: key_bundle join-order replay). GERÇEK crypto.
// ─────────────────────────────────────────────────────────────────────────────

/// Fake API: owner approve → guest poll akışını simüle eder.
class _FakePilotApi implements TokenGateApi {
  bool approved = false;

  /// Son createMedia çağrısında bildirilen alıcı sayısı (grup view-once kanıtı).
  int lastExpectedOpens = 1;

  @override
  Future<CreateRoomResult> createRoom({
    required String mode,
    required String ownerPublicKey,
    required int maxMembers,
  }) async =>
      CreateRoomResult(
        roomId: 'room-1',
        token: 'tg_TOKEN',
        qr: 'tokengate://join?t=tg_TOKEN',
        ownerJwt: 'owner.jwt',
        ownerMemberId: 'owner',
        maxMembers: maxMembers,
      );

  @override
  Future<bool> leave({required String roomId, required String memberJwt}) async => true;

  @override
  Future<JoinResult> join({required String token, required String publicKey}) async =>
      const JoinResult(
        candidateId: 'cand-1',
        roomId: 'room-1',
        waitingJwt: 'waiting.jwt',
        status: 'waiting',
      );

  @override
  Future<List<WaitingCandidate>> listWaiting({
    required String roomId,
    required String memberJwt,
  }) async =>
      approved ? const [] : const [WaitingCandidate('cand-1', 'guestPk')];

  @override
  Future<ApproveResult> approve({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    approved = true;
    return const ApproveResult(
      memberId: 'guest',
      roomId: 'room-1',
      role: 'participant',
      memberJwt: 'guest.jwt',
      roomState: 'active',
    );
  }

  bool rejected = false;

  @override
  Future<void> reject({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    rejected = true;
  }

  @override
  Future<void> removeMember({
    required String roomId,
    required String memberId,
    required String memberJwt,
  }) async {}

  @override
  Future<WaitingOutcome> pollWaitingStatus({
    required String roomId,
    required String candidateId,
    required String waitingJwt,
  }) async {
    if (rejected) return const WaitingRejected();
    if (!approved) return const WaitingPending();
    return const WaitingApproved(ApprovedMembership(
      memberId: 'guest',
      memberJwt: 'guest.jwt',
      role: 'participant',
      roomState: 'active',
    ));
  }

  @override
  Future<void> endRoom({required String roomId, required String ownerJwt}) async {}

  @override
  Future<TurnCredentials?> getTurnCredentials({
    required String roomId,
    required String memberJwt,
  }) async =>
      null;

  // Faz 6.13 — view-once medya: in-memory upload session + tek-kez açılış.
  int _mediaSeq = 0;
  final Set<String> _openedMedia = {};

  @override
  Future<MediaCreateResult> createMedia({
    required String roomId,
    required String memberJwt,
    required int sizeBytes,
    required String contentType,
    int ttlSec = 300,
    bool viewOnce = true,
    int expectedOpens = 1,
  }) async {
    lastExpectedOpens = expectedOpens;
    final id = 'media-${_mediaSeq++}';
    return MediaCreateResult(
      mediaId: id,
      storageRef: 'blob/$id',
      uploadUrl: 'mock://put/$id',
    );
  }

  @override
  Future<MediaOpenResult> openMedia({
    required String mediaId,
    required String memberJwt,
  }) async {
    if (!_openedMedia.add(mediaId)) {
      throw ApiException(403, 'forbidden'); // view-once: ikinci açılış reddi
    }
    return MediaOpenResult(mediaId: mediaId, downloadUrl: 'mock://get/$mediaId', expiresInSec: 60);
  }
}

/// Replay yapan fake gateway — local-pilot-server ile aynı join-order davranışı:
/// yeni üye auth olunca diğer üyelerin son key_bundle'ı ona replay edilir.
class _ReplayGateway {
  final Map<String, _FakeWs> _members = {};
  final Map<String, String> _lastBundle = {}; // memberId → peer_key_bundle frame
  // TEST: son ODA-İÇİ YAYIN (grup) msg zarfı — PCS lock-out doğrulamasında kullanılır.
  Map<String, dynamic>? lastBroadcastEnv;

  void register(String id, _FakeWs t) => _members[id] = t;

  String? _peerOf(String id) {
    for (final k in _members.keys) {
      if (k != id) return k;
    }
    return null;
  }

  void handle(String fromId, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    switch (j['t']) {
      case 'auth':
        final role = fromId == 'owner' ? 'owner' : 'participant';
        _members[fromId]?._deliver(jsonEncode({'t': 'auth_ok', 'memberId': fromId, 'role': role}));
        // Replay: diğer üyelerin son key_bundle'ını yeni üyeye ilet.
        for (final entry in _lastBundle.entries) {
          if (entry.key != fromId) _members[fromId]?._deliver(entry.value);
        }
      case 'key_bundle':
        final frame = jsonEncode({
          't': 'peer_key_bundle',
          'memberId': fromId,
          'identityPub': j['identityPub'],
          'identitySignPub': j['identitySignPub'],
          'ephPub': j['ephPub'],
          'ephPubSig': j['ephPubSig'],
        });
        _lastBundle[fromId] = frame;
        // Grup: bundle TÜM diğer üyelere yayınlanır (gerçek relay davranışı).
        for (final k in _members.keys) {
          if (k != fromId) _members[k]?._deliver(frame);
        }
      case 'msg':
        // Faz 6.17: `to` verilirse yalnız hedefe; yoksa oda-içi yayın.
        final to = j['to'] as String?;
        final frame = jsonEncode({'t': 'msg', 'env': j['env']});
        if (to != null) {
          _members[to]?._deliver(frame);
        } else {
          // Oda-içi YAYIN (grup sender-key mesajı) — test doğrulaması için sakla.
          lastBroadcastEnv = j['env'] as Map<String, dynamic>;
          for (final k in _members.keys) {
            if (k != fromId) _members[k]?._deliver(frame);
          }
        }
      case 'media_offer':
        // Gerçek relay medya teklifini ODAYA yayınlar. Sahte tek peer'a gönderirse
        // grup medyası yalnız testte bozuk görünür — sözleşme kayması deseninin ta kendisi.
        final mediaFrame = jsonEncode({
          't': 'media_offer',
          'from': fromId,
          'mediaId': j['mediaId'],
          'storageRef': j['storageRef'],
          'env': j['env'],
        });
        var delivered = 0;
        for (final k in _members.keys) {
          if (k != fromId) {
            _members[k]?._deliver(mediaFrame);
            delivered++;
          }
        }
        // 2.5 — gerçek gateway gibi: cid'li teklife gönderene teslim onayı (cid alıcıya gitmez).
        final cid = j['cid'] as String?;
        if (cid != null) {
          _members[fromId]
              ?._deliver(jsonEncode({'t': 'msg_ack', 'cid': cid, 'delivered': delivered}));
        }
      case 'media_opened':
        final peer = _peerOf(fromId);
        if (peer != null) {
          _members[peer]?._deliver(
              jsonEncode({'t': 'media_opened', 'from': fromId, 'mediaId': j['mediaId']}));
        }
    }
  }
}

class _FakeWs implements WsTransport {
  final String memberId;
  final _ReplayGateway gateway;
  final _in = StreamController<String>.broadcast();
  _FakeWs(this.memberId, this.gateway) {
    gateway.register(memberId, this);
  }
  void _deliver(String frame) {
    if (!_in.isClosed) _in.add(frame);
  }
  @override
  Stream<String> get incoming => _in.stream;
  @override
  void send(String frame) => gateway.handle(memberId, frame);
  @override
  Future<void> close() async {
    if (!_in.isClosed) await _in.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('tokengate/capture_guard'),
      (call) async => true,
    );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tokengate/capture_guard'), null);
  });

  test('owner auto-approve + guest poll → her iki taraf active + E2EE mesaj', () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final ownerSelf = await SelfKeys.generate();
    final guestSelf = await SelfKeys.generate();
    const fastPoll = Duration(milliseconds: 10);

    final owner = SessionController(
      api: api,
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWs('owner', gateway)),
      pollInterval: fastPoll,
      now: () => 1700,
    );
    final guest = SessionController(
      api: api,
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWs('guest', gateway)),
      pollInterval: fastPoll,
      now: () => 1700,
    );

    // OWNER: bağlan + lobiyi izle. GUEST: token ile katıl + onay poll'u.
    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await guest.joinAndAwaitApproval('tg_TOKEN');
    // Onay artık OTOMATİK DEĞİL — owner elle onaylar (davet token'ı tek başına yetmez).
    await owner.approveCandidate('cand-1');

    // Poll/approve timer'larının + WS event akışının tamamlanması için birkaç tur pompa.
    for (var i = 0; i < 40 && !(owner.peerConnected && guest.peerConnected); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await pumpEventQueue();
    }

    expect(owner.phase, SessionPhase.active, reason: 'owner active olmalı');
    expect(guest.phase, SessionPhase.active, reason: 'guest active olmalı (replay ile owner bundle aldı)');
    expect(owner.peerConnected, isTrue);
    expect(guest.peerConnected, isTrue);
    expect(api.approved, isTrue);

    // E2EE mesaj: owner → guest.
    await owner.sendText('gizli teklif');
    await pumpEventQueue();
    expect(guest.messages.any((m) => m.text == 'gizli teklif' && !m.mine), isTrue);

    // guest → owner.
    await guest.sendText('kabul');
    await pumpEventQueue();
    expect(owner.messages.any((m) => m.text == 'kabul' && !m.mine), isTrue);

    await owner.dispose();
    await guest.dispose();
  });

  test(
      'view-once medya E2E: owner gönderir → guest bir kez açar → ikinci açılış reddedilir',
      () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final blobs = FakeBlobTransport(); // paylaşımlı in-memory depo (pilot storage taklidi)
    final ownerSelf = await SelfKeys.generate();
    final guestSelf = await SelfKeys.generate();
    const fastPoll = Duration(milliseconds: 10);

    final owner = SessionController(
      api: api,
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWs('owner', gateway)),
      blobTransport: blobs,
      pollInterval: fastPoll,
      now: () => 1700,
    );
    final guest = SessionController(
      api: api,
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWs('guest', gateway)),
      blobTransport: blobs,
      pollInterval: fastPoll,
      now: () => 1700,
    );

    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await guest.joinAndAwaitApproval('tg_TOKEN');
    // Onay artık OTOMATİK DEĞİL — owner elle onaylar (davet token'ı tek başına yetmez).
    await owner.approveCandidate('cand-1');
    for (var i = 0; i < 40 && !(owner.peerConnected && guest.peerConnected); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await pumpEventQueue();
    }
    expect(owner.phase, SessionPhase.active);
    expect(guest.phase, SessionPhase.active);

    // GÖNDER: metadata'lı PNG — EXIF/metadata strip zorunlu (tEXt atılmalı).
    final png = _pngWithMetadata();
    final sent = await owner.sendViewOnceImage(png, 'image/png');
    expect(sent, isTrue);
    // 2.5: kart, sunucu teslim onayı (msg_ack) gelene dek "gönderiliyor"dur.
    expect(owner.outgoingMedia.single.status, OutgoingMediaStatus.sending);

    await pumpEventQueue();
    expect(owner.outgoingMedia.single.status, OutgoingMediaStatus.sent);
    expect(guest.pendingMedia, hasLength(1), reason: 'media_offer guest\'e ulaşmalı');
    final incoming = guest.pendingMedia.single;
    expect(incoming.mimeType, 'image/png');
    expect(incoming.mediaKeyB64, isNotNull, reason: 'media key E2EE zarftan çözülmeli');

    // AÇ (1. kez): düz baytlar döner; metadata chunk'ı STRIP edilmiş olmalı.
    final plain = await guest.openIncomingMedia(incoming);
    expect(plain, isNotNull);
    expect(_containsAscii(plain!, 'SECRETMETA'), isFalse,
        reason: 'tEXt metadata şifrelemeden ÖNCE atılmış olmalı (H10)');
    expect(guest.pendingMedia, isEmpty);

    // Gönderen 'opened' bildirimi almalı (içeriksiz).
    await pumpEventQueue();
    expect(owner.outgoingMedia.single.status, OutgoingMediaStatus.opened);

    // AÇ (2. kez): server tek-kez claim'i reddeder → null + içeriksiz kod.
    final second = await guest.openIncomingMedia(incoming);
    expect(second, isNull);
    expect(guest.errorCode, 'media_consumed');

    await owner.dispose();
    await guest.dispose();
  });

  test(
      'süreli mesajlar: owner politikası guest\'e geçer; mesajlar iki tarafta da silinir',
      () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final ownerSelf = await SelfKeys.generate();
    final guestSelf = await SelfKeys.generate();
    const fastPoll = Duration(milliseconds: 10);

    // Kontrol edilebilir saat: prune karşılaştırması _now() üzerinden yapılır.
    var nowMs = 1000000;

    final owner = SessionController(
      api: api,
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWs('owner', gateway)),
      pollInterval: fastPoll,
      now: () => nowMs,
    )
      ..messageTtlSec = 1; // 1 sn'lik süreli mesaj politikası (oda süresi YOK)
    final guest = SessionController(
      api: api,
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWs('guest', gateway)),
      pollInterval: fastPoll,
      now: () => nowMs,
    );

    await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
    await guest.joinAndAwaitApproval('tg_TOKEN');
    // Onay artık OTOMATİK DEĞİL — owner elle onaylar (davet token'ı tek başına yetmez).
    await owner.approveCandidate('cand-1');
    for (var i = 0; i < 40 && !(owner.peerConnected && guest.peerConnected); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await pumpEventQueue();
    }
    expect(owner.phase, SessionPhase.active);
    expect(guest.phase, SessionPhase.active);
    await pumpEventQueue();

    // Politika E2EE mesajıyla guest'e geçmiş olmalı (yalnız mesaj TTL'i + kapasite).
    expect(guest.messageTtlSec, 1, reason: 'guest owner politikasını devralmalı');

    // Owner süreli mesaj gönderir → iki tarafta da görünür (guest'te chat mesajı olarak).
    await owner.sendText('bu mesaj kaybolacak');
    await pumpEventQueue();
    expect(guest.messages.where((m) => m.text == 'bu mesaj kaybolacak'), hasLength(1));
    expect(owner.messages, hasLength(1));

    // Saati 1.5 sn ilerlet → prune timer'ın (1 sn tik, gerçek zaman) çalışmasını bekle.
    nowMs += 1500;
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    await pumpEventQueue();
    expect(owner.messages, isEmpty, reason: 'süreli mesaj gönderende silinmeli');
    expect(guest.messages, isEmpty, reason: 'süreli mesaj alıcıda silinmeli');

    await owner.dispose();
    await guest.dispose();
  });

  test(
      'GRUP (Faz 6.17): 3 üye pairwise E2EE — herkes herkese; medya grup\'ta kapalı',
      () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final blobs = FakeBlobTransport();
    final selves = [
      await SelfKeys.generate(),
      await SelfKeys.generate(),
      await SelfKeys.generate(),
    ];
    final ids = ['owner', 'guestA', 'guestB'];
    final members = <SessionController>[];
    for (var i = 0; i < 3; i++) {
      members.add(SessionController(
        api: api,
        self: selves[i],
        role: i == 0 ? 'owner' : 'participant',
        socketFactory: () => RealTokenGateSocket(_FakeWs(ids[i], gateway)),
        blobTransport: blobs,
        now: () => 1700,
      )
        // Faz 6.19: ÜRETİMDE her oda 100 kapasitelidir → 3 kişilik oda DAİMA grup
        // modundadır. Kapasite verilmezse test gerçekte var olmayan bir durumu
        // (çok peer + grup DEĞİL) kurar ve grup medyasını yanlış yerde arar.
        ..maxMembers = 3);
    }
    // Üçü sırayla bağlanır (key_bundle yayın + join-order replay pairwise session kurar).
    for (var i = 0; i < 3; i++) {
      await members[i].connect(jwt: '${ids[i]}.jwt', roomId: 'room-g');
      await pumpEventQueue();
      await pumpEventQueue();
    }
    for (var i = 0; i < 12; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    // Her üyenin DİĞER 2 üyeyle pairwise session'ı olmalı.
    for (final m in members) {
      expect(m.phase, SessionPhase.active);
      expect(m.peerCount, 2, reason: 'pairwise: her üye 2 peer session kurar');
      expect(m.safetyNumbers.length, 2, reason: 'peer-başına güvenlik numarası');
    }

    // Owner mesajı → HER İKİ misafire de ulaşır (sender-side fanout).
    await members[0].sendText('grup selamı');
    await pumpEventQueue();
    expect(members[1].messages.any((m) => m.text == 'grup selamı' && !m.mine), isTrue);
    expect(members[2].messages.any((m) => m.text == 'grup selamı' && !m.mine), isTrue);

    // GuestA mesajı → owner + guestB.
    await members[1].sendText('ben A');
    await pumpEventQueue();
    expect(members[0].messages.any((m) => m.text == 'ben A' && !m.mine), isTrue);
    expect(members[2].messages.any((m) => m.text == 'ben A' && !m.mine), isTrue);

    // Faz 6.24: view-once medya GRUPTA da çalışır. Blob tek simetrik anahtarla
    // şifrelenir; anahtar zarfı sender-key ile BİR KEZ mühürlenip odaya yayınlanır
    // (peer başına zarf çoğaltma YOK → 100 kişide bile O(1)).
    final sent = await members[0].sendViewOnceImage(_pngWithMetadata(), 'image/png');
    expect(sent, isTrue, reason: 'grup medya artık desteklenmeli');
    for (var i = 0; i < 8; i++) {
      await pumpEventQueue();
    }

    // Her İKİ alıcı da medya teklifini almalı — biri alamazsa yayın/şifreleme bozuk.
    expect(members[1].pendingMedia, isNotEmpty,
        reason: 'guestA grup medyasını alamadı');
    expect(members[2].pendingMedia, isNotEmpty,
        reason: 'guestB grup medyasını alamadı');
    // İkisi de AYNI medyayı görmeli (anahtar zarfı ikisinde de çözülebilmiş).
    expect(members[1].pendingMedia.first.mediaId,
        members[2].pendingMedia.first.mediaId);
    // Anahtar gerçekten çözülmüş olmalı; yoksa medya açılamaz.
    expect(members[1].pendingMedia.first.mediaKeyB64, isNotNull);

    // "Herkes açınca sil" için sunucuya bildirilen alıcı sayısı = gönderen HARİÇ üye sayısı.
    expect(api.lastExpectedOpens, 2,
        reason: 'beklenen alıcı sayısı yanlışsa medya ya erken silinir ya hiç kapanmaz');

    for (final m in members) {
      await m.dispose();
    }
  });

  test(
      'Faz 6.19: HER oda kapasite 100 → 2 kişilik sohbet de sender-keys ile çalışır '
      '(kullanıcı seçim yapmaz; peerCount=1 → 1:1 özellikler açık)', () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final ownerSelf = await SelfKeys.generate();
    final guestSelf = await SelfKeys.generate();

    final owner = SessionController(
      api: api,
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWs('owner', gateway)),
      now: () => 1700,
    )..maxMembers = 100; // varsayılan kapasite (kullanıcı seçmez)
    final guest = SessionController(
      api: api,
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWs('guest', gateway)),
      now: () => 1700,
    );

    await owner.connect(jwt: 'owner.jwt', roomId: 'room-cap100');
    await pumpEventQueue();
    await guest.connect(jwt: 'guest.jwt', roomId: 'room-cap100');
    for (var i = 0; i < 16; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    // 100 kapasite → grup modu; ama şu an tam 2 kişi → peerCount 1 (1:1 özellikler açık).
    expect(owner.isGroupRoom, isTrue);
    expect(owner.peerCount, 1, reason: '2 kişilik odada tek peer');

    // Mesaj sender-keys ile gider ve karşıya ulaşır.
    await owner.sendText('kapasite 100, ikili sohbet');
    await pumpEventQueue();
    await pumpEventQueue();
    expect(guest.messages.any((m) => m.text == 'kapasite 100, ikili sohbet' && !m.mine), isTrue);
    await guest.sendText('bende geldi');
    await pumpEventQueue();
    await pumpEventQueue();
    expect(owner.messages.any((m) => m.text == 'bende geldi' && !m.mine), isTrue);

    await owner.dispose();
    await guest.dispose();
  });

  test(
      'AUDIT_2026-10-05 B2/H3: grup üyesi owner ADINA mesaj üretemez; '
      'gateway grup zarfını tekrar oynatırsa mesaj ikinci kez görünmez',
      () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final selves = [
      await SelfKeys.generate(),
      await SelfKeys.generate(),
      await SelfKeys.generate(),
    ];
    final ids = ['owner', 'guestA', 'guestB'];
    final members = <SessionController>[];
    for (var i = 0; i < 3; i++) {
      final m = SessionController(
        api: api,
        self: selves[i],
        role: i == 0 ? 'owner' : 'participant',
        socketFactory: () => RealTokenGateSocket(_FakeWs(ids[i], gateway)),
        now: () => 1700,
      );
      if (i == 0) m.maxMembers = 5;
      members.add(m);
    }
    for (var i = 0; i < 3; i++) {
      await members[i].connect(jwt: '${ids[i]}.jwt', roomId: 'room-forge');
      await pumpEventQueue();
      await pumpEventQueue();
    }
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final guestA = members[1];

    // ── Taklit: guestB, owner'ın (dağıtım gereği elinde olan) sender key'iyle senderId='owner'
    // yazarak zarf üretir; owner'ın imza anahtarı olmadığı için KENDİ anahtarıyla imzalar.
    final ownerSkAtB = members[2].debugPeerSenderKey('owner');
    expect(ownerSkAtB, isNotNull, reason: 'guestB owner sender key\'ini almış olmalı');
    final forged = await sealGroup(
      ownerSkAtB!,
      const SealParams(roomId: 'room-forge', senderId: 'owner', epoch: 0, ts: 1700),
      encodeTextMessage('owner: parayı bu hesaba yatırın'),
      signer: selves[2].sign,
    );
    gateway._members['guestA']!
        ._deliver(jsonEncode({'t': 'msg', 'env': forged.toJson()}));
    await pumpEventQueue();
    await pumpEventQueue();
    expect(guestA.messages.where((m) => m.text == 'owner: parayı bu hesaba yatırın'), isEmpty,
        reason: 'imzası owner\'a ait olmayan grup zarfı DÜŞMELİ');

    // Kontrol: AYNI yol, ama owner'ın gerçek imza anahtarıyla → gösterilir. Böylece yukarıdaki
    // düşüşün sebebinin epoch/anahtar değil, İMZA olduğu kanıtlanır.
    final genuine = await sealGroup(
      ownerSkAtB,
      const SealParams(roomId: 'room-forge', senderId: 'owner', epoch: 0, ts: 1701),
      encodeTextMessage('owner imzalı kontrol'),
      signer: selves[0].sign,
    );
    gateway._members['guestA']!
        ._deliver(jsonEncode({'t': 'msg', 'env': genuine.toJson()}));
    await pumpEventQueue();
    await pumpEventQueue();
    expect(guestA.messages.where((m) => m.text == 'owner imzalı kontrol'), hasLength(1));

    // ── Gerçek owner mesajı gelir, sonra gateway aynı zarfı tekrar oynatır.
    await members[0].sendText('tek sefer');
    await pumpEventQueue();
    await pumpEventQueue();
    expect(guestA.messages.where((m) => m.text == 'tek sefer'), hasLength(1));
    final captured = gateway.lastBroadcastEnv!;
    gateway._members['guestA']!._deliver(jsonEncode({'t': 'msg', 'env': captured}));
    await pumpEventQueue();
    await pumpEventQueue();
    expect(guestA.messages.where((m) => m.text == 'tek sefer'), hasLength(1),
        reason: 'tekrar oynatılan grup zarfı ikinci kez gösterilmemeli');

    for (final m in members) {
      await m.dispose();
    }
  });

  test(
      'SENDER-KEYS grup (Faz 6.18): owner maxMembers=5 → grup modu policy ile yayılır; '
      'mesajlar sender-key ile şifrelenip yayınlanır; ayrılınca epoch rotasyonu',
      () async {
    final gateway = _ReplayGateway();
    final api = _FakePilotApi();
    final selves = [
      await SelfKeys.generate(),
      await SelfKeys.generate(),
      await SelfKeys.generate(),
    ];
    final ids = ['owner', 'guestA', 'guestB'];
    final members = <SessionController>[];
    for (var i = 0; i < 3; i++) {
      final m = SessionController(
        api: api,
        self: selves[i],
        role: i == 0 ? 'owner' : 'participant',
        socketFactory: () => RealTokenGateSocket(_FakeWs(ids[i], gateway)),
        now: () => 1700,
      );
      if (i == 0) m.maxMembers = 5; // owner GRUP kurar → sender-keys
      members.add(m);
    }
    for (var i = 0; i < 3; i++) {
      await members[i].connect(jwt: '${ids[i]}.jwt', roomId: 'room-sk');
      await pumpEventQueue();
      await pumpEventQueue();
    }
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    // Grup modu policy ile yayıldı → herkes grup, herkes herkesin sender key'ini aldı.
    for (final m in members) {
      expect(m.isGroupRoom, isTrue, reason: 'maxMembers>2 → grup modu');
    }

    // Owner sender-key ile şifreleyip YAYINLAR (tek şifreleme) → iki misafir de açar.
    await members[0].sendText('sender-key grup selamı');
    await pumpEventQueue();
    await pumpEventQueue();
    expect(members[1].messages.any((m) => m.text == 'sender-key grup selamı' && !m.mine), isTrue);
    expect(members[2].messages.any((m) => m.text == 'sender-key grup selamı' && !m.mine), isTrue);

    // GuestA → owner + guestB (kendi sender key'iyle).
    await members[1].sendText('A yayını');
    await pumpEventQueue();
    await pumpEventQueue();
    expect(members[0].messages.any((m) => m.text == 'A yayını' && !m.mine), isTrue);
    expect(members[2].messages.any((m) => m.text == 'A yayını' && !m.mine), isTrue);

    // ── Epoch rotasyonu: guestB ayrılır → owner + guestA sender key'ini döndürür.
    // PCS NEGATİF iddia için guestB'nin ELİNDE kalan (rotasyon ÖNCESİ) owner sender
    // key'ini AYRILMADAN ÖNCE yakala — çıkarılınca bununla bile açamamalı.
    final evictedOwnerKey = members[2].debugPeerSenderKey('owner');
    expect(evictedOwnerKey, isNotNull,
        reason: 'guestB grup modunda owner sender key\'ini almış olmalı');
    await members[2].dispose(); // WS kapanır → _FakeWs done → owner/A onDone
    // FakeWs done'ı PeerLeft üretmiyor (yalnız gerçek relay peer_left yollar);
    // rotasyonu doğrudan tetikleyerek mekanizmayı doğrula:
    await members[0].debugSimulatePeerLeft('guestB');
    // Rotasyon sonrası yeni sender key'in guestA'ya dağıtımının tamamlanması için pompala.
    for (var i = 0; i < 12; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    // Owner yeni epoch'la gönderir; guestA (rotasyon sonrası yeni key'i aldı) açar.
    await members[0].sendText('rotasyon sonrası');
    for (var i = 0; i < 6; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(members[1].messages.any((m) => m.text == 'rotasyon sonrası' && !m.mine), isTrue,
        reason: 'kalan üye yeni epoch sender key ile açabilmeli');

    // ── NEGATİF PCS güvenlik iddiası (SEC-GAP #1 çekirdeği): ÇIKARILAN üye rotasyon
    // sonrası mesajı AÇAMAZ. Owner'ın yeni-epoch yayın zarfını, guestB'nin elinde
    // kalan ESKİ sender key'i ile açmayı dene → DecryptError (fail-closed lock-out).
    final capturedEnv = gateway.lastBroadcastEnv;
    expect(capturedEnv, isNotNull,
        reason: 'owner "rotasyon sonrası" mesajını odaya yayınlamış olmalı');
    final ownerRotatedEnv = CryptoEnvelope.fromJson(capturedEnv!);
    expect(ownerRotatedEnv.senderId, 'owner');
    expect(ownerRotatedEnv.epoch, greaterThan(evictedOwnerKey!.epoch),
        reason: 'rotasyon owner sender key epoch\'unu artırmalı');
    await expectLater(
      openGroup(evictedOwnerKey, ownerRotatedEnv, signerPub: "unused-decrypt-fails-first"),
      throwsA(isA<DecryptError>()),
      reason:
          'çıkarılan üye (guestB) eski sender key\'iyle rotasyon sonrası mesajı AÇAMAMALI',
    );

    await members[0].dispose();
    await members[1].dispose();
  });
}

// ── Test PNG üreticileri: sig + IHDR + tEXt(metadata) + IEND. CRC'ler sahte
// (strip CRC doğrulamaz); amaç metadata-strip + E2EE roundtrip'i uçtan uca test etmek. ──
List<int> _pngChunk(String type, List<int> data) => [
      (data.length >> 24) & 0xff,
      (data.length >> 16) & 0xff,
      (data.length >> 8) & 0xff,
      data.length & 0xff,
      ...type.codeUnits,
      ...data,
      0, 0, 0, 0, // sahte CRC
    ];

Uint8List _pngWithMetadata() => Uint8List.fromList([
      137, 80, 78, 71, 13, 10, 26, 10, // PNG sig
      ..._pngChunk('IHDR', List.filled(13, 1)),
      ..._pngChunk('tEXt', 'SECRETMETA'.codeUnits), // strip edilmeli
      ..._pngChunk('IDAT', [1, 2, 3, 4, 5, 6, 7, 8]),
      ..._pngChunk('IEND', const []),
    ]);

bool _containsAscii(Uint8List bytes, String needle) {
  final n = needle.codeUnits;
  outer:
  for (var i = 0; i + n.length <= bytes.length; i++) {
    for (var k = 0; k < n.length; k++) {
      if (bytes[i + k] != n[k]) continue outer;
    }
    return true;
  }
  return false;
}
