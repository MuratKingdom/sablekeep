import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

// STATİK GUARD: lib/ kaynağında plaintext/secret LOGLAMA yok.
// Bir log/print çağrısı; privateKey/sharedSecret/mediaKey/jwt/tokenPlain/plaintext/ciphertext gibi
// hassas tanımlayıcılar İÇERMEMELİ. (Tek izinli logger: SafeLog → debugPrint, içeriksiz.)
void main() {
  test('lib/ içinde hassas materyal loglanmıyor', () {
    final forbidden = [
      'privatekey',
      'sharedsecret',
      'sharedkey',
      'sessionkey',
      'secretkey',
      'mediakey',
      'tokenplain',
      'plaintext',
      'ciphertext',
      'jwt',
      'blob',
    ];
    // debugPrint/print + tek izinli logger SafeLog.event taranır.
    final logCallPattern = RegExp(r'(debugPrint|print|SafeLog\.event)\s*\(');
    final hits = <String>[];

    final dir = Directory('lib');
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (!logCallPattern.hasMatch(line)) continue;
        final lower = line.toLowerCase();
        for (final f in forbidden) {
          if (lower.contains(f)) hits.add('${entity.path}:${i + 1}: $f');
        }
      }
    }
    expect(hits, isEmpty, reason: 'Hassas materyal log çağrısında bulundu:\n${hits.join('\n')}');
  });
}
