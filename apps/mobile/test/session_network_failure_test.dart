import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';

// Ağ yokken (çevrimdışı / TLS / zaman aşımı) oturum denetleyicisi:
//  - hiçbir istisna dışarı SIZMAZ,
//  - faz joining/connecting'de TAKILI KALMAZ (error + içeriksiz kod),
//  - çıkış (leave/close) ASLA fırlatmaz; sunucuya ulaşılamadığını dürüstçe bildirir.

/// Her isteği belirli bir hatayla (ya da hiç bitmeyerek) karşılayan sahte REST.
class _FailingRest implements RestTransport {
  _FailingRest(this.error, {this.hang = false});
  final Object error;
  final bool hang;
  final calls = <String>[];

  Future<RestResponse> _fail(String path) {
    calls.add(path);
    if (hang) return Completer<RestResponse>().future;
    return Future.error(error);
  }

  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) =>
      _fail(path);

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) =>
      _fail(path);
}

/// Yanıtı yola göre belirlenen sahte REST.
class _ScriptedRest implements RestTransport {
  _ScriptedRest(this.responses);
  final Map<String, RestResponse> responses;
  final calls = <String>[];
  @override
  Future<RestResponse> post(String path,
      {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async {
    calls.add(path);
    return responses[path] ?? const RestResponse(404, {});
  }

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async {
    calls.add(path);
    return responses[path] ?? const RestResponse(404, {});
  }
}

/// Hiç yanıt vermeyen WS taşıyıcı (auth frame'i yutulur).
class _SilentWs implements WsTransport {
  final _in = StreamController<String>.broadcast();
  @override
  Stream<String> get incoming => _in.stream;
  @override
  void send(String frame) {}
  @override
  Future<void> close() async {
    if (!_in.isClosed) await _in.close();
  }
}

final _network = ApiException(0, 'network');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SelfKeys self;

  setUpAll(() async => self = await SelfKeys.generate());
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('tokengate/capture_guard'), (call) async => true);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('tokengate/capture_guard'), null);
  });

  SessionController mk(RestTransport rest,
          {String role = 'participant',
          RealTokenGateSocket Function()? socket,
          Duration leaveTimeout = const Duration(seconds: 6)}) =>
      SessionController(
        api: HttpTokenGateApi(rest),
        self: self,
        role: role,
        socketFactory: socket ?? () => RealTokenGateSocket(_SilentWs()),
        sleeper: (_) async {},
        pollInterval: const Duration(milliseconds: 5),
        leaveTimeout: leaveTimeout,
      );

  group('katılım yolları', () {
    test('joinWithToken ağ hatası → error(network), joining\'de takılmaz', () async {
      final c = mk(_FailingRest(_network));
      final r = await c.joinWithToken('tg_TOKEN');
      expect(r, isNull);
      expect(c.phase, SessionPhase.error);
      expect(c.errorCode, 'network');
      await c.dispose();
    });

    test('joinWithToken beklenmeyen (ApiException olmayan) hata → error, sızmaz', () async {
      final c = mk(_FailingRest(StateError('boom')));
      final r = await c.joinWithToken('tg_TOKEN');
      expect(r, isNull);
      expect(c.phase, SessionPhase.error);
      expect(c.errorCode, isNotNull);
      await c.dispose();
    });

    test('joinWithToken bozuk gövde (eksik alan) → error, joining\'de takılmaz', () async {
      final c = mk(_ScriptedRest({'/rooms/join': const RestResponse(200, {'roomId': 'r'})}));
      final r = await c.joinWithToken('tg_TOKEN');
      expect(r, isNull);
      expect(c.phase, SessionPhase.error);
      await c.dispose();
    });

    test('joinAndAwaitApproval ağ hatası → error(network); poll başlamaz', () async {
      final rest = _FailingRest(_network);
      final c = mk(rest);
      await c.joinAndAwaitApproval('tg_TOKEN');
      expect(c.phase, SessionPhase.error);
      expect(c.errorCode, 'network');
      final before = rest.calls.length;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(rest.calls.length, before, reason: 'hatadan sonra poll sürmemeli');
      await c.dispose();
    });

    test('owner bağlantısı kurulamazsa (soket fabrikası patlar) → error(network), sızmaz',
        () async {
      final c = mk(_ScriptedRest({}),
          role: 'owner', socket: () => throw const SocketExceptionLike());
      await c.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
      expect(c.phase, SessionPhase.error);
      expect(c.errorCode, 'network');
      await c.dispose();
    });
  });

  group('owner lobi kararları çevrimdışı', () {
    Future<SessionController> ownerConnected(RestTransport rest) async {
      final c = mk(rest, role: 'owner');
      await c.connectAsOwnerAndWatchLobby(ownerJwt: 'owner.jwt', roomId: 'room-1');
      return c;
    }

    test('approve ağ hatası → false + errorCode network, fırlatmaz', () async {
      final c = await ownerConnected(_FailingRest(_network));
      expect(await c.approveCandidate('cand-1'), isFalse);
      expect(c.errorCode, 'network');
      await c.dispose();
    });

    test('reject ağ hatası → false + errorCode network, fırlatmaz', () async {
      final c = await ownerConnected(_FailingRest(_network));
      expect(await c.rejectCandidate('cand-1'), isFalse);
      expect(c.errorCode, 'network');
      await c.dispose();
    });

    test('lobi poll\'unda ağ hatası dışarı sızmaz (zamanlayıcı ayakta kalır)', () async {
      final rest = _FailingRest(_network);
      final c = await ownerConnected(rest);
      // Gerçek zamanlayıcı: yük altında da deterministik olsun diye sınırlı bekleme döngüsü.
      int polls() => rest.calls.where((p) => p.endsWith('/waiting')).length;
      for (var i = 0; i < 200 && polls() < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(polls(), greaterThan(1));
      await c.dispose();
    });
  });

  group('çıkış (leave/close)', () {
    Future<SessionController> connected(RestTransport rest, {String role = 'participant',
        Duration leaveTimeout = const Duration(seconds: 6)}) async {
      final c = mk(rest, role: role, leaveTimeout: leaveTimeout);
      await c.connect(jwt: 'member.jwt', roomId: 'room-1');
      return c;
    }

    test('requestLeave çevrimdışı → fırlatmaz, notConfirmed döner', () async {
      final c = await connected(_FailingRest(_network));
      expect(await c.requestLeave(), LeaveOutcome.notConfirmed);
      await c.dispose();
    });

    test('requestLeave beklenmeyen hata → fırlatmaz, notConfirmed', () async {
      final c = await connected(_FailingRest(StateError('x')));
      expect(await c.requestLeave(), LeaveOutcome.notConfirmed);
      await c.dispose();
    });

    test('requestLeave asılı kalan istek → sınırlı sürede notConfirmed', () async {
      final c = await connected(_FailingRest(_network, hang: true),
          leaveTimeout: const Duration(milliseconds: 20));
      expect(await c.requestLeave(), LeaveOutcome.notConfirmed);
      await c.dispose();
    });

    test('requestLeave başarı → left; son üye/owner çıkışı → roomClosed', () async {
      final ok = await connected(_ScriptedRest(
          {'/rooms/room-1/leave': const RestResponse(200, {'roomClosed': false})}));
      expect(await ok.requestLeave(), LeaveOutcome.left);
      await ok.dispose();

      final closed = await connected(_ScriptedRest(
          {'/rooms/room-1/leave': const RestResponse(200, {'roomClosed': true})}));
      expect(await closed.requestLeave(), LeaveOutcome.roomClosed);
      await closed.dispose();
    });

    test('requestLeave: oda sunucuda zaten yok (404) → left (yapılacak bir şey kalmadı)',
        () async {
      final c = await connected(_ScriptedRest({
        '/rooms/room-1/leave': const RestResponse(404, {'code': 'room_not_found'}),
      }));
      expect(await c.requestLeave(), LeaveOutcome.left);
      await c.dispose();
    });

    test('requestLeave henüz üye olmayan (bekleyen) misafir → notMember, istek YOK', () async {
      final rest = _ScriptedRest({
        '/rooms/join': const RestResponse(200, {
          'candidateId': 'cand-1',
          'roomId': 'room-1',
          'waitingJwt': 'waiting.jwt',
          'status': 'waiting',
        }),
      });
      final c = mk(rest);
      await c.joinWithToken('tg_TOKEN');
      rest.calls.clear();
      expect(await c.requestLeave(), LeaveOutcome.notMember);
      expect(rest.calls, isEmpty);
      await c.dispose();
    });

    test('requestClose çevrimdışı → false, fırlatmaz; başarı → true', () async {
      final off = await connected(_FailingRest(_network), role: 'owner');
      expect(await off.requestClose(), isFalse);
      expect(off.errorCode, 'network');
      await off.dispose();

      final on = await connected(
          _ScriptedRest({'/rooms/room-1/end': const RestResponse(200, {})}),
          role: 'owner');
      expect(await on.requestClose(), isTrue);
      await on.dispose();
    });

    test('requestClose asılı kalan istek → sınırlı sürede false', () async {
      final c = await connected(_FailingRest(_network, hang: true),
          role: 'owner', leaveTimeout: const Duration(milliseconds: 20));
      expect(await c.requestClose(), isFalse);
      await c.dispose();
    });
  });
}

/// Soket fabrikasının kurulumda fırlattığı (dart:io'suz) temsili hata.
class SocketExceptionLike implements Exception {
  const SocketExceptionLike();
}
