import '../api/http_rest_transport.dart';
import '../api/http_token_gate_api.dart';
import '../api/token_gate_api.dart';
import '../config/app_config.dart';
import '../safe_log.dart';
import '../security/spki_pin.dart';
import '../ws/real_token_gate_socket.dart';
import '../ws/ws_channel_transport.dart';

/// Yapılandırmadan (AppConfig) transport seçen kompozisyon kökü.
///
///  - `TransportMode.live`  → HttpTokenGateApi(HttpRestTransport) + WsChannelTransport (gerçek ağ).
///  - `TransportMode.demo`  → MockTokenGateApi + in-memory gateway (ağ YOK, pilot olmadan gezilebilir).
///
/// Demo modda gerçek backend'e HİÇBİR istek gitmez; UI akışı offline gezilir.
class AppSessionFactory {
  final AppConfig config;
  const AppSessionFactory(this.config);

  bool get isLive => config.mode == TransportMode.live;

  /// SEC-GAP #3 — pin verilmiş ve transport güvenliyse (https/wss) SPKI pinning etkin.
  /// LOCAL PILOT cleartext'te TLS yok → pin uygulanamaz (zaten yalnız debug'da mümkün).
  bool get _usePinning => config.hasTlsPins && config.isSecureTransport;

  SpkiPinSet get _pins => SpkiPinSet.parse(config.tlsSpkiPins);

  /// REST API — live'da gerçek http, demo'da mock.
  TokenGateApi buildApi() {
    if (isLive) {
      SafeLog.event('transport_mode', {
        'mode': 'live',
        'apiHost': config.maskedApiHost,
        'tlsPinning': _usePinning ? 'on' : 'off',
      });
      final transport = _usePinning
          ? HttpRestTransport.pinned(config.apiBaseUrl, pins: _pins)
          : HttpRestTransport(config.apiBaseUrl);
      return HttpTokenGateApi(transport);
    }
    SafeLog.event('transport_mode', {'mode': 'demo'});
    return MockTokenGateApi();
  }

  /// 2.8 — içeriksiz hata sayacının REST taşıması (aynı base URL + aynı TLS pinning).
  /// Demo modda null: hiçbir yere gönderilmez.
  RestTransport? buildDiagnosticsTransport() {
    if (!isLive) return null;
    return _usePinning
        ? HttpRestTransport.pinned(config.apiBaseUrl, pins: _pins)
        : HttpRestTransport(config.apiBaseUrl);
  }

  /// Bir üye için Gateway WS soketi üretir (auth ÇAĞIRAN tarafından yapılır).
  /// Yalnız live modda gerçek WSS bağlantısı kurulur.
  RealTokenGateSocket Function() socketConnector() {
    if (!isLive) {
      throw StateError('demo modda gerçek WS yok; UI mock akışı kullanır');
    }
    final uri = Uri.parse(config.gatewayWsUrl);
    final pins = _usePinning ? _pins : null;
    return () => RealTokenGateSocket(WsChannelTransport.connect(uri, pins: pins));
  }
}
