import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../safe_log.dart';

/// View-once secure viewer durum makinesi (UI-agnostik, test edilebilir).
/// Kurallar: ilk açılış PASS / ikinci FAIL (view-once); TTL geçti → expired;
/// capture/background → captured (black/locked); consume → consumed.
enum SecureViewerState { locked, viewing, captured, consumed, expired }

class SecureMediaViewerController extends ChangeNotifier {
  final int expiresAtMs;
  SecureViewerState _state = SecureViewerState.locked;
  bool _opened = false;

  SecureMediaViewerController(this.expiresAtMs);

  SecureViewerState get state => _state;
  bool get isBlocked => _state == SecureViewerState.captured || _state == SecureViewerState.expired;

  void _set(SecureViewerState s) {
    _state = s;
    notifyListeners();
  }

  /// İlk açılış. View-once: ikinci çağrı false. TTL geçti → expired + false.
  bool open(int nowMs) {
    if (nowMs >= expiresAtMs) {
      _set(SecureViewerState.expired);
      return false;
    }
    if (_opened) return false;
    _opened = true;
    _set(SecureViewerState.viewing);
    return true;
  }

  void onCaptureEvent() {
    if (_state == SecureViewerState.viewing) _set(SecureViewerState.captured);
  }

  void onBackground() {
    if (_state == SecureViewerState.viewing) _set(SecureViewerState.captured);
  }

  void consume() {
    if (_state == SecureViewerState.viewing || _state == SecureViewerState.captured) {
      _set(SecureViewerState.consumed);
    }
  }

  void expire() => _set(SecureViewerState.expired);
}

/// `enableSecure` sonucu — DÜRÜST rapor (Invariant #8).
/// [secured] = platform gerçekten FLAG_SECURE eşdeğeri screenshot/recording korumasını uyguladı mı?
/// iOS'ta FLAG_SECURE eşdeğeri YOK → secured=false, reason='ios_no_flag_secure' (sessiz "başarı" YOK).
class CaptureProtectionResult {
  final bool secured;
  final String? reason;
  const CaptureProtectionResult(this.secured, {this.reason});
}

/// Native capture guard köprüsü (platform channel). Test'te `platform` mock'lanır.
/// DÜRÜSTLÜK: desteklenen cihazlarda (Android FLAG_SECURE) engellenir/karartılır; iOS'ta
/// screenshot ENGELLENEMEZ (yalnız app-switcher gizleme + SONRADAN tespit) → dürüstçe raporlanır.
class CaptureGuard {
  static const MethodChannel _channel = MethodChannel('tokengate/capture_guard');
  final MethodChannel platform;

  CaptureGuard({MethodChannel? platform}) : platform = platform ?? _channel;

  bool? _lastSecured;

  /// Son enableSecure çağrısında gerçek koruma etkinleşti mi? (null = henüz çağrılmadı.)
  bool? get isSecureSupported => _lastSecured;

  /// Native `enableSecure` sonucunu (Android: bool true / iOS: {'secured': false, ...}) yorumlar.
  CaptureProtectionResult _interpret(Object? res) {
    if (res is bool) return CaptureProtectionResult(res);
    if (res is Map) {
      final secured = res['secured'] == true;
      final reason = res['reason'];
      return CaptureProtectionResult(secured, reason: reason is String ? reason : null);
    }
    // Beklenmeyen/boş sonuç → doğrulanamaz; dürüstçe "desteklenmiyor" say.
    return const CaptureProtectionResult(false, reason: 'unknown_platform_response');
  }

  /// Hassas ekranda Android FLAG_SECURE (iOS: black overlay yönetimi native tarafta).
  /// DÖNÜŞ: gerçekten korunuyor mu? Desteklenmeyen platformda SESSİZCE BAŞARILI DÖNMEZ —
  /// 'capture_protection_unavailable' loglar ve secured=false döner (Invariant #8).
  Future<CaptureProtectionResult> enableSecure() async {
    try {
      final res = await platform.invokeMethod<Object?>('enableSecure');
      final result = _interpret(res);
      _lastSecured = result.secured;
      if (!result.secured) {
        SafeLog.event('capture_protection_unavailable',
            {'reason': result.reason ?? 'unsupported'});
      }
      return result;
    } on PlatformException {
      _lastSecured = false;
      SafeLog.event('capture_protection_unavailable', const {'reason': 'platform_error'});
      return const CaptureProtectionResult(false, reason: 'platform_error');
    } on MissingPluginException {
      // Plugin kayıtlı değil (web/desktop/test) → dürüstçe desteklenmiyor.
      _lastSecured = false;
      SafeLog.event('capture_protection_unavailable', const {'reason': 'plugin_missing'});
      return const CaptureProtectionResult(false, reason: 'plugin_missing');
    }
  }

  Future<void> disableSecure() async {
    try {
      await platform.invokeMethod<void>('disableSecure');
    } on PlatformException {
      /* noop */
    } on MissingPluginException {
      /* noop */
    }
  }

  /// Native → Dart olay yönlendirmesi (Faz 6.9 ölü-kod düzeltmesi):
  ///   captureStateChanged → onCaptureEvent (black overlay)
  ///   appBackgrounded     → onBackground (black/locked)
  ///   appForegrounded     → onForeground
  ///   screenshotDetected  → onScreenshot (içeriksiz security_event relay'i çağıranın işi)
  /// Handler kaydı yoksa native olaylar sessizce düşerdi (ölü kod). Bunu bağlar.
  void registerHandlers({
    VoidCallback? onCaptureEvent,
    VoidCallback? onBackground,
    VoidCallback? onForeground,
    VoidCallback? onScreenshot,
  }) {
    platform.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'captureStateChanged':
          onCaptureEvent?.call();
        case 'appBackgrounded':
          onBackground?.call();
        case 'appForegrounded':
          onForeground?.call();
        case 'screenshotDetected':
          onScreenshot?.call();
        default:
          break; // bilinmeyen native çağrı → yok say (içerik loglanmaz)
      }
      return null;
    });
  }

  /// Kayıtlı handler'ı kaldırır (ekran/oturum kapanışında).
  void clearHandlers() => platform.setMethodCallHandler(null);
}

/// Route-aware FLAG_SECURE koruması. HASSAS ekranları (chat, safety-number, waiting,
/// view-once) saran widget: mount olunca `enableSecure`, unmount olunca `disableSecure`.
/// Böylece koruma yalnız view-once medyada değil, çözülmüş sohbet + güvenlik-numarası +
/// bekleme ekranlarında da uygulanır (Faz 6.9 kapsam düzeltmesi).
// CİHAZ TESTİ BULGUSU (2026-08-17) — FLAG_SECURE'ün GERÇEK sınırı.
//
// İki cihazda ekran kaydı denendi:
//  - Samsung: kayıt HİÇ başlamadı (üretici katmanı tamamen engelledi).
//  - Xiaomi : ekran KARARDI (görüntü korundu) ama **SES kaydedildi**.
//
// Yani FLAG_SECURE bir GÖRÜNTÜ korumasıdır; mikrofondan/sistemden alınan sesi
// engellemez ve davranış üreticiye göre değişir. Kullanıcıya "ekran korumalı"
// denirken bunun sesi kapsamadığı gizlenmemelidir (invariant #8: dürüstlük).
// G1: kullanıcıya gösterilen uyarı metni ARB'dedir → `callAudioCaveat`.

class SecureScreen extends StatefulWidget {
  const SecureScreen({super.key, required this.child, CaptureGuard? guard})
      : _guard = guard;

  final Widget child;
  final CaptureGuard? _guard;

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  late final CaptureGuard _guard = widget._guard ?? CaptureGuard();

  /// AKTİF SecureScreen sayacı (FLAG_SECURE global pencere bayrağıdır).
  /// İç içe secure route'larda (chat üstüne safety/viewer push→pop) üstteki ekran
  /// kapanınca bayrağın DÜŞMEMESİ için: yalnız SON secure ekran kapanınca disable.
  static int _activeCount = 0;

  @override
  void initState() {
    super.initState();
    _activeCount++;
    unawaited(_guard.enableSecure()); // idempotent; her mount'ta tazelenir
  }

  @override
  void dispose() {
    _activeCount--;
    if (_activeCount <= 0) {
      _activeCount = 0;
      unawaited(_guard.disableSecure());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
