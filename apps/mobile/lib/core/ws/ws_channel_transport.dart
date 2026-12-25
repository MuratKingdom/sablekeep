import 'dart:async';
import 'dart:io' show HttpClient;
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../security/spki_pin.dart';
import 'real_token_gate_socket.dart';

/// 2.4 — istemci WS ping aralığı. Sunucu (GATEWAY_PING_INTERVAL_MS) 15 sn'de bir ping
/// atar; istemci 20 sn'de bir. Pong gelmezse dart:io soketi kapatır.
const Duration wsPingInterval = Duration(seconds: 20);

/// WebSocket kanalını açan fonksiyon (üretimde IOWebSocketChannel.connect).
typedef WsChannelConnector = WebSocketChannel Function(Uri url,
    {HttpClient? customClient, Duration? pingInterval});

/// Gerçek WS transport — `web_socket_channel`. `RealTokenGateSocket`'in `WsTransport` bağımlılığını karşılar.
///
/// GÜVENLİK / Zero-Trace:
///  - Yalnız ham metin frame taşır; içerik (ct/jwt) burada loglanmaz.
///  - Offline queue YOK: bağlantı kapandıysa `send` sessizce düşer (persist edilmez).
///  - Reconnect üst katmanda YENİ transport+socket ile yapılır; bu sınıf buffer tutmaz.
class WsChannelTransport implements WsTransport {
  final WebSocketChannel _channel;
  final _frames = StreamController<String>.broadcast();
  late final StreamSubscription _sub;
  bool _closed = false;

  WsChannelTransport(this._channel) {
    _sub = _channel.stream.listen(
      (data) {
        if (_closed) return;
        // Sunucu text frame yollar; binary gelirse string'e çevir.
        _frames.add(data is String ? data : data.toString());
      },
      onError: (_) => _markClosed(),
      onDone: _markClosed,
      cancelOnError: false,
    );
  }

  /// Üretim: `ws(s)://host/path` adresine bağlanır.
  ///
  /// [pins] verilirse (SEC-GAP #3) WSS el sıkışması SPKI-pinli `HttpClient` üzerinden
  /// kurulur — network_security_config `dart:io` WS trafiğini kapsamadığından pinning
  /// burada, Dart katmanında zorlanır (fail-closed; pin seti `TG_TLS_SPKI_PINS`'ten).
  ///
  /// 2.4 — HEARTBEAT (protokol düzeyi): her iki yolda da [wsPingInterval] ile WS ping
  /// gönderilir. dart:io WebSocket, ping'e süre içinde pong gelmezse soketi KENDİSİ kapatır
  /// → `onDone` → üst katmanın yeniden bağlanma merdiveni çalışır. (Sunucu da 15 sn'de bir
  /// ping atar; bu, istemci yönündeki yarı-açık bağlantıyı yakalar.) Uygulama düzeyindeki
  /// ikinci savunma SessionController'daki `ping`/`pong` bekçisidir.
  /// [connector] yalnız test içindir (gerçek soket açmadan seçenekleri doğrulamak).
  factory WsChannelTransport.connect(
    Uri url, {
    SpkiPinSet? pins,
    Duration pingInterval = wsPingInterval,
    WsChannelConnector connector = _ioConnect,
  }) {
    final client = (pins != null && pins.isNotEmpty) ? buildPinnedHttpClient(pins) : null;
    return WsChannelTransport(
      connector(url, customClient: client, pingInterval: pingInterval),
    );
  }

  static WebSocketChannel _ioConnect(Uri url,
          {HttpClient? customClient, Duration? pingInterval}) =>
      IOWebSocketChannel.connect(url, customClient: customClient, pingInterval: pingInterval);

  void _markClosed() {
    if (_closed) return;
    _closed = true;
    if (!_frames.isClosed) _frames.close();
  }

  @override
  Stream<String> get incoming => _frames.stream;

  @override
  void send(String frame) {
    if (_closed) return; // Zero-Trace: kapalı bağlantıda mesaj kuyruğa ALINMAZ, düşer.
    _channel.sink.add(frame);
  }

  @override
  Future<void> close() async {
    _markClosed();
    await _sub.cancel();
    await _channel.sink.close();
  }
}
