import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// CLIENT-SIDE view-once medya şifreleme + **zorunlu EXIF/metadata strip** (H10).
/// TS `packages/client-crypto/src/{media,exif}.ts` ile birebir profil.
///
/// MUTLAK KURAL (fail-closed): EXIF/GPS/metadata TEMİZLENMEDEN medya ŞİFRELENMEZ/UPLOAD EDİLMEZ.
/// Desteklenmeyen medya tipi → `MediaError` (çağıran bilinçli karar vermeli; sessiz geçiş YOK).
///
/// Medya, oturum anahtarından AYRI rastgele bir "media key" ile XChaCha20-Poly1305 (AEAD)
/// şifrelenir. Media key peer'a E2EE MESSAGE ENVELOPE içinde gider — server media key'i
/// PLAINTEXT görmez. blob = nonce(24) ‖ ct(‖mac). Server yalnız opak blob'u depolar.

const int _mediaKeyLen = 32; // XChaCha20-Poly1305 key
final _mediaAead = Xchacha20.poly1305Aead();

class MediaError implements Exception {
  final String message;
  MediaError(this.message);
  @override
  String toString() => 'MediaError: $message';
}

// ── JPEG: SOI korunur; APPn (0xFFE0–0xFFEF, EXIF=APP1) ve COM (0xFFFE) segmentleri ATILIR.
Uint8List _stripJpeg(Uint8List buf) {
  if (buf.length < 2 || buf[0] != 0xff || buf[1] != 0xd8) {
    throw MediaError('not a JPEG');
  }
  final out = <int>[0xff, 0xd8];
  var i = 2;
  while (i < buf.length) {
    if (buf[i] != 0xff) {
      for (; i < buf.length; i++) {
        out.add(buf[i]); // beklenmeyen → kalanı kopyala
      }
      break;
    }
    final marker = buf[i + 1];
    if (marker == 0xda) {
      for (; i < buf.length; i++) {
        out.add(buf[i]); // SOS → sıkıştırılmış veri, kalanı kopyala
      }
      break;
    }
    if (marker >= 0xd0 && marker <= 0xd9) {
      out.addAll([0xff, marker]); // uzunluksuz standalone marker
      i += 2;
      continue;
    }
    final len = (buf[i + 2] << 8) | buf[i + 3]; // uzunluk 2 byte'ı dahil
    final stripped = (marker >= 0xe0 && marker <= 0xef) || marker == 0xfe; // APPn veya COM
    if (!stripped) {
      for (var k = i; k < i + 2 + len; k++) {
        out.add(buf[k]);
      }
    }
    i += 2 + len;
  }
  return Uint8List.fromList(out);
}

const List<int> _pngSig = [137, 80, 78, 71, 13, 10, 26, 10];
const Set<String> _pngStrip = {'tEXt', 'iTXt', 'zTXt', 'eXIf', 'tIME'};

// ── PNG: metaveri chunk'ları (tEXt/iTXt/zTXt/eXIf/tIME) ATILIR; kritik chunk'lar korunur.
Uint8List _stripPng(Uint8List buf) {
  for (var k = 0; k < 8; k++) {
    if (k >= buf.length || buf[k] != _pngSig[k]) throw MediaError('not a PNG');
  }
  final out = <int>[..._pngSig];
  var i = 8;
  while (i + 8 <= buf.length) {
    final len =
        ((buf[i] << 24) | (buf[i + 1] << 16) | (buf[i + 2] << 8) | buf[i + 3]) & 0xffffffff;
    final type = String.fromCharCodes([buf[i + 4], buf[i + 5], buf[i + 6], buf[i + 7]]);
    final total = 12 + len; // length(4)+type(4)+data+crc(4)
    if (!_pngStrip.contains(type)) {
      for (var k = i; k < i + total && k < buf.length; k++) {
        out.add(buf[k]);
      }
    }
    i += total;
    if (type == 'IEND') break;
  }
  return Uint8List.fromList(out);
}

/// Medya baytlarından tanımlayıcı metaveriyi (EXIF/GPS/seri no/timestamp) TEMİZLER.
///  - image/jpeg → APPn/COM (EXIF dahil) atılır.
///  - image/png  → metaveri chunk'ları atılır.
///  - diğer → desteklenmiyor; çağıran ŞİFRELEMEDEN ÖNCE bilinçli karar vermeli (MediaError).
Uint8List stripExif(Uint8List buffer, String mimeType) {
  switch (mimeType) {
    case 'image/jpeg':
    case 'image/jpg':
      return _stripJpeg(buffer);
    case 'image/png':
      return _stripPng(buffer);
    default:
      throw MediaError('unsupported media type for exif strip: $mimeType');
  }
}

/// Tek medya için rastgele 256-bit AEAD anahtarı (base64). CLIENT'ta üretilir, peer'a E2EE gider.
Future<String> generateMediaKey() async {
  final sk = await _mediaAead.newSecretKey();
  final bytes = await sk.extractBytes();
  return base64.encode(bytes);
}

/// Şifreli medya sonucu: opak blob (server depolar) + media key (peer'a E2EE gider).
class SealedMedia {
  final Uint8List blob; // nonce ‖ ct(‖mac) — OPAK
  final String mediaKeyB64;
  const SealedMedia(this.blob, this.mediaKeyB64);
}

/// Medyayı şifreler. **ÖNCE EXIF/metadata strip edilir (zorunlu, fail-closed).**
/// `fixedNonce` yalnız deterministik test içindir; üretimde verilmez (CSPRNG).
Future<SealedMedia> sealMedia(
  Uint8List plainBytes,
  String mimeType, {
  String? mediaKeyB64,
  List<int>? ad,
  List<int>? fixedNonce,
}) async {
  // FAIL-CLOSED: metadata temizlenmeden şifreleme YOK (desteklenmeyen tip → MediaError).
  final clean = stripExif(plainBytes, mimeType);

  final key = mediaKeyB64 != null ? base64.decode(mediaKeyB64) : await _randomKey();
  if (key.length != _mediaKeyLen) throw MediaError('invalid media key length');

  final nonce = fixedNonce ?? _mediaAead.newNonce();
  final box = await _mediaAead.encrypt(
    clean,
    secretKey: SecretKey(key),
    nonce: nonce,
    aad: ad ?? const <int>[],
  );
  final blob = Uint8List.fromList([...nonce, ...box.cipherText, ...box.mac.bytes]);
  return SealedMedia(blob, base64.encode(key));
}

Future<List<int>> _randomKey() async {
  final sk = await _mediaAead.newSecretKey();
  return sk.extractBytes();
}

const int _nonceLen = 24; // XChaCha nonce
const int _macLen = 16; // Poly1305

/// Şifreli blob'u çözer (sealMedia'nın tersi). Yanlış anahtar / bozuk blob /
/// uyuşmayan `ad` → [MediaError] (fail-closed; kısmi çıktı YOK).
/// blob = nonce(24) ‖ ct ‖ mac(16) — TS `decryptMedia` ile birebir profil.
Future<Uint8List> unsealMedia(
  Uint8List blob,
  String mediaKeyB64, {
  List<int>? ad,
}) async {
  final key = base64.decode(mediaKeyB64);
  if (key.length != _mediaKeyLen) throw MediaError('invalid media key length');
  if (blob.length <= _nonceLen + _macLen) throw MediaError('blob too short');
  final nonce = blob.sublist(0, _nonceLen);
  final ct = blob.sublist(_nonceLen, blob.length - _macLen);
  final mac = Mac(blob.sublist(blob.length - _macLen));
  final box = SecretBox(ct, nonce: nonce, mac: mac);
  try {
    final clear = await _mediaAead.decrypt(
      box,
      secretKey: SecretKey(key),
      aad: ad ?? const <int>[],
    );
    return Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    throw MediaError('media decryption failed');
  }
}
