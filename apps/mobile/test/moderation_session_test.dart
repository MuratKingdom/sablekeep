import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/blob_transport.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart' show ApiException;
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/moderation/block_list_store.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Play UGC — ENGELLE (yerel) + ÜYEYİ ÇIKAR (owner, sunucu ucu).
//
// Engelleme cihazda yaşar: anahtar peer'ın uzun ömürlü identityPub'ı. Engellenen kişinin
// mevcut mesajları/medyası görünür listeden düşer, yenileri hiç eklenmez; owner lobisinde
// engellenen kimlik otomatik reddedilir ve owner'a hiç gösterilmez. GERÇEK crypto.
// ─────────────────────────────────────────────────────────────────────────────

class _ModApi implements TokenGateApi {
  _ModApi({this.candidates = const []});

  List<WaitingCandidate> candidates;
  final List<String> rejectedIds = [];
  final List<String> approvedIds = [];
  final List<(String, String, String)> removeCalls = [];
  ApiException? removeError;
  int _mediaSeq = 0;

  @override
  Future<List<WaitingCandidate>> listWaiting({
    required String roomId,
    required String memberJwt,
  }) async =>
      candidates;

  @override
  Future<void> reject({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    rejectedIds.add(candidateId);
    candidates = candidates.where((c) => c.candidateId != candidateId).toList();
  }

  @override
  Future<ApproveResult> approve({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    approvedIds.add(candidateId);
    return const ApproveResult(
      memberId: 'guest',
      roomId: 'room-1',
      role: 'participant',
      memberJwt: 'guest.jwt',
      roomState: 'active',
    );
  }

  @override
  Future<void> removeMember({
    required String roomId,
    required String memberId,
    required String memberJwt,
  }) async {
    removeCalls.add((roomId, memberId, memberJwt));
    final e = removeError;
    if (e != null) throw e;
  }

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
    final id = 'media-${_mediaSeq++}';
    return MediaCreateResult(mediaId: id, storageRef: 'blob/$id', uploadUrl: 'mock://put/$id');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Oda-içi relay: key_bundle/media_offer herkese, msg `to` varsa hedefe yoksa herkese.
class _Gateway {
  final Map<String, _Ws> _members = {};
  void register(String id, _Ws t) => _members[id] = t;

  void _others(String fromId, String frame) {
    for (final k in _members.keys) {
      if (k != fromId) _members[k]?._deliver(frame);
    }
  }

  void handle(String fromId, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    switch (j['t']) {
      case 'auth':
        final role = fromId == 'owner' ? 'owner' : 'participant';
        _members[fromId]?._deliver(jsonEncode({'t': 'auth_ok', 'memberId': fromId, 'role': role}));
      case 'key_bundle':
        _others(
            fromId,
            jsonEncode({
              't': 'peer_key_bundle',
              'memberId': fromId,
              'identityPub': j['identityPub'],
              'identitySignPub': j['identitySignPub'],
              'ephPub': j['ephPub'],
              'ephPubSig': j['ephPubSig'],
            }));
      case 'msg':
        final frame = jsonEncode({'t': 'msg', 'env': j['env']});
        final to = j['to'] as String?;
        to != null ? _members[to]?._deliver(frame) : _others(fromId, frame);
      case 'media_offer':
        _others(
            fromId,
            jsonEncode({
              't': 'media_offer',
              'from': fromId,
              'mediaId': j['mediaId'],
              'storageRef': j['storageRef'],
              'env': j['env'],
            }));
    }
  }
}

class _Ws implements WsTransport {
  _Ws(this.id, this.gateway) {
    gateway.register(id, this);
  }
  final String id;
  final _Gateway gateway;
  final _in = StreamController<String>.broadcast();
  void _deliver(String f) {
    if (!_in.isClosed) _in.add(f);
  }

  @override
  Stream<String> get incoming => _in.stream;
  @override
  void send(String frame) => gateway.handle(id, frame);
  @override
  Future<void> close() async {
    if (!_in.isClosed) await _in.close();
  }
}

/// Sessiz WS — yalnız lobi/REST davranışı ölçülen testler için.
class _SilentWs implements WsTransport {
  final _c = StreamController<String>.broadcast();
  @override
  Stream<String> get incoming => _c.stream;
  @override
  void send(String frame) {}
  @override
  Future<void> close() async => _c.close();
}

List<int> _pngChunk(String type, List<int> data) => [
      (data.length >> 24) & 0xff,
      (data.length >> 16) & 0xff,
      (data.length >> 8) & 0xff,
      data.length & 0xff,
      ...type.codeUnits,
      ...data,
      0, 0, 0, 0,
    ];

Uint8List _png() => Uint8List.fromList([
      137, 80, 78, 71, 13, 10, 26, 10,
      ..._pngChunk('IHDR', List.filled(13, 1)),
      ..._pngChunk('IDAT', [1, 2, 3, 4]),
      ..._pngChunk('IEND', const []),
    ]);

class _Pair {
  _Pair(this.owner, this.guest, this.ownerStore, this.guestSelf, this.api);
  final SessionController owner;
  final SessionController guest;
  final InMemoryBlockListStore ownerStore;
  final SelfKeys guestSelf;
  final _ModApi api;
  Future<void> dispose() async {
    await owner.dispose();
    await guest.dispose();
  }
}

Future<_Pair> _connectedPair() async {
  final gateway = _Gateway();
  final api = _ModApi();
  final blobs = FakeBlobTransport();
  final store = InMemoryBlockListStore();
  final guestSelf = await SelfKeys.generate();
  final owner = SessionController(
    api: api,
    self: await SelfKeys.generate(),
    role: 'owner',
    socketFactory: () => RealTokenGateSocket(_Ws('owner', gateway)),
    blobTransport: blobs,
    blockList: store,
    now: () => 1700,
  );
  final guest = SessionController(
    api: api,
    self: guestSelf,
    role: 'participant',
    socketFactory: () => RealTokenGateSocket(_Ws('guest', gateway)),
    blobTransport: blobs,
    now: () => 1700,
  );
  await owner.connect(jwt: 'owner.jwt', roomId: 'room-1');
  await guest.connect(jwt: 'guest.jwt', roomId: 'room-1');
  await pumpEventQueue();
  expect(owner.phase, SessionPhase.active);
  expect(guest.phase, SessionPhase.active);
  return _Pair(owner, guest, store, guestSelf, api);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('tokengate/capture_guard'), (call) async => true);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tokengate/capture_guard'), null);
  });

  group('engelle (yerel)', () {
    test('blockMember: kimlik kalıcı depoya yazılır, mevcut mesajları gizlenir, yenileri düşer',
        () async {
      final p = await _connectedPair();
      await p.guest.sendText('spam 1');
      await p.owner.sendText('kendi mesajım');
      await pumpEventQueue();
      expect(p.owner.messages.map((m) => m.text), containsAll(['spam 1', 'kendi mesajım']));
      expect(p.owner.isBlocked('guest'), isFalse);

      expect(await p.owner.blockMember('guest'), isTrue);

      expect(p.owner.isBlocked('guest'), isTrue);
      expect(await p.ownerStore.load(), {p.guestSelf.identityPub},
          reason: 'blok anahtarı peer\'ın uzun ömürlü identityPub\'ı olmalı');
      expect(p.owner.messages.map((m) => m.text), ['kendi mesajım'],
          reason: 'engellenen kişinin mevcut mesajları görünür listeden düşmeli');

      await p.guest.sendText('spam 2');
      await pumpEventQueue();
      expect(p.owner.messages.map((m) => m.text), ['kendi mesajım'],
          reason: 'engellenen kişiden yeni metin eklenmemeli');
      expect(p.owner.blockedPeerCount, 1);

      await p.dispose();
    });

    test('engellenen kişinin bekleyen medyası silinir; yeni medya teklifi düşer', () async {
      final p = await _connectedPair();
      expect(await p.guest.sendViewOnceImage(_png(), 'image/png'), isTrue);
      await pumpEventQueue();
      expect(p.owner.pendingMedia, hasLength(1));

      await p.owner.blockMember('guest');
      expect(p.owner.pendingMedia, isEmpty);

      expect(await p.guest.sendViewOnceImage(_png(), 'image/png'), isTrue);
      await pumpEventQueue();
      expect(p.owner.pendingMedia, isEmpty, reason: 'engellenen kimlikten medya teklifi düşmeli');

      await p.dispose();
    });

    test('bilinmeyen üye engellenemez (false), hiçbir şey yazılmaz', () async {
      final p = await _connectedPair();
      expect(await p.owner.blockMember('nobody'), isFalse);
      expect(await p.ownerStore.load(), isEmpty);
      await p.dispose();
    });

    test('daha önce engellenmiş kimlik yeni odada da tanınır: mesajları hiç görünmez', () async {
      final gateway = _Gateway();
      final guestSelf = await SelfKeys.generate();
      final store = InMemoryBlockListStore({guestSelf.identityPub});
      final owner = SessionController(
        api: _ModApi(),
        self: await SelfKeys.generate(),
        role: 'owner',
        socketFactory: () => RealTokenGateSocket(_Ws('owner', gateway)),
        blockList: store,
        now: () => 1700,
      );
      final guest = SessionController(
        api: _ModApi(),
        self: guestSelf,
        role: 'participant',
        socketFactory: () => RealTokenGateSocket(_Ws('guest', gateway)),
        now: () => 1700,
      );
      await owner.connect(jwt: 'o', roomId: 'room-2');
      await guest.connect(jwt: 'g', roomId: 'room-2');
      await pumpEventQueue();

      expect(owner.isBlocked('guest'), isTrue);
      await guest.sendText('yine ben');
      await pumpEventQueue();
      expect(owner.messages, isEmpty);

      await owner.dispose();
      await guest.dispose();
    });

    test('blok deposu okunamazsa oturum yine kurulur (non-fatal)', () async {
      final gateway = _Gateway();
      final owner = SessionController(
        api: _ModApi(),
        self: await SelfKeys.generate(),
        role: 'owner',
        socketFactory: () => RealTokenGateSocket(_Ws('owner', gateway)),
        blockList: _BrokenStore(),
        now: () => 1700,
      );
      await owner.connect(jwt: 'o', roomId: 'room-3');
      await pumpEventQueue();
      expect(owner.phase, isNot(SessionPhase.error));
      await owner.dispose();
    });
  });

  group('owner lobisi', () {
    test('engellenen kimlikle bekleyen aday otomatik reddedilir ve owner\'a gösterilmez', () async {
      final api = _ModApi(candidates: const [
        WaitingCandidate('cand-blocked', 'BLOCKED_PK'),
        WaitingCandidate('cand-ok', 'OK_PK'),
      ]);
      final owner = SessionController(
        api: api,
        self: await SelfKeys.generate(),
        role: 'owner',
        socketFactory: () => RealTokenGateSocket(_SilentWs()),
        blockList: InMemoryBlockListStore({'BLOCKED_PK'}),
        pollInterval: const Duration(milliseconds: 10),
        now: () => 1700,
      );
      final seen = <List<String>>[];
      owner.addListener(() => seen.add(owner.pendingCandidates.map((c) => c.candidateId).toList()));

      await owner.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }

      expect(api.rejectedIds, ['cand-blocked'], reason: 'tam bir kez reddedilmeli');
      expect(api.approvedIds, isEmpty);
      expect(owner.pendingCandidates.map((c) => c.candidateId), ['cand-ok']);
      expect(seen.any((l) => l.contains('cand-blocked')), isFalse,
          reason: 'engellenen aday UI\'ya hiç düşmemeli');

      await owner.dispose();
    });
  });

  group('üyeyi çıkar (owner)', () {
    Future<SessionController> connected(_ModApi api, String role) async {
      final c = SessionController(
        api: api,
        self: await SelfKeys.generate(),
        role: role,
        socketFactory: () => RealTokenGateSocket(_SilentWs()),
        now: () => 1700,
      );
      await c.connect(jwt: '$role.jwt', roomId: 'room-1');
      return c;
    }

    test('owner: API doğru oda/üye/JWT ile çağrılır → true', () async {
      final api = _ModApi();
      final owner = await connected(api, 'owner');
      expect(await owner.removeMember('m_guest'), isTrue);
      expect(api.removeCalls, [('room-1', 'm_guest', 'owner.jwt')]);
      await owner.dispose();
    });

    test('owner olmayan: API ÇAĞRILMAZ → false', () async {
      final api = _ModApi();
      final guest = await connected(api, 'participant');
      expect(await guest.removeMember('m_owner'), isFalse);
      expect(api.removeCalls, isEmpty);
      await guest.dispose();
    });

    test('sunucu hatası → false + içeriksiz errorCode (friendlyError yolu)', () async {
      final api = _ModApi()
        ..removeError = ApiException(409, 'error', serverCode: 'owner_cannot_be_removed');
      final owner = await connected(api, 'owner');
      expect(await owner.removeMember('m_x'), isFalse);
      expect(owner.errorCode, 'owner_cannot_be_removed');
      await owner.dispose();
    });

    test('oda kurulmadan çağrılırsa no-op', () async {
      final api = _ModApi();
      final owner = SessionController(
        api: api,
        self: await SelfKeys.generate(),
        role: 'owner',
        socketFactory: () => throw StateError('gerekmez'),
      );
      expect(await owner.removeMember('m_x'), isFalse);
      expect(api.removeCalls, isEmpty);
    });
  });
}

class _BrokenStore implements BlockListStore {
  @override
  Future<Set<String>> load() async => throw Exception('keystore unavailable');
  @override
  Future<void> add(String identityPub) async => throw Exception('keystore unavailable');
}
