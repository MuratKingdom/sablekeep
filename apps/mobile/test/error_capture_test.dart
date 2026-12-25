import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/error_capture.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// AUDIT_2026-10-05 (mobil) — main.dart yalnız runApp çağırıyordu: release'de build hatası gri
// ekran, asenkron hatalar sessizce kayboluyordu. Hata ekranı içerik/istisna metni GÖSTERMEZ
// (istisna mesajı token/oda kimliği gibi veriler taşıyabilir) ve kullanıcının dilindedir.

Widget _host(Locale locale, Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(body: child),
    );

void main() {
  final details = FlutterErrorDetails(exception: StateError('room=r-123 token=tg_secret'));

  testWidgets('hata ekranı kullanıcının dilinde ve istisna metnini göstermez', (tester) async {
    await tester.pumpWidget(_host(const Locale('en'), Builder(builder: (_) => friendlyErrorWidget(details))));
    expect(find.text(lookupAppLocalizations(const Locale('en')).errorWidgetMessage), findsOneWidget);
    expect(find.textContaining('tg_secret'), findsNothing);
    expect(find.textContaining('StateError'), findsNothing);

    await tester.pumpWidget(_host(const Locale('tr'), Builder(builder: (_) => friendlyErrorWidget(details))));
    expect(find.text(lookupAppLocalizations(const Locale('tr')).errorWidgetMessage), findsOneWidget);
  });

  testWidgets('yerelleştirme ağacı dışında da çökmez (İngilizce varsayılan)', (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: friendlyErrorWidget(details),
    ));
    expect(find.text(lookupAppLocalizations(const Locale('en')).errorWidgetMessage), findsOneWidget);
  });

  test('yakalanan hata yalnız tür adıyla kaydedilir (mesaj yok)', () {
    final events = <Map<String, Object?>>[];
    final ctx = errorContext(StateError('token=tg_secret'));
    events.add(ctx);
    expect(ctx, {'type': 'StateError'});
    expect(events.toString().contains('tg_secret'), isFalse);
  });
}
