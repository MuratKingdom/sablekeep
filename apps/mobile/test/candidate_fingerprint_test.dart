import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/security/candidate_fingerprint.dart';

// Owner, lobideki adayı onaylamadan ÖNCE kimliğini ayrı bir kanaldan (telefon, yüz yüze)
// doğrulayabilsin diye adayın açık anahtarından kısa, okunabilir bir parmak izi türetilir.
//
// DÜRÜSTLÜK: Bu parmak izi bir KİMLİK KANITI DEĞİLDİR — yalnız karşılaştırma aracıdır.
// Owner iki tarafta aynı değeri görmüyorsa onaylamamalıdır.

void main() {
  group('candidateFingerprint', () {
    test('aynı anahtar için daima aynı değeri üretir', () {
      const pk = '7KpqmasMuhdhZH/dYK6sFv422MHFMq80OvKlz+kDVS4=';

      expect(candidateFingerprint(pk), candidateFingerprint(pk));
    });

    test('farklı anahtarlar farklı parmak izi verir', () {
      const a = '7KpqmasMuhdhZH/dYK6sFv422MHFMq80OvKlz+kDVS4=';
      const b = 'ZZZZmasMuhdhZH/dYK6sFv422MHFMq80OvKlz+kDVS4=';

      expect(candidateFingerprint(a), isNot(candidateFingerprint(b)));
    });

    test('okunabilir biçim: 4 grup × 4 karakter, boşlukla ayrılmış', () {
      final fp = candidateFingerprint('7KpqmasMuhdhZH/dYK6sFv422MHFMq80OvKlz+kDVS4=');

      final groups = fp.split(' ');
      expect(groups.length, 4);
      for (final g in groups) {
        expect(g.length, 4);
        expect(RegExp(r'^[0-9A-F]{4}$').hasMatch(g), isTrue, reason: 'grup: $g');
      }
    });

    test('base64 olmayan/bozuk girdide ÇÖKMEZ, yine deterministik değer üretir', () {
      // Fail-closed değil ama fail-safe: UI parmak izi gösteremeyip patlamamalı.
      expect(() => candidateFingerprint('bu-base64-degil!!'), returnsNormally);
      expect(candidateFingerprint('bu-base64-degil!!'),
          candidateFingerprint('bu-base64-degil!!'));
    });

    test('boş anahtar için de çökmez', () {
      expect(() => candidateFingerprint(''), returnsNormally);
    });
  });
}
