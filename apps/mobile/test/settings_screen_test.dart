import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart';
import 'package:tokengate_mobile/core/app_version.dart';
import 'package:tokengate_mobile/core/error_capture.dart';
import 'package:tokengate_mobile/core/links/external_links.dart';
import 'package:tokengate_mobile/core/moderation/report_composer.dart';
import 'package:tokengate_mobile/core/review/review_prompter.dart';
import 'package:tokengate_mobile/features/onboarding/terms_acceptance.dart';
import 'package:tokengate_mobile/features/settings/settings_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// 3.10 + 2.8 — Ayarlar / Hakkında / Yasal. Yasal adresler dile göre; hata sayacı
// varsayılan KAPALI; sorun bildirimi kullanıcının e-posta taslağıyla.

class _FakeReview implements ReviewPrompter {
  int listingOpened = 0;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<void> requestReview() async {}
  @override
  Future<bool> openStoreListing() async {
    listingOpened++;
    return true;
  }
}

void main() {
  group('LegalLinks', () {
    test('EN adresleri', () {
      final l = LegalLinks.forLanguage('en');
      expect(l.privacy, 'https://sablekeep.com/privacy');
      expect(l.terms, 'https://sablekeep.com/terms');
      expect(l.childSafety, 'https://sablekeep.com/child-safety');
    });
    test('TR adresleri', () {
      final l = LegalLinks.forLanguage('tr');
      expect(l.privacy, 'https://sablekeep.com/tr/gizlilik');
      expect(l.terms, 'https://sablekeep.com/tr/sartlar');
      expect(l.childSafety, 'https://sablekeep.com/tr/cocuk-guvenligi');
    });
    test('desteklenmeyen dil → EN', () {
      expect(LegalLinks.forLanguage('de').privacy, 'https://sablekeep.com/privacy');
    });
  });

  test('şartlar değişti → yeniden kabul (kTermsVersion 2026-10-06)', () {
    expect(kTermsVersion, '2026-10-06');
  });

  group('SettingsScreen', () {
    late List<String> opened;
    late List<Uri> mails;
    late DiagnosticsReporter diagnostics;
    late InMemoryDiagnosticsPreference pref;
    late _FakeReview review;

    setUp(() {
      opened = [];
      mails = [];
      pref = InMemoryDiagnosticsPreference();
      diagnostics = DiagnosticsReporter(preference: pref, transport: null);
      review = _FakeReview();
    });

    Future<void> pump(WidgetTester tester, {Locale locale = const Locale('en')}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: SettingsScreen(
          diagnostics: diagnostics,
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
          composeEmail: (u) async {
            mails.add(u);
            return true;
          },
          review: review,
        ),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('yasal bağlantılar TR\'de Türkçe sayfaları açar', (tester) async {
      await pump(tester, locale: const Locale('tr'));
      await tapKey(tester, 'settings_privacy');
      await tapKey(tester, 'settings_terms');
      await tapKey(tester, 'settings_child_safety');
      expect(opened, [
        'https://sablekeep.com/tr/gizlilik',
        'https://sablekeep.com/tr/sartlar',
        'https://sablekeep.com/tr/cocuk-guvenligi',
      ]);
    });

    testWidgets('hata sayacı varsayılan KAPALI; açınca kaydedilir, açıklama görünür',
        (tester) async {
      await pump(tester);
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(en.settingsDiagnosticsBody), findsOneWidget);
      final sw = find.byKey(const Key('settings_diagnostics_switch'));
      expect(tester.widget<Switch>(sw).value, isFalse);
      await tapKey(tester, 'settings_diagnostics_switch');
      expect(tester.widget<Switch>(sw).value, isTrue);
      expect(diagnostics.enabled, isTrue);
      expect(await pref.read(), isTrue);
    });

    testWidgets('sorun bildir → abuse adresine içeriksiz e-posta taslağı (sürüm dahil)',
        (tester) async {
      await pump(tester);
      await tapKey(tester, 'settings_report_problem');
      final uri = mails.single;
      expect(uri.scheme, 'mailto');
      expect(uri.path, kAbuseEmail);
      final decoded = Uri.decodeComponent(uri.query);
      expect(decoded, contains(kAppVersion));
      expect(uri.toString().contains('+'), isFalse, reason: 'boşluk %20 olmalı');
    });

    testWidgets('sürüm görünür; lisanslar sayfası açılır; Play değerlendirmesi', (tester) async {
      await pump(tester);
      expect(find.text(kAppVersion), findsOneWidget);
      await tapKey(tester, 'settings_rate');
      expect(review.listingOpened, 1);
      await tapKey(tester, 'settings_licenses');
      expect(find.byType(LicensePage), findsOneWidget);
    });
  });

  testWidgets('ana ekranda ayarlar düğmesi Ayarlar ekranını açar', (tester) async {
    const storage = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(storage, (call) async {
      final args = call.arguments as Map?;
      if (call.method == 'read' && args?['key'] == 'tg_terms_accepted') return kTermsVersion;
      return null;
    });
    addTearDown(() => m.setMockMethodCallHandler(storage, null));
    await tester.pumpWidget(const TokenGateApp());
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const Key('home_settings_button')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
