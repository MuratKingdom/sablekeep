import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../l10n/app_localizations.dart';
import 'api/http_token_gate_api.dart' show RestTransport;
import 'app_version.dart';
import 'safe_log.dart';

/// AUDIT_2026-10-05 (mobil) — global hata yakalama.
///
/// Zero-Trace kuralı: üçüncü taraf crash SDK'sı YOK (çökme raporu = cihaz/oturum metadata'sı).
/// Hata yalnız TÜR ADIYLA [SafeLog]'a düşer (release'de no-op); istisna mesajı ve stack
/// kaydedilmez, çünkü token, oda kimliği gibi değerler taşıyabilir.
///
/// 2.8 — [reporter] verilirse ve kullanıcı Ayarlar'dan AÇMIŞSA (varsayılan KAPALI) aynı tür
/// adı bellekteki sayaca eklenir; bkz. [DiagnosticsReporter].
void installErrorCapture({DiagnosticsReporter? reporter}) {
  FlutterError.onError = (details) {
    SafeLog.event('flutter_error', errorContext(details.exception));
    reporter?.record(details.exception);
    if (kDebugMode) FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    SafeLog.event('uncaught_async_error', errorContext(error));
    reporter?.record(error);
    return true; // ele alındı — süreç ayakta kalır
  };
  // Debug'da Flutter'ın ayrıntılı kırmızı ekranı geliştirmeye yardım eder; release'de
  // gri boş ekran yerine kullanıcının dilinde sade bir mesaj.
  if (!kDebugMode) ErrorWidget.builder = friendlyErrorWidget;
}

/// İçeriksiz hata bağlamı: yalnız tür adı.
Map<String, Object?> errorContext(Object error) => {'type': error.runtimeType.toString()};

/// Release hata ekranı. İstisna metni GÖSTERİLMEZ. Yerelleştirme ağacı dışında
/// (çok erken hata) İngilizce'ye düşer.
Widget friendlyErrorWidget(FlutterErrorDetails details) => Builder(builder: (context) {
      final l = Localizations.of<AppLocalizations>(context, AppLocalizations) ??
          lookupAppLocalizations(const Locale('en'));
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Text(
          l.errorWidgetMessage,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 14, color: Color(0xFF6B6B6B)),
        ),
      );
    });

// ═══════════════════════════════════════════════════════════════════════════════
// 2.8 — OPSİYONEL içeriksiz hata sayacı (varsayılan KAPALI)
// ═══════════════════════════════════════════════════════════════════════════════

/// Sunucu sözleşmesi (apps/api/src/modules/diagnostics/dto.ts). İstemci aynı sınırları
/// GÖNDERMEDEN önce uygular: sunucu forbidNonWhitelisted ile fazlasını 400'le reddeder.
const int kDiagnosticsMaxTypes = 20;
const int kDiagnosticsMaxCount = 1000;
const String kDiagnosticsPath = '/diagnostics/errors';
final RegExp _errorTypePattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,63}$');
final RegExp _appVersionPattern =
    RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}(?:-[0-9A-Za-z.]{1,12})?(?:\+\d{1,6})?$');

/// Bellekte tutulan farklı tür sayısının üst sınırı (gönderimde en sık 20'si gider).
const int _maxTrackedTypes = 50;

/// Dart runtimeType adını sunucu desenine indirger: generic kısmı atılır
/// (`List<int>` → `List`), izinsiz karakter `_` olur, rakamla başlayana `_` eklenir,
/// 64 karaktere kırpılır. Hiçbir şey kalmazsa null (gönderilmez).
String? sanitizeErrorType(String raw) {
  final base = raw.split('<').first;
  var s = base.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
  if (s.isEmpty) return null;
  if (RegExp(r'^[0-9]').hasMatch(s)) s = '_$s';
  if (s.length > 64) s = s.substring(0, 64);
  return _errorTypePattern.hasMatch(s) ? s : null;
}

/// Gönderilecek gövde — TAM şema bu üç alandır (cihaz/kullanıcı/oda kimliği, zaman,
/// mesaj, stack YOK). Gönderilecek bir şey yoksa ya da sürüm desene uymuyorsa null.
Map<String, Object>? buildDiagnosticsPayload({
  required String appVersion,
  required Map<String, int> counts,
}) {
  if (appVersion.length > 32 || !_appVersionPattern.hasMatch(appVersion)) return null;
  final valid = counts.entries
      .where((e) => e.value >= 1 && _errorTypePattern.hasMatch(e.key))
      .toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  if (valid.isEmpty) return null;
  return {
    'appVersion': appVersion,
    'platform': 'android',
    'counts': <String, int>{
      for (final e in valid.take(kDiagnosticsMaxTypes))
        e.key: e.value > kDiagnosticsMaxCount ? kDiagnosticsMaxCount : e.value,
    },
  };
}

/// Kullanıcının tercihi (yalnız bir bool). Varsayılan KAPALI.
abstract interface class DiagnosticsPreference {
  Future<bool> read();
  Future<void> write(bool enabled);
}

class InMemoryDiagnosticsPreference implements DiagnosticsPreference {
  bool _value = false;
  @override
  Future<bool> read() async => _value;
  @override
  Future<void> write(bool enabled) async => _value = enabled;
}

class SecureStorageDiagnosticsPreference implements DiagnosticsPreference {
  SecureStorageDiagnosticsPreference({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'tg_diagnostics_enabled';
  final FlutterSecureStorage _storage;

  @override
  Future<bool> read() async => await _storage.read(key: _key) == 'true';

  @override
  Future<void> write(bool enabled) => _storage.write(key: _key, value: '$enabled');
}

/// 2.8 — içeriksiz hata sayacı. KAPALIYKEN hiçbir şey sayılmaz ve gönderilmez.
///
/// AÇIKKEN: hata TÜR ADLARI bellekte sayılır; saatte EN FAZLA bir kez (ve uygulama arka
/// plana geçerken) `{appVersion, platform, counts}` [RestTransport] ile gönderilir.
/// Transport yoksa (demo mod) gönderim yapılmaz. Kapatmak bekleyen sayaçları siler.
class DiagnosticsReporter extends ChangeNotifier {
  DiagnosticsReporter({
    required DiagnosticsPreference preference,
    required RestTransport? transport,
    String appVersion = kAppVersion,
    DateTime Function()? now,
    this.minInterval = const Duration(hours: 1),
  })  : _preference = preference,
        _transport = transport,
        _appVersion = appVersion,
        _now = now ?? DateTime.now;

  final DiagnosticsPreference _preference;
  final RestTransport? _transport;
  final String _appVersion;
  final DateTime Function() _now;
  final Duration minInterval;

  bool _enabled = false;
  final Map<String, int> _counts = {};
  DateTime? _lastAttempt;
  bool _sending = false;

  bool get enabled => _enabled;
  Map<String, int> get pendingCounts => Map.unmodifiable(_counts);

  /// Kayıtlı tercihi yükler. Okunamazsa KAPALI kalır.
  Future<void> load() async {
    try {
      _enabled = await _preference.read();
    } on Object {
      _enabled = false;
    }
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    if (!value) _counts.clear();
    notifyListeners();
    try {
      await _preference.write(value);
    } on Object {
      // Yazılamazsa bu oturumda geçerli; sonraki açılışta varsayılan (KAPALI) döner.
    }
  }

  /// Yalnız TÜR ADI sayılır; istisna mesajı/stack hiç okunmaz.
  void record(Object error) {
    if (!_enabled) return;
    final type = sanitizeErrorType(error.runtimeType.toString());
    if (type == null) return;
    final current = _counts[type];
    if (current == null && _counts.length >= _maxTrackedTypes) return;
    final next = (current ?? 0) + 1;
    _counts[type] = next > kDiagnosticsMaxCount ? kDiagnosticsMaxCount : next;
  }

  /// Gönderim denemesi. Kapalı / transport yok / sayaç boş / son denemeden bu yana
  /// [minInterval] dolmadıysa hiçbir şey yapılmaz. true = gönderildi.
  Future<bool> flush() async {
    final transport = _transport;
    if (!_enabled || transport == null || _counts.isEmpty || _sending) return false;
    final last = _lastAttempt;
    if (last != null && _now().difference(last) < minInterval) return false;
    final payload = buildDiagnosticsPayload(appVersion: _appVersion, counts: _counts);
    if (payload == null) return false;
    _lastAttempt = _now();
    _sending = true;
    final sent = Map<String, int>.of(payload['counts']! as Map<String, int>);
    try {
      final r = await transport.post(kDiagnosticsPath, body: payload);
      if (r.statusCode >= 200 && r.statusCode < 300) {
        _subtract(sent);
        return true;
      }
      // 4xx: sözleşme reddi — aynı gövdeyi tekrar tekrar göndermek anlamsız, atılır.
      if (r.statusCode >= 400 && r.statusCode < 500) _counts.clear();
      SafeLog.event('diagnostics_rejected', {'status': r.statusCode});
      return false;
    } on Object catch (e) {
      // Ağ yok / zaman aşımı → sayaçlar korunur, sonraki aralıkta yeniden denenir.
      SafeLog.event('diagnostics_send_failed', errorContext(e));
      return false;
    } finally {
      _sending = false;
    }
  }

  void _subtract(Map<String, int> sent) {
    for (final e in sent.entries) {
      final left = (_counts[e.key] ?? 0) - e.value;
      if (left > 0) {
        _counts[e.key] = left;
      } else {
        _counts.remove(e.key);
      }
    }
  }

  /// Uygulama yaşam döngüsüne bağlar: arka plana geçerken ve saatte bir [flush].
  /// Dönen fonksiyon bağlantıyı söker.
  VoidCallback attachToLifecycle() {
    final listener = AppLifecycleListener(onPause: () => unawaited(flush()));
    final timer = Timer.periodic(minInterval, (_) => unawaited(flush()));
    return () {
      listener.dispose();
      timer.cancel();
    };
  }
}
