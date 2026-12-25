import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/ws_channel_transport.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 2.4 — WebSocket heartbeat / yarı-açık (half-open) bağlantı tespiti.
// Yarı-açık: soket "açık" görünür ama hiçbir frame gelmez (NAT düştü, şebeke değişti).
// İstemci uygulama düzeyinde `ping` yollar; art arda yanıt gelmezse bağlantıyı ölü sayıp
// mevcut yeniden bağlanma merdivenini başlatır. Gerçek soket YOK — fake taşıyıcı.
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

/// Sunucu taklidi: auth → auth_ok, ping → pong. [silent] iken HİÇBİR frame teslim
/// etmez ve kapanış da bildirmez (yarı-açık bağlantının tam tanımı).
class _Ws implements WsTransport {
  final _in = StreamController<String>.broadcast();
  bool silent = false;
  int pings = 0;
  bool closed = false;

  void _deliver(Map<String, Object?> ev) {
    if (silent || _in.isClosed) return;
    scheduleMicrotask(() {
      if (!silent && !_in.isClosed) _in.add(jsonEncode(ev));
    });
  }

  @override
  Stream<String> get incoming => _in.stream;

  @override
  void send(String frame) {
    final j = jsonDecode(frame) as Map<String, dynamic>;
    switch (j['t']) {
      case 'auth':
        _deliver({'t': 'auth_ok', 'memberId': 'me', 'role': 'owner'});
      case 'ping':
        pings++;
        _deliver({'t': 'pong'});
    }
  }

  @override
  Future<void> close() async {
    closed = true;
    if (!_in.isClosed) await _in.close();
  }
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

  Future<(SessionController, List<_Ws>)> connected() async {
    final transports = <_Ws>[];
    final c = SessionController(
      api: HttpTokenGateApi(_Rest()),
      self: await SelfKeys.generate(),
      role: 'owner',
      socketFactory: () {
        final t = _Ws();
        transports.add(t);
        return RealTokenGateSocket(t);
      },
      sleeper: (_) async {},
      now: () => 1700,
      heartbeatInterval: const Duration(milliseconds: 20),
    );
    await c.connect(jwt: 'JWT', roomId: 'oda');
    await pumpEventQueue();
    return (c, transports);
  }

  test('sağlıklı bağlantıda periyodik ping gider ve yeniden bağlanılmaz', () async {
    final (c, transports) = await connected();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await pumpEventQueue();
    expect(transports, hasLength(1), reason: 'pong geliyorken bağlantı ölü sayılmamalı');
    expect(transports.single.pings, greaterThanOrEqualTo(3));
    expect(c.phase, isNot(SessionPhase.error));
    await c.dispose();
  });

  test('yarı-açık bağlantı (hiç frame gelmiyor) → eski soket kapatılır, YENİDEN bağlanılır', () async {
    final (c, transports) = await connected();
    expect(transports, hasLength(1));

    transports.single.silent = true; // NAT düştü: soket açık sanılıyor, hiçbir şey gelmiyor
    for (var i = 0; i < 20 && transports.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await pumpEventQueue();
    }

    expect(transports.length, greaterThanOrEqualTo(2),
        reason: 'yarı-açık bağlantı tespit edilip yeniden bağlanılmalı');
    expect(transports.first.closed, isTrue, reason: 'ölü soket bırakılmamalı');
    expect(c.phase, isNot(SessionPhase.error), reason: 'tek kopuş hata ekranı değildir');

    // Yeni bağlantı sağlıklı: tekrar tekrar yeniden bağlanma döngüsüne girmez.
    final afterReconnect = transports.length;
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await pumpEventQueue();
    expect(transports.length, afterReconnect);
    await c.dispose();
  });

  test('açık çıkıştan sonra heartbeat durur (ping gönderilmez, yeniden bağlanılmaz)', () async {
    final (c, transports) = await connected();
    await c.dispose();
    final pingsAtDispose = transports.single.pings;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(transports.single.pings, pingsAtDispose);
    expect(transports, hasLength(1));
  });

  group('WsChannelTransport', () {
    test('protokol düzeyi ping aralığı ayarlanır (dart:io: pong gelmezse soket kapanır)', () {
      Duration? captured;
      HttpClient? capturedClient;
      final t = WsChannelTransport.connect(
        Uri.parse('wss://example.invalid/ws'),
        connector: (url, {customClient, pingInterval}) {
          captured = pingInterval;
          capturedClient = customClient;
          return _FakeChannel();
        },
      );
      expect(captured, wsPingInterval);
      expect(wsPingInterval, const Duration(seconds: 20));
      expect(capturedClient, isNull);
      unawaited(t.close());
    });
  });
}

class _FakeChannel implements WebSocketChannel {
  final _ctrl = StreamController<dynamic>();
  @override
  Stream<dynamic> get stream => _ctrl.stream;
  @override
  WebSocketSink get sink => _FakeSink();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSink implements WebSocketSink {
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
