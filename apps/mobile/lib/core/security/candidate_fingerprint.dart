import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

/// Lobideki adayın açık anahtarından kısa, okunabilir bir parmak izi türetir.
///
/// NEDEN: Owner adayı onaylamadan önce kimliğini AYRI BİR KANALDAN (telefon, yüz yüze)
/// doğrulayabilmeli. Davet token'ı sızmış olabilir; parmak izi karşılaştırması bunu yakalar.
///
/// DÜRÜSTLÜK: Bu bir KİMLİK KANITI DEĞİLDİR — yalnız karşılaştırma aracıdır. Kısaltılmıştır
/// (64 bit), yani çarpışmaya karşı tam güvence vermez; oturum içi güvenlik numarasının
/// (safety number) yerini TUTMAZ, onay anındaki tek ipucudur.
///
/// Custom crypto YOK: SHA-256 vetted `cryptography` paketinden gelir.
String candidateFingerprint(String publicKey) {
  final bytes = _decode(publicKey);
  final digest = const DartSha256().hashSync(bytes);
  final hex = digest.bytes
      .take(8)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join()
      .toUpperCase();
  // 16 hex → 4'lü 4 grup: "A1B2 C3D4 E5F6 7890"
  return [
    for (var i = 0; i < 16; i += 4) hex.substring(i, i + 4),
  ].join(' ');
}

/// Anahtar base64 gelir. Bozuk/base64-olmayan girdide UI patlamamalı → utf8'e düşülür
/// (deterministik kalır; yalnız gösterim amaçlı).
Uint8List _decode(String publicKey) {
  try {
    return base64Decode(publicKey);
  } on FormatException {
    return Uint8List.fromList(utf8.encode(publicKey));
  }
}
