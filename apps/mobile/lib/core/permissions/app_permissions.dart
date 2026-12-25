import 'package:flutter/services.dart';

import '../safe_log.dart';

/// 2.6 — uygulamanın çalışma zamanında sorduğu izinler.
enum AppPermission { microphone, camera, notifications }

/// Native tarafta hesaplanan izin durumu.
///
///  - [granted]: verilmiş.
///  - [denied]: verilmemiş ama SORULABİLİR (hiç sorulmadı ya da bir kez reddedildi).
///  - [permanentlyDenied]: sistem artık sormuyor; yalnız uygulama Ayarları'ndan açılır.
enum PermissionState { granted, denied, permanentlyDenied }

/// İzin köprüsünün soyut yüzü (testler sahte uygulama verir).
abstract interface class PermissionGateway {
  Future<PermissionState> status(AppPermission permission);
  Future<PermissionState> request(AppPermission permission);
  Future<bool> openAppSettings();
}

/// Android köprüsü — MethodChannel "tokengate/permissions" (MainActivity.kt).
/// Yeni eklenti YOK: durum `checkSelfPermission` + `shouldShowRequestPermissionRationale`
/// + native SharedPreferences'taki "daha önce soruldu" bayrağıyla hesaplanır.
///
/// HATA DAVRANIŞI: kanal yoksa (test/desktop) ya da hata verirse `granted` döner. Bu,
/// 2.6 öncesi akışı korur: çağrıda izin yine `getUserMedia` tarafından örtük istenir,
/// bildirim kartı hiç görünmez. Köprü bozulduğunda kullanıcıyı çağrıdan KİLİTLEMEYİZ.
class MethodChannelPermissions implements PermissionGateway {
  MethodChannelPermissions({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('tokengate/permissions');

  final MethodChannel _channel;

  @override
  Future<PermissionState> status(AppPermission permission) =>
      _state('status', permission);

  @override
  Future<PermissionState> request(AppPermission permission) =>
      _state('request', permission);

  @override
  Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<PermissionState> _state(String method, AppPermission permission) async {
    try {
      final raw = await _channel
          .invokeMethod<String>(method, {'permission': permission.name});
      return switch (raw) {
        'granted' => PermissionState.granted,
        'denied' => PermissionState.denied,
        'permanentlyDenied' => PermissionState.permanentlyDenied,
        _ => PermissionState.granted,
      };
    } on PlatformException {
      SafeLog.event('permission_bridge_error', {'method': method});
      return PermissionState.granted;
    } on MissingPluginException {
      return PermissionState.granted;
    }
  }
}
