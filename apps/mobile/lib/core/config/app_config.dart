/// Çalışma-zamanı/derleme-zamanı yapılandırma — pilot APK için `--dart-define`.
///
/// Hardcode URL YOK. Üretim build'inde:
///   flutter build apk --release \
///     --dart-define=TG_API_BASE_URL=https://api.example \
///     --dart-define=TG_GATEWAY_WS_URL=wss://gw.example/ws
///
/// GÜVENLİK:
///  - Bu değerler "gizli" değildir; yalnız endpoint adresleridir (secret değil).
///  - `--dart-define` derleme-zamanı sabittir; loglanmaz (SafeLog yalnız host'u maskeli verir).
///  - Konfigüre EDİLMEZSE uygulama demo (mock) modda açılır; gerçek backend'e bağlanmaz.
library;

import 'package:flutter/foundation.dart';

/// API/Gateway transport seçimi. `demo` gerçek ağ yapmaz (in-memory mock).
enum TransportMode { demo, live }

/// İçeriksiz, immutable yapılandırma. `String.fromEnvironment` derleme-zamanı okur.
class AppConfig {
  final String apiBaseUrl;
  final String gatewayWsUrl;

  /// LOCAL PILOT bayrağı (derleme-zamanı `TG_LOCAL_PILOT`). Test'te doğrudan verilebilir.
  final bool localPilot;

  /// SEC-GAP #3 — TLS SPKI SHA-256 pin'leri (virgülle ayrılmış base64;
  /// `--dart-define=TG_TLS_SPKI_PINS`). Boşsa pinning kapalı (yalnız OS CA doğrulaması).
  /// Pin'ler secret DEĞİLDİR (public key hash'i) ama CI/deploy'dan gelir — hardcode YOK.
  final String tlsSpkiPins;

  const AppConfig({
    required this.apiBaseUrl,
    required this.gatewayWsUrl,
    this.localPilot = false,
    this.tlsSpkiPins = '',
  });

  static const String _apiBaseUrl =
      String.fromEnvironment('TG_API_BASE_URL', defaultValue: '');
  static const String _gatewayWsUrl =
      String.fromEnvironment('TG_GATEWAY_WS_URL', defaultValue: '');

  /// LOCAL PILOT bayrağı — YALNIZ on-device 2-cihaz demo için cleartext (http/ws) izni.
  /// `--dart-define=TG_LOCAL_PILOT=true`. Üretimde (release) YOK SAYILIR: cleartext asla kabul
  /// edilmez (aşağıdaki `isLocalPilot` `kDebugMode` ile kapılıdır). Production CANLI rozetiyle
  /// KARIŞTIRILMAZ (ayrı LOCAL PILOT rozeti gösterilir).
  static const bool _localPilotFlag =
      bool.fromEnvironment('TG_LOCAL_PILOT', defaultValue: false);

  static const String _tlsSpkiPins =
      String.fromEnvironment('TG_TLS_SPKI_PINS', defaultValue: '');

  /// Derleme-zamanı dart-define değerlerinden yapılandırma.
  static const AppConfig fromEnvironment = AppConfig(
    apiBaseUrl: _apiBaseUrl,
    gatewayWsUrl: _gatewayWsUrl,
    localPilot: _localPilotFlag,
    tlsSpkiPins: _tlsSpkiPins,
  );

  /// Her iki endpoint de verilmiş ve HTTPS/WSS ise canlı moda hazır.
  bool get isConfigured => apiBaseUrl.isNotEmpty && gatewayWsUrl.isNotEmpty;

  /// Pilotta yalnız güvenli taşıma kabul edilir (cleartext reddedilir).
  bool get isSecureTransport =>
      apiBaseUrl.startsWith('https://') && gatewayWsUrl.startsWith('wss://');

  /// LOCAL PILOT etkin mi? Yalnız DEBUG build + bayrak + endpoint'ler verilmiş.
  /// Release build'de DAİMA false (cleartext güvenli-değil-transport asla live olmaz).
  bool get isLocalPilot => kDebugMode && localPilot && isConfigured;

  /// TLS SPKI pinning etkin mi? (Pin verilmişse pinli transport kurulur — yalnız
  /// güvenli-transport live modda anlamlıdır; LOCAL PILOT cleartext'te pin uygulanmaz.)
  bool get hasTlsPins => tlsSpkiPins.trim().isNotEmpty;

  /// LOCAL PILOT: cleartext (http/ws) kabul; aksi halde yalnız güvenli (https/wss) live olur.
  TransportMode get mode {
    if (isLocalPilot) return TransportMode.live;
    return isConfigured && isSecureTransport ? TransportMode.live : TransportMode.demo;
  }

  /// Loglar/handoff için host'u maskeler (tam URL sızdırmaz).
  String get maskedApiHost => _maskHost(apiBaseUrl);
  String get maskedGatewayHost => _maskHost(gatewayWsUrl);

  static String _maskHost(String url) {
    if (url.isEmpty) return '(unset)';
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? '';
    if (host.isEmpty) return '(invalid)';
    if (host.length <= 4) return '***';
    return '${host.substring(0, 2)}***${host.substring(host.length - 2)}';
  }
}
