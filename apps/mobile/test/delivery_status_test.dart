import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 2.5 — Mesaj teslim durumu (cid + msg_ack) ve yeniden deneme.
// Fake gateway gerçek gateway'in sözleşmesini taklit eder: cid'li msg'ye msg_ack{cid,
// delivered} döner; kimse yoksa ek olarak delivery_failed{peer_offline, cid}.
// Crypto GERÇEK. Ağ YOK.
// ─────────────────────────────────────────────────────────────────────────────

class _Rest implements RestTransport {
  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async =>
      const RestResponse(404, {});
  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async =>
      const RestResponse(200, {'candidates': []});
}

enum _AckMode { deliver, offline, silent }

class _Gw {
  final Map<String, _Ws> members = {};
  _AckMode mode = _AckMode.deliver;
  int deliveredCount = 1;
  final List<Map<String, dynamic>> msgFrames = [];

  void register(String id, _Ws t) => members[id] = t;
  String? peerOf(String id) {
    for (final k in members.keys) {
      if (k != id) return k;
    }
    return null;
  }

  void handle(String from, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    switch (j['t']) {
      case 'auth':
        members[from]?.deliver(jsonEncode(
            {'t': 'auth_ok', 'memberId': from, 'role': from == 'owner' ? 'owner' : 'participant'}));
      case 'key_bundle':
        members[peerOf(from)]?.deliver(jsonEncode({
          't': 'peer_key_bundle',
          'memberId': from,
          'identityPub': j['identityPub'],
          'identitySignPub': j['identitySignPub'],
          'ephPub': j['ephPub'],
          'ephPubSig': j['ephPubSig'],
        }));
      case 'msg':
        msgFrames.add(j);
        final cid = j['cid'] as String?;
        if (mode == _AckMode.deliver) {
          members[peerOf(from)]?.deliver(jsonEncode({'t': 'msg', 'env': j['env']}));
        }
        if (cid == null) return;
        if (mode == _AckMode.deliver) {
          members[from]?.deliver(jsonEncode({'t': 'msg_ack', 'cid': cid, 'delivered': deliveredCount}));
        } else if (mode == _AckMode.offline) {
          members[from]?.deliver(jsonEncode({'t': 'msg_ack', 'cid': cid, 'delivered': 0}));
          members[from]
              ?.deliver(jsonEncode({'t': 'delivery_failed', 'reason': 'peer_offline', 'cid': cid}));
        }
      case 'ping':
        members[from]?.deliver(jsonEncode({'t': 'pong'}));
    }
  }
}

class _Ws implements WsTransport {
  final String id;
  final _Gw gw;
  final _in = StreamController<String>.broadcast();
  _Ws(this.id, this.gw) {
    gw.register(id, this);
  }
  void deliver(String f) {
    if (!_in.isClosed) _in.add(f);
  }

  @override
  Stream<String> get incoming => _in.stream;
  bool failSends = false;
  @override
  void send(String frame) {
    if (failSends) throw StateError('Cannot add event after closing');
    gw.handle(id, frame);
  }

  @override
  Future<void> close() async {
    if (!_in.isClosed) await _in.close();
  }
}

class _Pair {
  final SessionController owner;
  final SessionController guest;
  final List<_Ws> ownerTransports;
  _Pair(this.owner, this.guest, this.ownerTransports);
  Future<void> dispose() async {
    await owner.dispose();
    await guest.dispose();
  }
}

Future<_Pair> _activePair(
  _Gw gw, {
  Duration ackTimeout = const Duration(seconds: 10),
  int? ttlSec,
}) async {
  final ownerTransports = <_Ws>[];
  final owner = SessionController(
    api: HttpTokenGateApi(_Rest()),
    self: await SelfKeys.generate(),
    role: 'owner',
    socketFactory: () {
      final t = _Ws('owner', gw);
      ownerTransports.add(t);
      return RealTokenGateSocket(t);
    },
    sleeper: (_) async {},
    now: () => 1700,
    ackTimeout: ackTimeout,
  );
  owner.messageTtlSec = ttlSec;
  final guest = SessionController(
    api: HttpTokenGateApi(_Rest()),
    self: await SelfKeys.generate(),
    role: 'participant',
    socketFactory: () => RealTokenGateSocket(_Ws('guest', gw)),
    sleeper: (_) async {},
    now: () => 1700,
  );
  await owner.connect(jwt: 'o.jwt', roomId: 'room');
  await guest.connect(jwt: 'g.jwt', roomId: 'room');
  await pumpEventQueue();
  expect(owner.phase, SessionPhase.active);
  return _Pair(owner, guest, ownerTransports);
}

ChatMessage _mine(SessionController c) => c.messages.where((m) => m.mine).single;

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

  test('giden msg: cid ZARFIN DIŞINDA, rastgele base64url (22 kr), mesaj başına farklı', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    expect(await p.owner.sendText('bir'), isTrue);
    expect(await p.owner.sendText('iki'), isTrue);
    final frames = gw.msgFrames.where((f) => f['cid'] != null).toList();
    expect(frames, hasLength(2));
    final cids = frames.map((f) => f['cid'] as String).toList();
    for (final cid in cids) {
      expect(RegExp(r'^[A-Za-z0-9_-]{22}$').hasMatch(cid), isTrue, reason: cid);
    }
    expect(cids.toSet(), hasLength(2));
    // cid zarfın İÇİNDE değil (opak env alanlarına eklenmedi).
    for (final f in frames) {
      expect((f['env'] as Map).containsKey('cid'), isFalse);
    }
    await p.dispose();
  });

  test('sending → sent: msg_ack delivered>0 (1:1)', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    final sendF = p.owner.sendText('merhaba');
    // Gönderim anında listede ve "gönderiliyor".
    expect(_mine(p.owner).delivery, MessageDelivery.sending);
    expect(_mine(p.owner).cid, isNotNull);
    expect(await sendF, isTrue);
    await pumpEventQueue();
    final m = _mine(p.owner);
    expect(m.delivery, MessageDelivery.sent);
    expect(m.deliveredCount, 1);
    expect(p.guest.messages.where((x) => !x.mine).single.delivery, isNull,
        reason: 'gelen mesajın teslim durumu yoktur');
    await p.dispose();
  });

  test('grup: delivered=N → sent(N)', () async {
    final gw = _Gw()..deliveredCount = 3;
    final p = await _activePair(gw);
    await p.owner.sendText('herkese');
    await pumpEventQueue();
    expect(_mine(p.owner).delivery, MessageDelivery.sent);
    expect(_mine(p.owner).deliveredCount, 3);
    await p.dispose();
  });

  test('sending → failed(offline): delivered 0 / peer_offline', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    gw.mode = _AckMode.offline;
    await p.owner.sendText('kimse yok mu');
    await pumpEventQueue();
    final m = _mine(p.owner);
    expect(m.delivery, MessageDelivery.failed);
    expect(m.failure, DeliveryFailure.offline);
    await p.dispose();
  });

  test('sending → failed(timeout): süre içinde ack gelmezse', () async {
    final gw = _Gw();
    final p = await _activePair(gw, ackTimeout: const Duration(milliseconds: 40));
    gw.mode = _AckMode.silent;
    await p.owner.sendText('ses yok');
    await pumpEventQueue();
    expect(_mine(p.owner).delivery, MessageDelivery.sending);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await pumpEventQueue();
    expect(_mine(p.owner).delivery, MessageDelivery.failed);
    expect(_mine(p.owner).failure, DeliveryFailure.timeout);
    await p.dispose();
  });

  test('geç gelen ack, zaman aşımından SONRA durumu değiştirmez (failed kalır)', () async {
    final gw = _Gw();
    final p = await _activePair(gw, ackTimeout: const Duration(milliseconds: 20));
    gw.mode = _AckMode.silent;
    await p.owner.sendText('geç');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await pumpEventQueue();
    final cid = _mine(p.owner).cid!;
    p.ownerTransports.last.deliver(jsonEncode({'t': 'msg_ack', 'cid': cid, 'delivered': 1}));
    await pumpEventQueue();
    expect(_mine(p.owner).delivery, MessageDelivery.failed);
    await p.dispose();
  });

  test('soket gönderim anında kapalı → mesaj ANINDA failed(connection), true döner', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    // Taşıyıcı kapanmış ama denetleyici henüz "done"u işlemedi (faz hâlâ active):
    // dart:io sink kapandıktan sonra add() StateError fırlatır — aynısını taklit et.
    p.ownerTransports.last.failSends = true;
    final ok = await p.owner.sendText('kopuk');
    expect(ok, isTrue, reason: 'metin artık başarısız baloncukta (yeniden dene) yaşar');
    expect(_mine(p.owner).delivery, MessageDelivery.failed);
    expect(_mine(p.owner).failure, DeliveryFailure.connection);
    await p.dispose();
  });

  test('gönderiliyor iken bağlantı koparsa bekleyenler failed(connection)', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    gw.mode = _AckMode.silent;
    await p.owner.sendText('askıda');
    expect(_mine(p.owner).delivery, MessageDelivery.sending);
    await p.ownerTransports.last.close();
    await pumpEventQueue();
    expect(_mine(p.owner).delivery, MessageDelivery.failed);
    expect(_mine(p.owner).failure, DeliveryFailure.connection);
    await p.dispose();
  });

  test('oturum yokken sendText false döner, mesaj EKLENMEZ, sebep not_connected', () async {
    final c = SessionController(
      api: HttpTokenGateApi(_Rest()),
      self: await SelfKeys.generate(),
      role: 'owner',
      socketFactory: () => throw StateError('gerekmez'),
    );
    expect(await c.sendText('erken'), isFalse);
    expect(c.messages, isEmpty);
    expect(c.sendRejectReason, 'not_connected');
    await c.dispose();
  });

  test('yeniden dene: failed → sending → sent; AYNI cid, TAZE nonce', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    gw.mode = _AckMode.offline;
    await p.owner.sendText('tekrar');
    await pumpEventQueue();
    final failed = _mine(p.owner);
    expect(failed.delivery, MessageDelivery.failed);
    final firstFrame = gw.msgFrames.last;

    gw.mode = _AckMode.deliver;
    final retryF = p.owner.retryMessage(failed.cid!);
    expect(_mine(p.owner).delivery, MessageDelivery.sending);
    expect(await retryF, isTrue);
    await pumpEventQueue();

    final m = _mine(p.owner);
    expect(m.delivery, MessageDelivery.sent);
    expect(m.text, 'tekrar');
    expect(p.owner.messages.where((x) => x.mine), hasLength(1), reason: 'yerinde güncellenir');
    final retryFrame = gw.msgFrames.last;
    expect(retryFrame['cid'], firstFrame['cid']);
    expect((retryFrame['env'] as Map)['nonce'], isNot((firstFrame['env'] as Map)['nonce']));
    expect(p.guest.messages.where((x) => !x.mine).map((x) => x.text), contains('tekrar'));
    await p.dispose();
  });

  test('yeniden dene: bilinmeyen / başarısız olmayan cid → false', () async {
    final gw = _Gw();
    final p = await _activePair(gw);
    await p.owner.sendText('iyi');
    await pumpEventQueue();
    expect(await p.owner.retryMessage(_mine(p.owner).cid!), isFalse);
    expect(await p.owner.retryMessage('yok'), isFalse);
    await p.dispose();
  });

  test('süreli mesaj: teslim durumu expiresAtMs\'i korur', () async {
    final gw = _Gw();
    final p = await _activePair(gw, ttlSec: 30);
    await p.owner.sendText('geçici');
    await pumpEventQueue();
    final m = _mine(p.owner);
    expect(m.delivery, MessageDelivery.sent);
    expect(m.expiresAtMs, 1700 + 30 * 1000);
    await p.dispose();
  });

  group('RealTokenGateSocket sözleşmesi', () {
    test('msg_ack ve cid\'li delivery_failed ayrıştırılır; cid\'siz eski şekil de', () async {
      final gw = _Gw();
      final t = _Ws('x', gw);
      final s = RealTokenGateSocket(t);
      final got = <ServerEvent>[];
      final sub = s.events.listen(got.add);
      t.deliver(jsonEncode({'t': 'msg_ack', 'cid': 'abc', 'delivered': 2}));
      t.deliver(jsonEncode({'t': 'delivery_failed', 'reason': 'rate_limited', 'cid': 'abc'}));
      t.deliver(jsonEncode({'t': 'delivery_failed', 'reason': 'peer_offline'}));
      await pumpEventQueue();
      expect(got[0], isA<MsgAck>().having((e) => e.cid, 'cid', 'abc').having((e) => e.delivered, 'n', 2));
      expect(got[1], isA<DeliveryFailed>().having((e) => e.cid, 'cid', 'abc'));
      expect(got[2], isA<DeliveryFailed>().having((e) => e.cid, 'cid', isNull));
      await sub.cancel();
      await s.close();
    });
  });
}
