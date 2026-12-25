import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/permissions/app_permissions.dart';

// 2.6 — izin köprüsü (MethodChannel "tokengate/permissions"). Durum native tarafta
// hesaplanır: granted / denied (sorulabilir) / permanentlyDenied (yalnız Ayarlar'dan).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('tokengate/permissions');
  late List<MethodCall> calls;
  Object? Function(MethodCall) reply = (_) => null;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final r = reply(call);
      if (r is PlatformException) throw r;
      return r;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('status: native yanıtı enum\'a çevrilir; izin adı kanala aynen gider', () async {
    final p = MethodChannelPermissions();
    reply = (_) => 'granted';
    expect(await p.status(AppPermission.microphone), PermissionState.granted);
    reply = (_) => 'denied';
    expect(await p.status(AppPermission.camera), PermissionState.denied);
    reply = (_) => 'permanentlyDenied';
    expect(await p.status(AppPermission.notifications), PermissionState.permanentlyDenied);
    expect(calls.map((c) => c.method), everyElement('status'));
    expect(calls.map((c) => c.arguments),
        [{'permission': 'microphone'}, {'permission': 'camera'}, {'permission': 'notifications'}]);
  });

  test('request: native sonucu döner', () async {
    reply = (_) => 'denied';
    expect(await MethodChannelPermissions().request(AppPermission.microphone),
        PermissionState.denied);
    expect(calls.single.method, 'request');
    expect(calls.single.arguments, {'permission': 'microphone'});
  });

  test('openAppSettings: kanal çağrılır, sonuç bool', () async {
    reply = (_) => true;
    expect(await MethodChannelPermissions().openAppSettings(), isTrue);
    expect(calls.single.method, 'openAppSettings');
    reply = (_) => PlatformException(code: 'x');
    expect(await MethodChannelPermissions().openAppSettings(), isFalse);
  });

  test('kanal yok / hata / bilinmeyen yanıt → granted (eski örtük akış bozulmaz)', () async {
    reply = (_) => PlatformException(code: 'x');
    expect(await MethodChannelPermissions().status(AppPermission.microphone),
        PermissionState.granted);
    reply = (_) => 'weird';
    expect(await MethodChannelPermissions().request(AppPermission.camera),
        PermissionState.granted);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    expect(await MethodChannelPermissions().status(AppPermission.notifications),
        PermissionState.granted);
  });
}
