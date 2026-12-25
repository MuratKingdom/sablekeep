/// TLS SPKI (SubjectPublicKeyInfo) SHA-256 pinning — SEC-GAP #3 kapanışı (THREAT_MODEL T1/T5).
///
/// Android `network_security_config.xml` `dart:io` trafiğini KAPSAMAZ; pinning bu yüzden
/// Dart katmanında yapılır. Tasarım:
///  - `SecurityContext(withTrustedRoots: false)` → HİÇBİR sertifika OS güven zincirinden
///    geçemez → her TLS el sıkışması `badCertificateCallback`'e düşer → yaprak (leaf)
///    sertifikanın SPKI SHA-256'sı pin setiyle karşılaştırılır. Böylece cihaza yüklenmiş
///    sahte/kurumsal CA bile MITM YAPAMAZ (yalnız OS-geçersiz sertifika değil, TÜM
///    sertifikalar pin kontrolünden geçer — fail-closed).
///  - SPKI pin'i sertifika YENİLENMESİNE dayanıklıdır (anahtar aynı kaldıkça); anahtar
///    rotasyonu için pin seti birden çok pin alır (yedek pin operasyon pratiğidir).
///  - Pin seti derleme-zamanı `--dart-define=TG_TLS_SPKI_PINS=<b64>,<b64>` ile gelir
///    (CI/secret manager'dan) — kaynak ağacında HARDCODED PIN YOK.
///  - İÇERİKSİZ: sertifika/host/pin ASLA loglanmaz; kararlar sessizdir (yalnız kabul/red).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

/// DER sertifikasından SubjectPublicKeyInfo TLV'sini (header dahil) çıkarır.
///
/// X.509: Certificate ::= SEQUENCE { tbsCertificate SEQUENCE { [0] version OPTIONAL,
/// serialNumber, signature, issuer, validity, subject, subjectPublicKeyInfo, ... }, ... }.
/// Parse edilemeyen/bozuk DER → null (çağıran FAIL-CLOSED reddeder).
Uint8List? extractSpkiDer(Uint8List certDer) {
  try {
    final cert = _readTlv(certDer, 0);
    if (cert == null || cert.tag != 0x30) return null;
    // tbsCertificate = dış SEQUENCE'ın ilk elemanı.
    final tbs = _readTlv(certDer, cert.contentStart);
    if (tbs == null || tbs.tag != 0x30) return null;

    var offset = tbs.contentStart;
    final end = tbs.contentStart + tbs.contentLength;
    var fieldIndex = 0;
    var sawVersion = false;
    while (offset < end) {
      final tlv = _readTlv(certDer, offset);
      if (tlv == null) return null;
      if (fieldIndex == 0 && tlv.tag == 0xA0) {
        // [0] EXPLICIT version — opsiyonel; alan sayımına girmez.
        sawVersion = true;
      } else {
        // Alan sırası: serial(0), signature(1), issuer(2), validity(3), subject(4), SPKI(5).
        final logical = sawVersion ? fieldIndex - 1 : fieldIndex;
        if (logical == 5) {
          if (tlv.tag != 0x30) return null; // SPKI SEQUENCE olmalı
          return Uint8List.sublistView(certDer, offset, tlv.contentStart + tlv.contentLength);
        }
      }
      fieldIndex++;
      offset = tlv.contentStart + tlv.contentLength;
    }
    return null;
  } on RangeError {
    return null;
  }
}

class _Tlv {
  final int tag;
  final int contentStart;
  final int contentLength;
  const _Tlv(this.tag, this.contentStart, this.contentLength);
}

/// Tek bir DER TLV başlığını okur. Bozuk/indefinite length → null (DER'de yasak).
_Tlv? _readTlv(Uint8List bytes, int offset) {
  if (offset + 2 > bytes.length) return null;
  final tag = bytes[offset];
  var cursor = offset + 1;
  var first = bytes[cursor];
  cursor++;
  int length;
  if (first < 0x80) {
    length = first;
  } else if (first == 0x80) {
    return null; // indefinite length — DER'de geçersiz
  } else {
    final numBytes = first & 0x7f;
    if (numBytes > 4 || cursor + numBytes > bytes.length) return null;
    length = 0;
    for (var i = 0; i < numBytes; i++) {
      length = (length << 8) | bytes[cursor + i];
    }
    cursor += numBytes;
  }
  if (cursor + length > bytes.length) return null;
  return _Tlv(tag, cursor, length);
}

/// DER sertifikasının SPKI SHA-256 pin'ini (base64) hesaplar. Bozuk DER → null.
String? spkiSha256Base64(Uint8List certDer) {
  final spki = extractSpkiDer(certDer);
  if (spki == null) return null;
  final digest = const DartSha256().hashSync(spki);
  return base64Encode(digest.bytes);
}

/// İmmutable SPKI pin seti. Boş set = pinning YOK (çağıran pinned client kurmaz).
class SpkiPinSet {
  final Set<String> pins;
  const SpkiPinSet(this.pins);

  /// `--dart-define` biçimi: virgülle ayrılmış base64 pin'ler. Boş girdiler ayıklanır.
  factory SpkiPinSet.parse(String raw) =>
      SpkiPinSet(raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet());

  bool get isEmpty => pins.isEmpty;
  bool get isNotEmpty => pins.isNotEmpty;

  /// FAIL-CLOSED: DER parse edilemezse veya pin eşleşmezse RED.
  bool checkDer(Uint8List certDer) {
    if (pins.isEmpty) return false; // pin yoksa bu yol hiç kurulmamalıydı — reddet
    final pin = spkiSha256Base64(certDer);
    return pin != null && pins.contains(pin);
  }
}

/// SPKI-pinli `HttpClient` kurar (REST + WS aynı client tipini kullanır).
///
/// `withTrustedRoots: false` → OS kök deposu DEVRE DIŞI → her sertifika
/// `badCertificateCallback`'e düşer → yalnız pin eşleşen yaprak kabul edilir.
/// Callback içindeki her hata FAIL-CLOSED reddir.
HttpClient buildPinnedHttpClient(SpkiPinSet pins) {
  if (pins.isEmpty) {
    throw ArgumentError('SpkiPinSet boş — pinned client pin seti olmadan kurulamaz');
  }
  final client = HttpClient(context: SecurityContext(withTrustedRoots: false));
  client.badCertificateCallback = (X509Certificate cert, String host, int port) {
    try {
      return pins.checkDer(cert.der);
    } catch (_) {
      return false; // fail-closed
    }
  };
  return client;
}
