import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

/// Kullanıcıya GÖSTERİLEN metnin sunucu kuralıyla uyuşması.
/// Sözleşme: token yalnız maxMembers <= 2 iken tek kullanımlıktır
/// (apps/api/src/modules/rooms/room.service.ts — tokens.issue({singleUse: max <= 2})).
/// Grup odasında "yalnız bir kişi katılabilir" demek YANLIŞ bilgidir.
final _tr = lookupAppLocalizations(const Locale('tr'));

void main() {
  Future<void> pumpLobby(WidgetTester t, {required int maxMembers}) async {
    await t.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      home: WaitingLobby(
        isOwner: true,
        statusLabel: 'Misafir bekleniyor…',
        shareToken: 'TOKEN123',
        maxMembers: maxMembers,
        onExit: () {},
      ),
    ));
    await t.pump();
  }

  testWidgets('birebir odada davet tek kullanımlık olarak anlatılır', (t) async {
    await pumpLobby(t, maxMembers: 2);
    expect(find.textContaining('Tek kullanımlık'), findsOneWidget);
    expect(find.textContaining('yalnız bir kişi'), findsOneWidget);
  });

  testWidgets('grup odasında "yalnız bir kişi" DENMEZ', (t) async {
    await pumpLobby(t, maxMembers: 10);
    expect(find.textContaining('yalnız bir kişi'), findsNothing);
    expect(find.textContaining('Tek kullanımlık'), findsNothing);
  });

  testWidgets('grup odasında kapasite söylenir', (t) async {
    await pumpLobby(t, maxMembers: 10);
    expect(find.textContaining('10'), findsWidgets);
  });

  test('kapanış özeti kaldırılmış "oda süresi" kavramını kullanmaz', () {
    for (final reason in ['ended', 'expired', 'wiped', 'bilinmeyen']) {
      final s = wipeSummaryFor(_tr, reason);
      expect(s.title.toLowerCase(), isNot(contains('süre')),
          reason: '$reason başlığı süre kavramı içeriyor');
      expect(s.detail.toLowerCase(), isNot(contains('oda süresi')),
          reason: '$reason detayı kaldırılmış oda süresinden bahsediyor');
    }
  });
}
