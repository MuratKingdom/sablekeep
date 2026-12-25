import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

final _tr = lookupAppLocalizations(const Locale('tr'));

void main() {
  group('room_closed → wipe summary', () {
    test('reason → doğru özet', () {
      expect(wipeSummaryFor(_tr, 'ended').title, 'Oda kapatıldı');
      // 2026-09-01: oda süresi kavramı üründen kaldırıldığı için (DECISION_2026-08-16)
      // bu dal artık kullanıcıya var olmayan bir kuralı anlatmıyor.
      expect(wipeSummaryFor(_tr, 'expired').title, 'Oda kapatıldı');
      expect(wipeSummaryFor(_tr, 'wiped').title, 'Oda silindi');
      expect(wipeSummaryFor(_tr, 'unknown').title, 'Oda kapandı');
    });
  });

  testWidgets('WipeSummaryScreen başlığı gösterir', (tester) async {
    await tester.pumpWidget(const MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: Locale('tr'), home: WipeSummaryScreen(reason: 'wiped')));
    expect(find.text('Oda silindi'), findsOneWidget);
  });
}
