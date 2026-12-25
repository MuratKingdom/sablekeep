import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/session/delivery_status.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/features/chat/message_composer.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// 2.5 — teslim durumu UI: baloncukta durum + başarısızda "dokun → yeniden dene";
// composer YALNIZ gönderim kabul edildiğinde temizlenir.

Widget _app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(body: home),
    );

void main() {
  group('MessageBubble durum', () {
    testWidgets('gönderiliyor → saat ikonu', (tester) async {
      await tester.pumpWidget(_app(const MessageBubble(ChatMessage('a', true,
          ts: 1700, cid: 'c1', delivery: MessageDelivery.sending))));
      expect(find.byKey(const Key('msg_status_sending')), findsOneWidget);
      expect(find.bySemanticsLabel('Sending…'), findsOneWidget);
      expect(find.byKey(const Key('msg_status_failed')), findsNothing);
    });

    testWidgets('iletildi → TEK tik (okundu tiki YOK)', (tester) async {
      await tester.pumpWidget(_app(const MessageBubble(ChatMessage('a', true,
          ts: 1700, cid: 'c1', delivery: MessageDelivery.sent, deliveredCount: 1))));
      expect(find.byKey(const Key('msg_status_sent')), findsOneWidget);
      expect(find.byIcon(Icons.done_all_rounded), findsNothing,
          reason: 'çift tik "okundu" sanılır; yalnız karşı cihaza iletildi');
      expect(find.bySemanticsLabel('Delivered'), findsOneWidget);
    });

    testWidgets('grup: birden çok cihaza iletildi → "Delivered to 3"', (tester) async {
      await tester.pumpWidget(_app(const MessageBubble(ChatMessage('a', true,
          ts: 1700, cid: 'c1', delivery: MessageDelivery.sent, deliveredCount: 3))));
      expect(find.text('Delivered to 3'), findsOneWidget);
    });

    testWidgets('başarısız (genel) → "Not delivered · Tap to retry"; dokununca onRetry', (tester) async {
      var retried = 0;
      await tester.pumpWidget(_app(MessageBubble(
        const ChatMessage('a', true,
            ts: 1700,
            cid: 'c1',
            delivery: MessageDelivery.failed,
            failure: DeliveryFailure.timeout),
        onRetry: () => retried++,
      )));
      expect(find.byKey(const Key('msg_status_failed')), findsOneWidget);
      expect(find.text('Not delivered · Tap to retry'), findsOneWidget);
      await tester.tap(find.text('a'));
      await tester.pump();
      expect(retried, 1);
    });

    testWidgets('başarısız (kimse çevrimiçi değil) → dürüst açıklama', (tester) async {
      await tester.pumpWidget(_app(MessageBubble(
        const ChatMessage('a', true,
            ts: 1700,
            cid: 'c1',
            delivery: MessageDelivery.failed,
            failure: DeliveryFailure.offline),
        onRetry: () {},
      )));
      expect(
          find.text(
              "Not delivered — nobody else is online. Messages aren't stored, so try again when they're back."),
          findsOneWidget);
      expect(find.text('Tap to retry'), findsOneWidget);
    });

    testWidgets('TR: başarısız baloncuk Türkçe', (tester) async {
      await tester.pumpWidget(_app(
        MessageBubble(
          const ChatMessage('a', true,
              ts: 1700,
              cid: 'c1',
              delivery: MessageDelivery.failed,
              failure: DeliveryFailure.connection),
          onRetry: () {},
        ),
        locale: const Locale('tr'),
      ));
      expect(find.text('İletilmedi · Yeniden denemek için dokun'), findsOneWidget);
    });

    testWidgets('gelen mesajda durum göstergesi yok', (tester) async {
      await tester.pumpWidget(_app(const MessageBubble(ChatMessage('b', false, ts: 1700))));
      expect(find.byKey(const Key('msg_status_sending')), findsNothing);
      expect(find.byKey(const Key('msg_status_sent')), findsNothing);
      expect(find.byKey(const Key('msg_status_failed')), findsNothing);
    });
  });

  group('ZeroTraceChatScreen yeniden deneme', () {
    testWidgets('başarısız baloncuğa dokunmak onRetry(cid) çağırır', (tester) async {
      String? retried;
      await tester.pumpWidget(_app(ZeroTraceChatScreen(
        messages: const [
          ChatMessage('olmadı', true,
              ts: 1700, cid: 'cid-9', delivery: MessageDelivery.failed, failure: DeliveryFailure.offline),
        ],
        trustStatus: TrustStatus.unverified,
        onSend: (_) {},
        onOpenSafetyNumber: () {},
        onRetry: (cid) => retried = cid,
      )));
      await tester.tap(find.byKey(const Key('msg_retry_cid-9')));
      await tester.pump();
      expect(retried, 'cid-9');
    });
  });

  group('MessageComposer', () {
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('composer_field')), text);
      await tester.tap(find.byKey(const Key('send_button')));
      await tester.pump();
    }

    String fieldText(WidgetTester tester) =>
        tester.widget<TextField>(find.byKey(const Key('composer_field'))).controller!.text;

    testWidgets('gönderim REDDEDİLİRSE (false) metin kutuda KALIR', (tester) async {
      Future<bool> reject(String _) async => false;
      await tester.pumpWidget(_app(MessageComposer(onSend: reject)));
      await type(tester, 'kaybolmasın');
      expect(fieldText(tester), 'kaybolmasın');
    });

    testWidgets('gönderim kabul edilirse (true) kutu temizlenir', (tester) async {
      String? sent;
      Future<bool> accept(String t) async {
        sent = t;
        return true;
      }

      await tester.pumpWidget(_app(MessageComposer(onSend: accept)));
      await type(tester, 'gitti');
      expect(sent, 'gitti');
      expect(fieldText(tester), '');
    });

    testWidgets('void geri çağırım (eski kullanım) → temizlenir', (tester) async {
      await tester.pumpWidget(_app(MessageComposer(onSend: (_) {})));
      await type(tester, 'eski');
      expect(fieldText(tester), '');
    });
  });
}
