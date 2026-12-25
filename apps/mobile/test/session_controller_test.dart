import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// SessionController — fake gateway/REST ile iki taraflı uçtan uca. GERÇEK backend YOK.
// Crypto GERÇEK (TG-WIRE-V1). Capture guard MethodChannel mock'lanır.
// ─────────────────────────────────────────────────────────────────────────────

class _FakeRest implements RestTransport {
  final int joinStatus;
  _FakeRest({this.joinStatus = 200});
  @override
  Future<RestResponse> post(String path,
      {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async {
    if (path == '/rooms/join') {
      if (joinStatus != 200) return RestResponse(joinStatus, const {});
      return const RestResponse(200, {
        'candidateId': 'cand-1',
        'roomId': 'room-int',
        'waitingJwt': 'waiting.jwt',
        'status': 'waiting',
      });
    }
    return const RestResponse(404, {});
  }

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async =>
      const RestResponse(200, {'candidates': []});
}

class _FakeGateway {
  final Map<String, _FakeWsTransport> _members = {};
  void register(String id, _FakeWsTransport t) => _members[id] = t;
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
        _members[fromId]?._deliver(jsonEncode({'t': 'approved', 'roomId': j['roomId'], 'epoch': 1}));
      case 'key_bundle':
        final peer = _peerOf(fromId);
        _members[peer]?._deliver(jsonEncode({
          't': 'peer_key_bundle',
          'memberId': fromId,
          'identityPub': j['identityPub'],
          'identitySignPub': j['identitySignPub'],
          'ephPub': j['ephPub'],
          'ephPubSig': j['ephPubSig'],
        }));
      case 'msg':
        _members[_peerOf(fromId)]?._deliver(jsonEncode({'t': 'msg', 'env': j['env']}));
      case 'security_event':
        _members[_peerOf(fromId)]
            ?._deliver(jsonEncode({'t': 'security_event', 'from': fromId, 'kind': j['kind']}));
    }
  }

  void deliverMediaOffer(String toId, String from, String mediaId, CryptoEnvelope env) {
    _members[toId]?._deliver(jsonEncode({
      't': 'media_offer',
      'from': from,
      'mediaId': mediaId,
      'storageRef': 'ref-$mediaId',
      'env': env.toJson(),
    }));
  }

  void pushRoomClosed(String toId, String reason) =>
      _members[toId]?._deliver(jsonEncode({'t': 'room_closed', 'reason': reason}));

  /// Test: sahte/değişmiş kimlikli peer_key_bundle enjekte eder (mid-session key change / MITM).
  void injectPeerKeyBundle(
    String toId, {
    required String memberId,
    required String identityPub,
    required String identitySignPub,
    required String ephPub,
    required String ephPubSig,
  }) {
    _members[toId]?._deliver(jsonEncode({
      't': 'peer_key_bundle',
      'memberId': memberId,
      'identityPub': identityPub,
      'identitySignPub': identitySignPub,
      'ephPub': ephPub,
      'ephPubSig': ephPubSig,
    }));
  }
}

class _FakeWsTransport implements WsTransport {
  final String memberId;
  final _FakeGateway gateway;
  final _in = StreamController<String>.broadcast();
  _FakeWsTransport(this.memberId, this.gateway) {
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

Future<SelfKeys> _mkSelf() => SelfKeys.generate();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Capture guard MethodChannel mock — enableSecure/disableSecure no-op true.
  final captureCalls = <String>[];
  setUp(() {
    captureCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('tokengate/capture_guard'),
      (call) async {
        captureCalls.add(call.method);
        return true;
      },
    );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tokengate/capture_guard'), null);
  });

  test('join hata kodu (içeriksiz) → error fazı', () async {
    final self = await _mkSelf();
    final controller = SessionController(
      api: HttpTokenGateApi(_FakeRest(joinStatus: 429)),
      self: self,
      role: 'participant',
      socketFactory: () => throw StateError('connect çağrılmamalı'),
    );
    final r = await controller.joinWithToken('tg_TOKEN');
    expect(r, isNull);
    expect(controller.phase, SessionPhase.error);
    expect(controller.errorCode, 'rate_limited'); // 429 → içeriksiz kod
  });

  test('uçtan uca: connect→keyExchange→active→E2EE send/receive', () async {
    final gateway = _FakeGateway();
    final ownerSelf = await _mkSelf();
    final guestSelf = await _mkSelf();

    final owner = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWsTransport('owner', gateway)),
      now: () => 1700,
    );
    final guest = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWsTransport('guest', gateway)),
      now: () => 1700,
    );

    await owner.connect(jwt: 'owner.jwt', roomId: 'room-int');
    await guest.connect(jwt: 'guest.jwt', roomId: 'room-int');
    await pumpEventQueue();

    expect(owner.phase, SessionPhase.active);
    expect(guest.phase, SessionPhase.active);
    expect(owner.peerConnected, isTrue);
    expect(owner.safetyNumber, isNotNull);
    // Her iki tarafta AYNI safety number.
    expect(owner.safetyNumber, guest.safetyNumber);

    // E2EE mesaj akışı.
    expect(await owner.sendText('gizli mesaj'), isTrue);
    await pumpEventQueue();
    expect(guest.messages.where((m) => !m.mine).map((m) => m.text), contains('gizli mesaj'));
    expect(owner.messages.where((m) => m.mine).length, 1);

    // Trust doğrulama.
    expect(owner.trust, TrustStatus.unverified);
    owner.markVerified();
    expect(owner.trust, TrustStatus.verified);

    await owner.dispose();
    await guest.dispose();
  });

  test('H7: mid-session kimlik değişimi → trust changed; sendText HİÇBİR frame yayınlamaz', () async {
    final gateway = _FakeGateway();
    final ownerSelf = await _mkSelf();
    final guestSelf = await _mkSelf();

    final owner = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWsTransport('owner', gateway)),
      now: () => 1700,
    );
    final guest = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWsTransport('guest', gateway)),
      now: () => 1700,
    );

    await owner.connect(jwt: 'o.jwt', roomId: 'room-int');
    await guest.connect(jwt: 'g.jwt', roomId: 'room-int');
    await pumpEventQueue();
    expect(owner.phase, SessionPhase.active);
    expect(owner.trust, TrustStatus.unverified);
    final guestMsgsBefore = guest.messages.length;

    // 'guest' member'ı FARKLI Ed25519 signing key ile yeni bundle yollar (key change / MITM).
    final attackerSign = await SigningKeyPair.generate();
    final attackerEph = await ClientKeyPair.generate();
    final attackerSig = await attackerSign.signEphPub(attackerEph.publicKey);
    gateway.injectPeerKeyBundle(
      'owner',
      memberId: 'guest',
      identityPub: guestSelf.identityPub,
      identitySignPub: attackerSign.publicKey, // DEĞİŞTİ → trust 'changed'
      ephPub: attackerEph.publicKey,
      ephPubSig: attackerSig,
    );
    await pumpEventQueue();
    expect(owner.trust, TrustStatus.changed);

    // sendText REDDEDİLİR; guest'e hiçbir yeni mesaj gitmez, yerelde de mesaj eklenmez.
    expect(await owner.sendText('sizmamali'), isFalse);
    await pumpEventQueue();
    expect(guest.messages.length, guestMsgsBefore);
    expect(owner.messages.where((m) => m.mine).length, 0);

    await owner.dispose();
    await guest.dispose();
  });

  test('view-once: openViewer FLAG_SECURE açar; ilk açılış PASS / ikinci FAIL', () async {
    final self = await _mkSelf();
    final controller = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: self,
      role: 'participant',
      socketFactory: () => throw StateError('gerekmez'),
      now: () => 1000,
    );
    final viewer = await controller.openViewer(expiresAtMs: 10000);
    expect(captureCalls, contains('enableSecure'));
    expect(viewer.open(1000), isTrue); // ilk
    expect(viewer.open(2000), isFalse); // ikinci → view-once
    await controller.leaveSecureScreen();
    expect(captureCalls, contains('disableSecure'));
  });

  test('media offer → pendingMedia; room_closed → closed fazı + reason', () async {
    final gateway = _FakeGateway();
    final ownerSelf = await _mkSelf();
    final guestSelf = await _mkSelf();
    final owner = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: ownerSelf,
      role: 'owner',
      socketFactory: () => RealTokenGateSocket(_FakeWsTransport('owner', gateway)),
      now: () => 1700,
    );
    final guest = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: guestSelf,
      role: 'participant',
      socketFactory: () => RealTokenGateSocket(_FakeWsTransport('guest', gateway)),
      now: () => 1700,
    );
    await owner.connect(jwt: 'o.jwt', roomId: 'room-int');
    await guest.connect(jwt: 'g.jwt', roomId: 'room-int');
    await pumpEventQueue();

    final env = CryptoEnvelope.fromJson({
      'v': 1,
      'roomId': 'room-int',
      'senderId': 'owner',
      'epoch': 1,
      'alg': cipherAlg,
      'nonce': 'bm9uY2U=',
      'ct': 'Y3Q=',
      'ad': 'YWQ=',
      'ts': 1700,
    });
    // Faz 6.13: media_offer env'i artık E2EE medya zarfı olarak AÇILIR (fail-closed).
    // Açılamayan/şema-dışı zarf → teklif DÜŞER (view-once bypass reddi). Gerçek
    // roundtrip pilot_orchestration_test + media_send_test'te uçtan uca test edilir.
    gateway.deliverMediaOffer('guest', 'owner', 'media-1', env);
    await pumpEventQueue();
    expect(guest.pendingMedia, isEmpty,
        reason: 'açılamayan medya zarfı fail-closed düşmeli');

    gateway.pushRoomClosed('guest', 'ended');
    await pumpEventQueue();
    expect(guest.phase, SessionPhase.closed);
    expect(guest.errorCode, 'ended');

    await owner.dispose();
    await guest.dispose();
  });

  group('yeniden bağlanma', _reconnectTestleri);
}
void _reconnectTestleri() {
  test('soket koparsa OTOMATİK yeniden bağlanır (oturum ölmez)', () async {
    final gateway = _FakeGateway();
    final self = await _mkSelf();
    final acilanSoketler = <_FakeWsTransport>[];

    final c = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: self,
      role: 'owner',
      socketFactory: () {
        final t = _FakeWsTransport('owner', gateway);
        acilanSoketler.add(t);
        return RealTokenGateSocket(t);
      },
      // Testte gerçek saniyeleri bekleme.
      sleeper: (_) async {},
      now: () => 1700,
    );

    await c.connect(jwt: 'JWT', roomId: 'oda');
    await pumpEventQueue();
    expect(acilanSoketler.length, 1);

    // Bağlantı koptu (ekran kilidi / şebeke kesintisi).
    await acilanSoketler.first.close();
    await pumpEventQueue();
    for (var i = 0; i < 10; i++) {
      await pumpEventQueue();
    }

    expect(acilanSoketler.length, greaterThan(1),
        reason: 'kopan bağlantı için yeni soket hiç açılmadı — oturum ölü kalır');
    expect(c.phase, isNot(SessionPhase.error),
        reason: 'tek kopuşta kullanıcı hata ekranına düşmemeli');

    await c.dispose();
  });

  test('AÇIK ÇIKIŞTA yeniden bağlanmaz (kullanıcı gitmek istedi)', () async {
    final gateway = _FakeGateway();
    final self = await _mkSelf();
    final acilanSoketler = <_FakeWsTransport>[];

    final c = SessionController(
      api: HttpTokenGateApi(_FakeRest()),
      self: self,
      role: 'owner',
      socketFactory: () {
        final t = _FakeWsTransport('owner', gateway);
        acilanSoketler.add(t);
        return RealTokenGateSocket(t);
      },
      sleeper: (_) async {},
      now: () => 1700,
    );

    await c.connect(jwt: 'JWT', roomId: 'oda');
    await pumpEventQueue();
    final ilkSayi = acilanSoketler.length;

    await c.requestLeave();
    await acilanSoketler.last.close();
    for (var i = 0; i < 10; i++) {
      await pumpEventQueue();
    }

    expect(acilanSoketler.length, ilkSayi,
        reason: 'kullanıcı çıktıktan sonra inatla yeniden bağlanmak yanlış');
    await c.dispose();
  });
}
