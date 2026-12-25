import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_visual_screen.dart';
import 'package:tokengate_mobile/features/dev/visual_gallery_screen.dart';
import 'package:tokengate_mobile/features/media/view_once_media_visual_screen.dart';
import 'package:tokengate_mobile/features/rooms/join_room_visual_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby_visual_screen.dart';
import 'package:tokengate_mobile/features/security/safety_number_visual_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Faz 6.7 — görsel ekranlar smoke + gallery render testleri.
// Büyük yüzeyde render edilir (overflow yakalamak için).
// NOT: flutter test varsayılan fontu (Ahem) her glyph'i kare em-kutusu çizer; gerçek
// fonttan çok daha geniştir. Bu yüzden smoke testlerde yüzeyi geniş tutarız (overflow
// = test-font artefaktı, gerçek cihaz layout'u değil). Burada içerik VARLIĞI doğrulanır.
Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 2.0; // logical 700 x 1500
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), home: child));
  // pumpAndSettle KULLANMA: bekleme ekranındaki CircularProgressIndicator sonsuz animasyon.
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('A. Join room görsel ekran render + dürüstlük çizgisi', (tester) async {
    await _pump(tester, const JoinRoomVisualScreen());
    expect(find.text('Güvenli odaya katıl'), findsOneWidget);
    expect(find.text('TG-4821-91A7'), findsOneWidget);
    expect(find.text('Güvenli Odaya Gir'), findsOneWidget);
    expect(find.textContaining('Saklanmaz, kaydedilmez, paylaşılmaz'), findsOneWidget);
    expect(find.text('Zero-Trace'), findsOneWidget);
  });

  testWidgets('B. Waiting lobby render + onay durumu', (tester) async {
    await _pump(tester, const WaitingLobbyVisualScreen());
    expect(find.text('Token doğrulandı'), findsWidgets);
    expect(find.text('Zero-Trace Room'), findsOneWidget);
    expect(find.text('Oda sahibi onayı bekleniyor'), findsOneWidget);
    expect(find.text('Lobiden ayrıl'), findsOneWidget);
  });

  testWidgets('C. Zero-Trace chat render + verified banner + view-once', (tester) async {
    await _pump(tester, const ZeroTraceChatVisualScreen());
    expect(find.text('Verified secure session'), findsOneWidget);
    expect(find.text('Teklif_Detaylari.pdf'), findsOneWidget);
    expect(find.text('Kalan 1'), findsOneWidget);
    expect(find.textContaining('engellenir veya karartılır'), findsOneWidget);
  });

  testWidgets('D. Safety number render + unverified + katılımcılar', (tester) async {
    await _pump(tester, const SafetyNumberVisualScreen());
    expect(find.text('Unverified secure session'), findsOneWidget);
    expect(find.text('Doğruladım'), findsOneWidget);
    expect(find.text('Doğrulanmadı'), findsNWidgets(2));
  });

  testWidgets('E. View once media render + capture guard + honesty', (tester) async {
    await _pump(tester, const ViewOnceMediaVisualScreen());
    expect(find.text('Partnership Agreement'), findsOneWidget);
    expect(find.text('Yakalama koruması'), findsOneWidget);
    expect(find.text('Kalan: 1'), findsOneWidget);
    expect(find.textContaining('%100 garanti verilmez'), findsOneWidget);
  });

  testWidgets('Gallery: 5 ekran kartı listelenir ve route adları doğru', (tester) async {
    await _pump(tester, const VisualGalleryScreen());
    expect(visualGalleryEntries, hasLength(5));
    for (final e in visualGalleryEntries) {
      expect(find.text(e.title), findsOneWidget);
      expect(find.text(e.route), findsOneWidget);
    }
    // route haritası gallery + 5 ekran = 6 entry.
    expect(visualRoutes().keys, containsAll(<String>[
      '/visual', '/visual/join', '/visual/waiting', '/visual/chat', '/visual/safety', '/visual/view-once',
    ]));
  });

  testWidgets('Gallery: karta dokununca ilgili ekran açılır', (tester) async {
    await _pump(tester, const VisualGalleryScreen());
    await tester.tap(find.text('Zero-Trace chat'));
    await tester.pump(); // route push
    await tester.pump(const Duration(milliseconds: 400)); // transition
    expect(find.text('Verified secure session'), findsOneWidget);
  });
}
