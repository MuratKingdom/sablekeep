import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/config/app_config.dart';
import 'package:tokengate_mobile/core/session/app_session_factory.dart';

void main() {
  group('AppConfig', () {
    test('boş yapılandırma → demo mod', () {
      const c = AppConfig(apiBaseUrl: '', gatewayWsUrl: '');
      expect(c.isConfigured, isFalse);
      expect(c.mode, TransportMode.demo);
    });

    test('https + wss → live mod', () {
      const c = AppConfig(
        apiBaseUrl: 'https://api.example',
        gatewayWsUrl: 'wss://gw.example/ws',
      );
      expect(c.isConfigured, isTrue);
      expect(c.isSecureTransport, isTrue);
      expect(c.mode, TransportMode.live);
    });

    test('cleartext (http/ws) reddedilir → demo mod', () {
      const c = AppConfig(
        apiBaseUrl: 'http://api.example',
        gatewayWsUrl: 'ws://gw.example/ws',
      );
      expect(c.isConfigured, isTrue);
      expect(c.isSecureTransport, isFalse);
      expect(c.mode, TransportMode.demo); // güvensiz taşıma canlıya geçmez
    });

    test('LOCAL PILOT: cleartext + bayrak → live + isLocalPilot (yalnız debug)', () {
      const c = AppConfig(
        apiBaseUrl: 'http://127.0.0.1:3000',
        gatewayWsUrl: 'ws://127.0.0.1:3001/ws',
        localPilot: true,
      );
      // flutter test JIT'te kDebugMode=true → LOCAL PILOT etkin.
      expect(c.isLocalPilot, isTrue);
      expect(c.mode, TransportMode.live); // cleartext'e LOCAL PILOT ile izin
    });

    test('LOCAL PILOT bayrağı ama endpoint yok → demo (pilot devreye girmez)', () {
      const c = AppConfig(apiBaseUrl: '', gatewayWsUrl: '', localPilot: true);
      expect(c.isLocalPilot, isFalse);
      expect(c.mode, TransportMode.demo);
    });

    test('bayrak KAPALI + cleartext → hâlâ demo (güvensiz taşıma live olmaz)', () {
      const c = AppConfig(
        apiBaseUrl: 'http://127.0.0.1:3000',
        gatewayWsUrl: 'ws://127.0.0.1:3001/ws',
      );
      expect(c.isLocalPilot, isFalse);
      expect(c.mode, TransportMode.demo);
    });

    test('https+wss live ama LOCAL PILOT değil', () {
      const c = AppConfig(
        apiBaseUrl: 'https://api.example',
        gatewayWsUrl: 'wss://gw.example/ws',
      );
      expect(c.mode, TransportMode.live);
      expect(c.isLocalPilot, isFalse);
    });

    test('maskeli host tam URL sızdırmaz', () {
      const c = AppConfig(
        apiBaseUrl: 'https://secret-internal-host.example',
        gatewayWsUrl: 'wss://gw.example/ws',
      );
      expect(c.maskedApiHost.contains('secret-internal-host'), isFalse);
      expect(c.maskedApiHost, contains('***'));
      expect(const AppConfig(apiBaseUrl: '', gatewayWsUrl: '').maskedApiHost, '(unset)');
    });
  });

  group('AppSessionFactory', () {
    test('demo modda MockTokenGateApi seçilir', () {
      const factory = AppSessionFactory(AppConfig(apiBaseUrl: '', gatewayWsUrl: ''));
      expect(factory.isLive, isFalse);
      expect(factory.buildApi(), isA<MockTokenGateApi>());
    });

    test('live modda HttpTokenGateApi seçilir', () {
      const factory = AppSessionFactory(AppConfig(
        apiBaseUrl: 'https://api.example',
        gatewayWsUrl: 'wss://gw.example/ws',
      ));
      expect(factory.isLive, isTrue);
      expect(factory.buildApi(), isA<HttpTokenGateApi>());
      expect(factory.socketConnector(), isNotNull); // gerçek bağlantı kurmadan factory döner
    });

    test('demo modda WS connector istenirse hata (gerçek WS yok)', () {
      const factory = AppSessionFactory(AppConfig(apiBaseUrl: '', gatewayWsUrl: ''));
      expect(factory.socketConnector, throwsStateError);
    });
  });

  group('TLS SPKI pinning (SEC-GAP #3)', () {
    test('pin verilmemişse pinning kapalı', () {
      const c = AppConfig(
        apiBaseUrl: 'https://api.example',
        gatewayWsUrl: 'wss://gw.example/ws',
      );
      expect(c.hasTlsPins, isFalse);
    });

    test('pin verilmiş + https/wss → pinli live transport kurulur', () {
      const c = AppConfig(
        apiBaseUrl: 'https://api.example',
        gatewayWsUrl: 'wss://gw.example/ws',
        tlsSpkiPins: 'cGluQQ==,cGluQg==',
      );
      expect(c.hasTlsPins, isTrue);
      const factory = AppSessionFactory(c);
      expect(factory.buildApi(), isA<HttpTokenGateApi>()); // pinli yol hatasız kurulur
      expect(factory.socketConnector(), isNotNull);
    });

    test('LOCAL PILOT cleartext\'te pin yok sayılır (TLS yok — uygulanamaz)', () {
      const c = AppConfig(
        apiBaseUrl: 'http://127.0.0.1:3000',
        gatewayWsUrl: 'ws://127.0.0.1:3001/ws',
        localPilot: true,
        tlsSpkiPins: 'cGluQQ==',
      );
      expect(c.mode, TransportMode.live);
      // isSecureTransport=false → factory pinli client kurmaz (ArgumentError fırlamaz).
      const factory = AppSessionFactory(c);
      expect(factory.buildApi(), isA<HttpTokenGateApi>());
    });
  });
}
