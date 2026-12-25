import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart' show SessionErrorScreen;
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';
import 'package:tokengate_mobile/features/rooms/create_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/join_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// G1 — ekranlar İngilizce yerelde gerçekten İngilizce render edilir mi?
// Gömülü (ARB'ye taşınmamış) Türkçe metin kalırsa bu testler yakalar.

final _turkishChars = RegExp('[çğışöüÇĞİŞÖÜ]');

Widget _en(Widget home) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: home,
    );

/// Ekrandaki tüm Text/RichText içeriğinde Türkçe'ye özgü karakter olmamalı.
void _expectNoTurkish(WidgetTester tester) {
  final texts = <String>[
    for (final t in tester.widgetList<Text>(find.byType(Text)))
      t.data ?? t.textSpan?.toPlainText() ?? '',
    for (final r in tester.widgetList<RichText>(find.byType(RichText)))
      r.text.toPlainText(),
  ];
  final offenders = texts.where(_turkishChars.hasMatch).toList();
  expect(offenders, isEmpty, reason: 'EN ekranda Türkçe metin kaldı');
}

void main() {
  testWidgets('JoinRoomScreen İngilizce render edilir', (tester) async {
    await tester.pumpWidget(_en(JoinRoomScreen(onJoin: (_) {})));

    expect(find.text('Join room'), findsOneWidget);
    expect(find.text('Join a secure room'), findsOneWidget);
    expect(find.text('Enter secure room'), findsOneWidget);

    await tester.tap(find.byKey(const Key('join_button')));
    await tester.pump();
    expect(find.text('Enter the invite code.'), findsOneWidget);
    _expectNoTurkish(tester);
  });

  testWidgets('CreateRoomScreen İngilizce render edilir ("Private room" adı)',
      (tester) async {
    await tester.pumpWidget(_en(CreateRoomScreen(
      api: MockTokenGateApi(),
      ownerPublicKey: () async => 'pk',
    )));

    expect(find.text('Private room'), findsOneWidget); // başlık tek: H1 (app bar boş)
    expect(find.text('Disappearing messages'), findsOneWidget);
    expect(find.text('Create room'), findsOneWidget);
    expect(find.textContaining('Zero-Trace'), findsNothing);
    _expectNoTurkish(tester);
  });

  testWidgets('WaitingLobby (owner) İngilizce render edilir', (tester) async {
    await tester.pumpWidget(_en(WaitingLobby(
      isOwner: true,
      shareToken: 'tg_EN_TOKEN',
      statusLabel: 'Waiting for guest…',
      maxMembers: 5,
      onExit: () {},
    )));

    expect(find.text('Your room is ready'), findsOneWidget);
    expect(find.text('Invite your guest'), findsOneWidget);
    expect(find.textContaining('The room holds 5 people'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    _expectNoTurkish(tester);
  });

  testWidgets('WipeSummaryScreen İngilizce + dürüstlük notu', (tester) async {
    await tester.pumpWidget(
        _en(WipeSummaryScreen(reason: 'ended', onHome: () {})));

    expect(find.text('Room closed'), findsOneWidget);
    expect(find.text('Back to home'), findsOneWidget);
    expect(find.textContaining('Not covered:'), findsOneWidget);
    _expectNoTurkish(tester);
  });

  testWidgets('Chat (boş) ve hata ekranı İngilizce render edilir', (tester) async {
    await tester.pumpWidget(_en(ZeroTraceChatScreen(
      messages: const [],
      trustStatus: TrustStatus.unverified,
      onSend: (_) {},
      onOpenSafetyNumber: () {},
    )));
    expect(find.text('Private room'), findsOneWidget);
    expect(find.text('Secure room ready'), findsOneWidget);
    expect(find.textContaining('on supported devices'), findsWidgets);
    _expectNoTurkish(tester);

    await tester.pumpWidget(
        _en(SessionErrorScreen(code: 'connection_lost', onHome: () {})));
    expect(find.textContaining('Connection lost'), findsOneWidget);
    _expectNoTurkish(tester);
  });
}
