import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../safe_log.dart';
import '../security/spki_pin.dart';
import 'http_token_gate_api.dart';

/// Gerçek REST transport — `package:http`. `HttpTokenGateApi`'nin `RestTransport` bağımlılığını karşılar.
///
/// GÜVENLİK:
///  - İstek/yanıt gövdesi ASLA loglanmaz (TokenPlain/JWT/secret sızmaz).
///  - JWT yalnız çağıranın verdiği `Authorization` header'ında taşınır.
///  - Tüm istekler `application/json`; yanıt JSON değilse boş body ile statü döner.
///  - TLS cert pinning DART KATMANINDA (bkz. `HttpRestTransport.pinned`); Android
///    network_security_config `dart:io` trafiğini KAPSAMAZ.
class HttpRestTransport implements RestTransport {
  final String baseUrl; // örn. https://api.tokengate.example
  final http.Client _client;
  final Duration timeout;

  HttpRestTransport(this.baseUrl, {http.Client? client, this.timeout = const Duration(seconds: 15)})
      : _client = client ?? http.Client();

  /// TLS SPKI pinning (SEC-GAP #3 kapanışı). `dart:io` HttpClient
  /// network_security_config'i bypass ettiğinden pinning burada, `IOClient` ile kurulur.
  ///
  /// [pins] SPKI SHA-256 pin seti (base64; `TG_TLS_SPKI_PINS` dart-define'ından).
  /// `buildPinnedHttpClient` OS kök deposunu DEVRE DIŞI bırakır: her sertifika pin
  /// kontrolünden geçer — sahte/kurumsal CA MITM'i dahil FAIL-CLOSED reddedilir.
  factory HttpRestTransport.pinned(
    String baseUrl, {
    required SpkiPinSet pins,
    Duration timeout = const Duration(seconds: 15),
  }) {
    return HttpRestTransport(
      baseUrl,
      client: IOClient(buildPinnedHttpClient(pins)),
      timeout: timeout,
    );
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> _headers(Map<String, String> extra) => {
        'content-type': 'application/json',
        'accept': 'application/json',
        ...extra,
      };

  Map<String, dynamic> _decode(http.Response r) {
    if (r.body.isEmpty) return const {};
    try {
      final v = jsonDecode(r.body);
      return v is Map<String, dynamic> ? v : <String, dynamic>{'data': v};
    } on FormatException {
      return const {}; // JSON değilse içerik loglanmadan boş kabul edilir
    }
  }

  @override
  Future<RestResponse> post(
    String path, {
    Map<String, String> headers = const {},
    Map<String, dynamic> body = const {},
  }) async {
    final r = await _guard(() => _client
        .post(_uri(path), headers: _headers(headers), body: jsonEncode(body))
        .timeout(timeout));
    return RestResponse(r.statusCode, _decode(r));
  }

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async {
    final r = await _guard(
        () => _client.get(_uri(path), headers: _headers(headers)).timeout(timeout));
    return RestResponse(r.statusCode, _decode(r));
  }

  /// Ağ katmanı hatalarını İÇERİKSİZ [ApiException]'a çevirir (statusCode 0).
  ///
  /// Çevrimdışı (SocketException), DNS, TLS el sıkışması/pin reddi (TlsException),
  /// istemci kopması (ClientException) → `network`; zaman aşımı → `timeout`.
  /// Böylece çağıranlar TEK bir hata tipini ele alır; ham istisna (mesajında host/
  /// adres taşıyabilir) UI'ya ya da loga sızmaz. Yalnız hata TÜRÜ loglanır.
  Future<http.Response> _guard(Future<http.Response> Function() send) async {
    try {
      return await send();
    } on TimeoutException {
      SafeLog.event('api_network_error', const {'kind': 'timeout'});
      throw ApiException(0, 'timeout');
    } on SocketException {
      SafeLog.event('api_network_error', const {'kind': 'socket'});
      throw ApiException(0, 'network');
    } on TlsException {
      SafeLog.event('api_network_error', const {'kind': 'tls'});
      throw ApiException(0, 'network');
    } on HttpException {
      SafeLog.event('api_network_error', const {'kind': 'http'});
      throw ApiException(0, 'network');
    } on http.ClientException {
      SafeLog.event('api_network_error', const {'kind': 'client'});
      throw ApiException(0, 'network');
    }
  }

  void dispose() => _client.close();
}
