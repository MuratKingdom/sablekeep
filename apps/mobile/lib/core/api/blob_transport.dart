import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../safe_log.dart';

/// Şifreli medya blob taşıma soyutlaması (presigned PUT/GET).
/// Blob OPAKTIR (nonce‖ct‖mac) — içerik/anahtar bu katmanda YOKTUR ve loglanmaz.
abstract class BlobTransport {
  /// Şifreli blob'u upload URL'ine PUT eder. Başarısızlık → [BlobTransportError].
  Future<void> putBytes(String url, Uint8List bytes, {String contentType});

  /// Şifreli blob'u indirir. Başarısızlık → [BlobTransportError].
  Future<Uint8List> getBytes(String url);
}

class BlobTransportError implements Exception {
  final String code; // içeriksiz (status'tan eşlenmiş)
  BlobTransportError(this.code);
  @override
  String toString() => 'BlobTransportError($code)';
}

/// Gerçek HTTP blob taşıyıcı (`package:http`). URL query'sinde kısa ömürlü grant
/// bulunabilir → URL ASLA loglanmaz; yalnız içeriksiz durum.
class HttpBlobTransport implements BlobTransport {
  final http.Client _client;
  final Duration timeout;
  HttpBlobTransport({http.Client? client, this.timeout = const Duration(seconds: 30)})
      : _client = client ?? http.Client();

  @override
  Future<void> putBytes(String url, Uint8List bytes,
      {String contentType = 'application/octet-stream'}) async {
    final r = await _client
        .put(Uri.parse(url), headers: {'content-type': contentType}, body: bytes)
        .timeout(timeout);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      SafeLog.event('media_put_failed', {'status': r.statusCode});
      throw BlobTransportError('upload_failed');
    }
    SafeLog.event('media_put_ok', {'bytes': bytes.length});
  }

  @override
  Future<Uint8List> getBytes(String url) async {
    final r = await _client.get(Uri.parse(url)).timeout(timeout);
    if (r.statusCode < 200 || r.statusCode >= 300) {
      SafeLog.event('media_get_failed', {'status': r.statusCode});
      throw BlobTransportError('download_failed');
    }
    SafeLog.event('media_get_ok', {'bytes': r.bodyBytes.length});
    return r.bodyBytes;
  }
}

/// Test/demo için in-memory blob deposu. `mock://put/<id>` → `mock://get/<id>`.
class FakeBlobTransport implements BlobTransport {
  final Map<String, Uint8List> store = {};

  String _key(String url) {
    // put/get URL çiftini aynı anahtara indirger (mock:// veya http fark etmez).
    return url
        .replaceFirst('mock://put/', '')
        .replaceFirst('mock://get/', '')
        .split('?')
        .first;
  }

  @override
  Future<void> putBytes(String url, Uint8List bytes,
      {String contentType = 'application/octet-stream'}) async {
    store[_key(url)] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List> getBytes(String url) async {
    final b = store[_key(url)];
    if (b == null) throw BlobTransportError('download_failed');
    return b;
  }
}
