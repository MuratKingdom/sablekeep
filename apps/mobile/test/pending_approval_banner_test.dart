import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart' show WaitingCandidate;
import 'package:tokengate_mobile/features/rooms/candidate_approval.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// SOHBETTEYKEN ONAY (CONTRACT-APPROVAL-IN-CHAT)
//
// Owner sohbete geçtikten sonra bekleme lobisinden çıkmış olur. GRUP odasında 3. kişi
// katılmak istediğinde owner'ın onu görebileceği hiçbir yer YOKTU: aday sunucuda bekler,
// owner haberdar bile olmaz, kimse odaya giremezdi. Onay şeridi bu boşluğu kapatır.

Widget _wrap(Widget child) => MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), home: Scaffold(body: child));

void main() {
  group('PendingApprovalBanner', () {
    testWidgets('aday yokken HİÇ görünmez (sohbeti gereksiz meşgul etmez)', (tester) async {
      await tester.pumpWidget(_wrap(PendingApprovalBanner(count: 0, onTap: () {})));

      expect(find.byKey(const Key('pending_approval_banner')), findsNothing);
    });

    testWidgets('tek aday için tekil metin gösterir', (tester) async {
      await tester.pumpWidget(_wrap(PendingApprovalBanner(count: 1, onTap: () {})));

      expect(find.byKey(const Key('pending_approval_banner')), findsOneWidget);
      expect(find.text('Bir kişi odaya katılmak istiyor'), findsOneWidget);
    });

    testWidgets('birden çok aday için sayıyı gösterir', (tester) async {
      await tester.pumpWidget(_wrap(PendingApprovalBanner(count: 3, onTap: () {})));

      expect(find.text('3 kişi odaya katılmak istiyor'), findsOneWidget);
    });

    testWidgets('dokununca onay sayfasını açan callback tetiklenir', (tester) async {
      var acildi = 0;
      await tester.pumpWidget(_wrap(PendingApprovalBanner(count: 1, onTap: () => acildi++)));

      await tester.tap(find.byKey(const Key('pending_approval_banner')));
      await tester.pump();

      expect(acildi, 1);
    });
  });

  group('CandidateApprovalSheet', () {
    const adaylar = [
      WaitingCandidate('cand-1', 'Z3Vlc3RQaw=='),
      WaitingCandidate('cand-2', 'b3RoZXJQaw=='),
    ];

    testWidgets('her aday için parmak izi + Onayla/Reddet gösterir', (tester) async {
      await tester.pumpWidget(_wrap(CandidateApprovalSheet(
        candidates: adaylar,
        onApprove: (_) {},
        onReject: (_) {},
      )));

      expect(find.byKey(const Key('candidate_fp_cand-1')), findsOneWidget);
      expect(find.byKey(const Key('candidate_fp_cand-2')), findsOneWidget);
      expect(find.byKey(const Key('approve_cand-1')), findsOneWidget);
      expect(find.byKey(const Key('reject_cand-1')), findsOneWidget);
    });

    testWidgets('doğru adayın kimliğiyle onaylar (karışmaz)', (tester) async {
      String? onaylanan;
      await tester.pumpWidget(_wrap(CandidateApprovalSheet(
        candidates: adaylar,
        onApprove: (id) => onaylanan = id,
        onReject: (_) {},
      )));

      await tester.tap(find.byKey(const Key('approve_cand-2')));
      await tester.pump();

      expect(onaylanan, 'cand-2');
    });

    testWidgets('doğru adayın kimliğiyle reddeder', (tester) async {
      String? reddedilen;
      await tester.pumpWidget(_wrap(CandidateApprovalSheet(
        candidates: adaylar,
        onApprove: (_) {},
        onReject: (id) => reddedilen = id,
      )));

      await tester.tap(find.byKey(const Key('reject_cand-1')));
      await tester.pump();

      expect(reddedilen, 'cand-1');
    });

    testWidgets('parmak izi UYARISI gösterilir — onay körlemesine yapılmasın', (tester) async {
      await tester.pumpWidget(_wrap(CandidateApprovalSheet(
        candidates: const [WaitingCandidate('cand-1', 'Z3Vlc3RQaw==')],
        onApprove: (_) {},
        onReject: (_) {},
      )));

      expect(find.textContaining('AYRI bir kanaldan'), findsOneWidget);
      expect(find.textContaining('onaylamayın'), findsOneWidget);
    });
  });

  // ── Faz 6.23 — onay ERİŞİLEBİLİRLİĞİ (cihaz testi bulgusu) ──────────────
  // Şerit eskiden üstte ince bir çizgiydi ve onaylamak üç adım sürüyordu.
  group('PendingApprovalBanner — yerinde karar', () {
    testWidgets('TEK aday: sayfa açmadan doğrudan onay/ret düğmeleri çıkar',
        (tester) async {
      var onaylandi = false;
      var reddedildi = false;
      var sayfaAcildi = false;

      await tester.pumpWidget(_wrap(PendingApprovalBanner(
        count: 1,
        onTap: () => sayfaAcildi = true,
        onApproveFirst: () => onaylandi = true,
        onRejectFirst: () => reddedildi = true,
      )));

      final onayla = find.byKey(const Key('approval_approve_inline'));
      expect(onayla, findsOneWidget, reason: 'tek adayda yerinde onay yok');
      expect(find.byKey(const Key('approval_reject_inline')), findsOneWidget);

      await tester.tap(onayla);
      await tester.pump();

      expect(onaylandi, isTrue);
      expect(reddedildi, isFalse);
      expect(sayfaAcildi, isFalse,
          reason: 'tek adayda gereksiz yere sayfa açıldı — üç adımlık dert sürüyor');
    });

    testWidgets('dokunma hedefi en az 48dp (tek elle basılabilmeli)',
        (tester) async {
      await tester.pumpWidget(_wrap(PendingApprovalBanner(
        count: 1,
        onTap: () {},
        onApproveFirst: () {},
        onRejectFirst: () {},
      )));

      final boyut =
          tester.getSize(find.byKey(const Key('approval_approve_inline')));
      expect(boyut.height, greaterThanOrEqualTo(48.0),
          reason: 'küçük hedefe basmak dert oluyordu');
    });

    testWidgets('ÇOK aday: liste kaçınılmaz → sayfayı açar', (tester) async {
      var sayfaAcildi = false;
      await tester.pumpWidget(_wrap(PendingApprovalBanner(
        count: 3,
        onTap: () => sayfaAcildi = true,
      )));

      expect(find.byKey(const Key('approval_approve_inline')), findsNothing,
          reason: 'çok adayda hangisini onayladığı belirsiz olurdu');
      await tester.tap(find.byKey(const Key('pending_approval_banner')));
      await tester.pump();
      expect(sayfaAcildi, isTrue);
    });
  });
}
