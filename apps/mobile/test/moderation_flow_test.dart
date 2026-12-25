import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/features/moderation/moderation_flow.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Play UGC — uygulama içi BİLDİR / ENGELLE / ODADAN ÇIKAR akışı (widget düzeyi).
// Gelen mesaja uzun bas → kişi sayfası → bildir sayfası → e-posta taslağı (mailto) ya da
// e-posta uygulaması yoksa panoya kopyala. Rapor YALNIZ işaretlenen mesajları taşır.

const _t0 = 1759672980000;
const _spammer = 'm_abcd1234';

final _messages = [
  const ChatMessage('hello there', false, ts: _t0, senderId: _spammer),
  const ChatMessage('buy followers at spam.example', false, ts: _t0 + 60000, senderId: _spammer),
  const ChatMessage('my reply', true, ts: _t0 + 120000),
  const ChatMessage('other person speaking', false, ts: _t0 + 180000, senderId: 'm_zzzz9999'),
];

class _Rec {
  final composed = <Uri>[];
  final copied = <String>[];
  final blocked = <String>[];
  final removed = <String>[];
  bool composeResult = true;
  bool removeResult = true;
}

Map<String, String> _mailtoQuery(Uri uri) => {
      for (final part in uri.query.split('&'))
        part.substring(0, part.indexOf('=')):
            Uri.decodeComponent(part.substring(part.indexOf('=') + 1)),
    };

Future<void> _pump(
  WidgetTester tester,
  _Rec rec, {
  bool isOwner = false,
  String? directPeerId,
  List<ChatMessage>? messages,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final flow = ModerationFlow(
    isOwner: isOwner,
    roomId: 'room-42',
    labelFor: (id) => 'Member ${id.substring(2, 6)}',
    isBlocked: rec.blocked.contains,
    composeEmail: (uri) async {
      rec.composed.add(uri);
      return rec.composeResult;
    },
    copyText: (t) async => rec.copied.add(t),
    onBlock: (id) async {
      rec.blocked.add(id);
      return true;
    },
    onRemove: (id) async {
      rec.removed.add(id);
      return rec.removeResult;
    },
  );
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    home: ZeroTraceChatScreen(
      messages: messages ?? _messages,
      trustStatus: TrustStatus.verified,
      onSend: (_) {},
      onOpenSafetyNumber: () {},
      onSenderActions: flow.open,
      directPeerId: directPeerId,
    ),
  ));
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('uzun bas → Bildir → yalnız işaretli mesaj e-posta taslağına girer', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec);

    await tester.longPress(find.text('buy followers at spam.example'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('member_actions_sheet')), findsOneWidget);
    expect(find.text('Member abcd'), findsWidgets);

    await _tapKey(tester, 'member_action_report');
    expect(find.byKey(const Key('report_sheet')), findsOneWidget);

    // Basılan mesaj ön-seçili, diğeri seçili DEĞİL.
    final pressed = tester.widget<CheckboxListTile>(find.byKey(const Key('report_msg_1')));
    final other = tester.widget<CheckboxListTile>(find.byKey(const Key('report_msg_0')));
    expect(pressed.value, isTrue);
    expect(other.value, isFalse);
    // Başka gönderenin ve kendi mesajım listede yok.
    expect(find.byKey(const Key('report_msg_2')), findsNothing);

    // Sebep seçilmeden gönderilemez.
    await _tapKey(tester, 'report_send');
    expect(rec.composed, isEmpty);

    await _tapKey(tester, 'report_reason_spam_or_scam');
    await tester.enterText(find.byKey(const Key('report_note')), 'keeps sending links');
    await _tapKey(tester, 'report_send');

    expect(rec.composed, hasLength(1));
    final uri = rec.composed.single;
    expect(uri.scheme, 'mailto');
    expect(uri.path, 'abuse@sablekeep.com');
    final q = _mailtoQuery(uri);
    expect(q['subject'], 'Sablekeep report: Spam or scam');
    final body = q['body']!;
    expect(body, contains('Member abcd: buy followers at spam.example'));
    expect(body, contains('reporter_note: keeps sending links'));
    expect(body, contains('room_id: room-42'));
    expect(body, isNot(contains('hello there')), reason: 'işaretlenmeyen mesaj rapora girmemeli');
    expect(body, isNot(contains('my reply')));
    expect(body, isNot(contains('other person speaking')));

    // Rapordan sonra "Ayrıca engelle?" sorulur; vazgeçilebilir.
    expect(find.byKey(const Key('block_confirm_dialog')), findsOneWidget);
    await _tapKey(tester, 'block_confirm_cancel');
    expect(rec.blocked, isEmpty);
  });

  testWidgets('rapordan sonra "ayrıca engelle" onaylanırsa engellenir', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec);
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'member_action_report');
    await _tapKey(tester, 'report_reason_harassment_or_threats');
    await _tapKey(tester, 'report_send');
    await _tapKey(tester, 'block_confirm');
    expect(rec.blocked, [_spammer]);
  });

  testWidgets('e-posta uygulaması yoksa rapor panoya kopyalanır ve adres gösterilir',
      (tester) async {
    final rec = _Rec()..composeResult = false;
    await _pump(tester, rec);
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'member_action_report');
    await _tapKey(tester, 'report_reason_something_else');
    await _tapKey(tester, 'report_send');

    expect(rec.copied, hasLength(1));
    expect(rec.copied.single, startsWith('To: abuse@sablekeep.com'));
    expect(rec.copied.single, contains('Member abcd: hello there'));
    expect(find.textContaining('abuse@sablekeep.com'), findsOneWidget);
  });

  testWidgets('owner olmayan: "Odadan çıkar" seçeneği YOK', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec);
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('member_action_report')), findsOneWidget);
    expect(find.byKey(const Key('member_action_block')), findsOneWidget);
    expect(find.byKey(const Key('member_action_remove')), findsNothing);
  });

  testWidgets('owner: Odadan çıkar → tehlike onayı → onRemove', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec, isOwner: true);
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'member_action_remove');
    expect(find.byKey(const Key('remove_confirm_dialog')), findsOneWidget);
    await _tapKey(tester, 'remove_confirm');
    expect(rec.removed, [_spammer]);
    expect(find.text('Member abcd was removed from the room.'), findsOneWidget);
  });

  testWidgets('Engelle → onay diyaloğu dürüst uyarıyı içerir → onBlock', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec);
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'member_action_block');
    expect(find.textContaining('can still see what you send'), findsOneWidget);
    await _tapKey(tester, 'block_confirm');
    expect(rec.blocked, [_spammer]);
  });

  testWidgets('kendi mesajıma uzun basmak hiçbir şey açmaz', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec);
    await tester.longPress(find.text('my reply'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('member_actions_sheet')), findsNothing);
  });

  testWidgets('⋮ menü: 1:1 odada doğrudan karşı tarafın sayfasını açar', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec, directPeerId: _spammer);
    await _tapKey(tester, 'chat_overflow_menu');
    await _tapKey(tester, 'menu_report_block');
    expect(find.byKey(const Key('member_actions_sheet')), findsOneWidget);
  });

  testWidgets('⋮ menü: karşı taraf belli değilse uzun-bas ipucunu gösterir', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec, messages: const []);
    await _tapKey(tester, 'chat_overflow_menu');
    await _tapKey(tester, 'menu_report_block');
    expect(find.text('Press and hold a message to report or block its sender.'), findsOneWidget);
    expect(find.byKey(const Key('member_actions_sheet')), findsNothing);
  });

  testWidgets('Türkçe: sayfa ve bildir ekranı Türkçe', (tester) async {
    final rec = _Rec();
    await _pump(tester, rec, locale: const Locale('tr'), isOwner: true);
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
    expect(find.text('Bildir'), findsOneWidget);
    expect(find.text('Engelle'), findsOneWidget);
    expect(find.text('Odadan çıkar'), findsOneWidget);
    await _tapKey(tester, 'member_action_report');
    expect(find.text('Raporu e-postayla gönder'), findsOneWidget);
  });
}
