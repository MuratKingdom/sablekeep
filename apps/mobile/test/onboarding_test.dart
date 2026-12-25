import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/links/external_links.dart';
import 'package:tokengate_mobile/features/onboarding/onboarding_gate.dart';
import 'package:tokengate_mobile/features/onboarding/onboarding_screen.dart';
import 'package:tokengate_mobile/features/onboarding/terms_acceptance.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// G-Comply — ilk açılış: ürün ne yapar, neyi KORUYAMAZ (dürüstlük çizgisi), 18+ ve
// Kullanım Şartları / Gizlilik Politikası onayı. Play UGC politikası, içerik üretmeden önce
// şartların kabulünü ister. Onay sürümlüdür: şartlar değişince ekran yeniden gelir.

class _MemoryStore implements TermsAcceptanceStore {
  String? value;
  _MemoryStore([this.value]);
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

Widget _app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: home,
    );

final _en = lookupAppLocalizations(const Locale('en'));

Future<void> _toLastPage(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.tap(find.byKey(const Key('onboarding_next')));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('ilk sayfa ürünü anlatır; ileri ile son sayfaya gidilir', (tester) async {
    await tester.pumpWidget(_app(OnboardingScreen(onAccepted: () {}, openUrl: (_) async => true)));
    expect(find.text(_en.onboardingIntroTitle), findsOneWidget);
    await _toLastPage(tester);
    expect(find.text(_en.onboardingTermsTitle), findsOneWidget);
  });

  testWidgets('ikinci sayfa korumanın SINIRINI açıkça söyler', (tester) async {
    await tester.pumpWidget(_app(OnboardingScreen(onAccepted: () {}, openUrl: (_) async => true)));
    await tester.tap(find.byKey(const Key('onboarding_next')));
    await tester.pumpAndSettle();
    expect(find.text(_en.onboardingLimitsTitle), findsOneWidget);
    expect(find.text(_en.onboardingLimitsCannot), findsOneWidget);
  });

  testWidgets('onay kutusu işaretlenmeden devam edilemez', (tester) async {
    var accepted = 0;
    await tester.pumpWidget(
        _app(OnboardingScreen(onAccepted: () => accepted++, openUrl: (_) async => true)));
    await _toLastPage(tester);

    await tester.tap(find.byKey(const Key('onboarding_accept')));
    await tester.pump();
    expect(accepted, 0, reason: 'şartlar kabul edilmeden ilerlenemez');

    await tester.tap(find.byKey(const Key('onboarding_agree_checkbox')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding_accept')));
    await tester.pump();
    expect(accepted, 1);
  });

  for (final lang in ['en', 'tr']) {
    testWidgets('şartlar ve gizlilik bağlantıları cihaz dilindeki sayfayı açar ($lang)',
        (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(_app(
          OnboardingScreen(
              onAccepted: () {},
              openUrl: (u) async {
                opened.add(u);
                return true;
              }),
          locale: Locale(lang)));
      await _toLastPage(tester);
      await tester.tap(find.byKey(const Key('onboarding_terms_link')));
      await tester.tap(find.byKey(const Key('onboarding_privacy_link')));
      final links = LegalLinks.forLanguage(lang);
      expect(opened, [links.terms, links.privacy]);
    });
  }

  group('OnboardingGate', () {
    Widget gate(_MemoryStore store) => _app(OnboardingGate(
          store: store,
          openUrl: (_) async => true,
          child: const Text('HOME'),
        ));

    testWidgets('güncel sürüm kabul edilmişse doğrudan uygulama açılır', (tester) async {
      await tester.pumpWidget(gate(_MemoryStore(kTermsVersion)));
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
    });

    testWidgets('hiç kabul yoksa tanıtım gösterilir; kabulden sonra sürüm kaydedilir', (tester) async {
      final store = _MemoryStore();
      await tester.pumpWidget(gate(store));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await _toLastPage(tester);
      await tester.tap(find.byKey(const Key('onboarding_agree_checkbox')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('onboarding_accept')));
      await tester.pumpAndSettle();

      expect(store.value, kTermsVersion);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('şartlar değişince (eski sürüm) yeniden sorulur', (tester) async {
      await tester.pumpWidget(gate(_MemoryStore('2000-01-01')));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });
  });

  testWidgets('Türkçe render edilir', (tester) async {
    final tr = lookupAppLocalizations(const Locale('tr'));
    await tester.pumpWidget(_app(OnboardingScreen(onAccepted: () {}, openUrl: (_) async => true),
        locale: const Locale('tr')));
    expect(find.text(tr.onboardingIntroTitle), findsOneWidget);
  });
}
