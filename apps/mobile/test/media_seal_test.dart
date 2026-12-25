import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/media_seal.dart';

// ─────────────────────────────────────────────────────────────────────────────
// H10 — Dart medya hattında EXIF/GPS metadata strip ZORUNLU (fail-closed).
// GPS/EXIF taşıyan görsel ŞİFRELENMEDEN ÖNCE temizlenir; desteklenmeyen tip reddedilir.
// ─────────────────────────────────────────────────────────────────────────────

bool _contains(List<int> haystack, List<int> needle) {
  if (needle.isEmpty || haystack.length < needle.length) return false;
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    var match = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}

/// APP1 (EXIF) + GPS marker taşıyan minimal ama geçerli-yapılı JPEG.
Uint8List _jpegWithExifGps() {
  final exifPayload = <int>[...utf8.encode('Exif'), 0, 0, ...utf8.encode('GPSLatitudeSECRET')];
  final app1Len = exifPayload.length + 2; // uzunluk kendi 2 byte'ını dahil eder
  return Uint8List.fromList([
    0xff, 0xd8, // SOI
    0xff, 0xe1, (app1Len >> 8) & 0xff, app1Len & 0xff, ...exifPayload, // APP1 EXIF
    0xff, 0xda, 0x00, 0x02, // SOS (length=2, header param yok)
    0x11, 0x22, 0x33, // entropy-coded scan verisi
    0xff, 0xd9, // EOI
  ]);
}

List<int> _pngChunk(String type, List<int> data) {
  final len = data.length;
  return [
    (len >> 24) & 0xff, (len >> 16) & 0xff, (len >> 8) & 0xff, len & 0xff,
    ...utf8.encode(type),
    ...data,
    0, 0, 0, 0, // crc (strip mantığı crc doğrulamaz)
  ];
}

Uint8List _pngWithTextGps() {
  return Uint8List.fromList([
    137, 80, 78, 71, 13, 10, 26, 10, // PNG imzası
    ..._pngChunk('IHDR', List<int>.filled(13, 0)),
    ..._pngChunk('tEXt', utf8.encode('CommentGPSLatitudeSECRET')),
    ..._pngChunk('IEND', const []),
  ]);
}

void main() {
  final gpsNeedle = utf8.encode('GPSLatitudeSECRET');
  final exifNeedle = utf8.encode('Exif');

  group('stripExif', () {
    test('JPEG: APP1/EXIF + GPS marker ATILIR; scan verisi korunur', () {
      final jpeg = _jpegWithExifGps();
      expect(_contains(jpeg, gpsNeedle), isTrue, reason: 'kaynak GPS taşımalı');

      final stripped = stripExif(jpeg, 'image/jpeg');
      expect(_contains(stripped, gpsNeedle), isFalse, reason: 'GPS silinmeli');
      expect(_contains(stripped, exifNeedle), isFalse, reason: 'EXIF marker silinmeli');
      // SOI + scan verisi korunur.
      expect(stripped.sublist(0, 2), [0xff, 0xd8]);
      expect(_contains(stripped, [0x11, 0x22, 0x33]), isTrue);
    });

    test('PNG: tEXt metadata chunk (GPS) ATILIR; kritik chunk korunur', () {
      final png = _pngWithTextGps();
      expect(_contains(png, gpsNeedle), isTrue);

      final stripped = stripExif(png, 'image/png');
      expect(_contains(stripped, gpsNeedle), isFalse);
      expect(_contains(stripped, utf8.encode('IHDR')), isTrue); // kritik chunk korunur
    });

    test('desteklenmeyen tip → MediaError (fail-closed, sessiz geçiş YOK)', () {
      expect(() => stripExif(Uint8List.fromList([1, 2, 3]), 'application/pdf'),
          throwsA(isA<MediaError>()));
    });
  });

  group('sealMedia', () {
    test('şifreleme ÖNCESİ strip zorunlu → şifreli blob GPS/EXIF marker taşımaz', () async {
      final jpeg = _jpegWithExifGps();
      final sealed = await sealMedia(jpeg, 'image/jpeg');

      // Opak blob ct'dir; strip edilmiş plaintext'in GPS/EXIF marker'ı hiçbir biçimde görünmez.
      expect(_contains(sealed.blob, gpsNeedle), isFalse);
      expect(_contains(sealed.blob, exifNeedle), isFalse);
      // media key 32-byte (256-bit) base64.
      expect(base64.decode(sealed.mediaKeyB64).length, 32);
      expect(sealed.blob.length, greaterThan(24)); // nonce(24) + ct
    });

    test('desteklenmeyen tip → şifrelemeden ÖNCE MediaError (fail-closed)', () async {
      expect(
        () => sealMedia(Uint8List.fromList([1, 2, 3, 4]), 'video/mp4'),
        throwsA(isA<MediaError>()),
      );
    });
  });
}
