import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/rooms/join_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_room_screen.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

void main() {
  testWidgets('Join form: geçerli token onJoin callback tetikler', (tester) async {
    String? joined;
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), home: JoinRoomScreen(onJoin: (t) => joined = t)));
    await tester.enterText(find.byKey(const Key('token_field')), 'tg_ABCDEF');
    await tester.tap(find.byKey(const Key('join_button')));
    await tester.pump();
    expect(joined, 'tg_ABCDEF');
  });

  testWidgets('Join form: geçersiz token hata gösterir, callback yok', (tester) async {
    String? joined;
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), home: JoinRoomScreen(onJoin: (t) => joined = t)));
    await tester.enterText(find.byKey(const Key('token_field')), 'invalid');
    await tester.tap(find.byKey(const Key('join_button')));
    await tester.pump();
    expect(joined, isNull);
    expect(find.text('Davet kodları “tg_” ile başlar. Kodu kontrol edip tekrar deneyin.'), findsOneWidget);
  });

  testWidgets('Join form: boş token → "boş olamaz", callback yok', (tester) async {
    String? joined;
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), home: JoinRoomScreen(onJoin: (t) => joined = t)));
    await tester.tap(find.byKey(const Key('join_button')));
    await tester.pump();
    expect(joined, isNull);
    expect(find.text('Davet kodunu girin.'), findsOneWidget);
  });

  testWidgets('Waiting room: waiting state → bekleme göstergesi', (tester) async {
    await tester.pumpWidget(const MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: Locale('tr'), home: WaitingRoomScreen(state: WaitingState.waiting)));
    expect(find.byKey(const Key('waiting_text')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Chat: decrypt edilmiş mesaj baloncukta görünür + verified banner', (tester) async {
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      home: ZeroTraceChatScreen(
        messages: const [ChatMessage('merhaba', false)],
        trustStatus: TrustStatus.verified,
        onSend: (_) {},
        onOpenSafetyNumber: () {},
      ),
    ));
    expect(find.text('merhaba'), findsOneWidget);
    expect(find.text('Doğrulandı'), findsOneWidget);
    expect(find.byKey(const Key('composer_field')), findsOneWidget);
  });

  testWidgets('Chat: changed trust → gönderim bloklanır (composer yok)', (tester) async {
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      home: ZeroTraceChatScreen(
        messages: const [],
        trustStatus: TrustStatus.changed,
        onSend: (_) {},
        onOpenSafetyNumber: () {},
      ),
    ));
    expect(find.byKey(const Key('blocked_notice')), findsOneWidget);
    expect(find.byKey(const Key('composer_field')), findsNothing);
  });
}
