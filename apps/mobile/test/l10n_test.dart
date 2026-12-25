import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// G1 — çoklu dil korumaları. ARB dosyaları tek kaynak; bu testler iki dilin birbirinden
// kopmasını ve mağaza politikasına/ürün dürüstlük çizgisine aykırı vaatleri yakalar.

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, dynamic>;

Iterable<MapEntry<String, String>> _messages(Map<String, dynamic> arb) => arb.entries
    .where((e) => !e.key.startsWith('@'))
    .map((e) => MapEntry(e.key, e.value as String));

// Dart'ın toLowerCase'i 'İ'yi 'i̇' (i + birleşik nokta) yapar → 'iz bırakmaz' eşleşmesi kaçar.
String _lowerTr(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

Set<String> _placeholders(String s) =>
    RegExp(r'\{(\w+)').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  final en = _arb('en');
  final tr = _arb('tr');

  test('EN ve TR aynı anahtar kümesine sahip', () {
    final enKeys = _messages(en).map((e) => e.key).toSet();
    final trKeys = _messages(tr).map((e) => e.key).toSet();
    expect(trKeys.difference(enKeys), isEmpty, reason: 'TR\'de olup EN\'de olmayan anahtar');
    expect(enKeys.difference(trKeys), isEmpty, reason: 'EN\'de olup TR\'de olmayan anahtar');
  });

  test('boş çeviri yok ve yer tutucular iki dilde aynı', () {
    final trMap = Map.fromEntries(_messages(tr));
    for (final e in _messages(en)) {
      expect(e.value.trim(), isNotEmpty, reason: 'EN boş: ${e.key}');
      expect(trMap[e.key]!.trim(), isNotEmpty, reason: 'TR boş: ${e.key}');
      expect(_placeholders(trMap[e.key]!), _placeholders(e.value),
          reason: 'yer tutucu uyuşmazlığı: ${e.key}');
    }
  });

  // PRODUCT_BRIEF §4 + Play "misleading claims": kurulamayacak mutlak iddialar.
  // "Zero-Trace" adı da aynı sebeple görünen metinden çıkarıldı (AUDIT_2026-10-05 §5).
  const forbiddenEn = [
    'no trace', 'zero-trace', 'zero trace', 'untraceable', 'leaves nothing',
    'cannot be recorded', "can't be recorded", 'screenshot-proof', 'military-grade',
    '100%', 'unhackable',
  ];
  const forbiddenTr = [
    'iz bırakmaz', 'iz kalmaz', 'hiçbir iz', 'zero-trace', 'zero trace', 'kaydedilemez',
    'askeri', '%100', 'hacklenemez',
  ];

  test('Türkçe büyük İ ile yazılmış yasak ifade de yakalanır', () {
    expect(_lowerTr('İz Bırakmaz').contains('iz bırakmaz'), isTrue);
  });

  test('hiçbir metin dürüstlük çizgisini aşan mutlak iddia içermez', () {
    for (final e in _messages(en)) {
      final v = e.value.toLowerCase();
      for (final f in forbiddenEn) {
        expect(v.contains(f), isFalse, reason: 'EN ${e.key} yasak ifade içeriyor: "$f"');
      }
    }
    for (final e in _messages(tr)) {
      final v = _lowerTr(e.value);
      for (final f in forbiddenTr) {
        expect(v.contains(f), isFalse, reason: 'TR ${e.key} yasak ifade içeriyor: "$f"');
      }
    }
  });

  testWidgets('desteklenmeyen cihaz dili (de) → İngilizce', (tester) async {
    late AppLocalizations l;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('de'),
      home: Builder(builder: (ctx) {
        l = AppLocalizations.of(ctx);
        return const SizedBox();
      }),
    ));
    expect(l.localeName, 'en');
    expect(l.homeJoinTitle, 'Join with an invite code');
  });

  testWidgets('Türkçe cihaz dili → Türkçe', (tester) async {
    late AppLocalizations l;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr', 'TR'),
      home: Builder(builder: (ctx) {
        l = AppLocalizations.of(ctx);
        return const SizedBox();
      }),
    ));
    expect(l.localeName, 'tr');
    expect(l.homeJoinTitle, 'Davet koduyla katıl');
  });
}
