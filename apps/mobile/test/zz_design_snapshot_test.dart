@Tags(['screenshot'])
library;

// GEÇİCİ — tasarım turu için gerçek ekranların bugünkü halini PNG olarak çeker.
// Çıktı DESIGN_SNAPSHOT_DIR ortam değişkenindeki klasöre yazılır (repo dışı). Commit edilmez.

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart' show ApiException;
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/features/identity/identity_gate.dart';
import 'package:tokengate_mobile/features/rooms/leave_room_dialog.dart';
import 'package:tokengate_mobile/core/session/delivery_status.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/features/moderation/moderation_flow.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';
import 'package:tokengate_mobile/features/rooms/create_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/join_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/features/security/safety_number_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';
import 'package:tokengate_mobile/features/onboarding/onboarding_screen.dart';
import 'package:tokengate_mobile/core/error_capture.dart';
import 'package:tokengate_mobile/core/review/review_prompter.dart';
import 'package:tokengate_mobile/features/permissions/permission_sheets.dart';
import 'package:tokengate_mobile/features/settings/settings_screen.dart';
import 'support/test_fonts.dart';

final _out = Platform.environment['DESIGN_SNAPSHOT_DIR'] ?? 'build/design_snapshot';

Future<void> _shot(WidgetTester tester, String name, Widget home,
    {Locale locale = const Locale('en'), Future<void> Function(WidgetTester)? before}) async {
  final key = GlobalKey();
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.6;
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      theme: home is TokenGateApp ? null : ThemeData(),
      home: home,
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (before != null) {
    await before(tester);
    await tester.pumpAndSettle();
  }
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_out).createSync(recursive: true);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('tasarım anlık görüntüleri', (tester) async {
    await _shot(tester, '02_create_room', CreateRoomScreen(api: MockTokenGateApi(), ownerPublicKey: () async => 'pk'));
    await _shot(tester, '03_join', JoinRoomScreen(onJoin: (_) {}));
    await _shot(tester, '04_lobby_owner', WaitingLobby(
      isOwner: true, shareToken: 'tg_7Hq2-Kd9x-PL4m-Zr8a', statusLabel: 'Waiting for guest…',
      maxMembers: 5, onExit: () {}));
    await _shot(tester, '05_chat', ZeroTraceChatScreen(
      messages: const [
        ChatMessage('Hi — I sent the draft contract.', false, ts: 1700000000000),
        ChatMessage('Got it. Opening it now.', true, ts: 1700000060000),
        ChatMessage('Clause 4 has the revised price.', false, ts: 1700000120000),
      ],
      trustStatus: TrustStatus.verified,
      onSend: (_) {},
      onOpenSafetyNumber: () {},
    ));
    await _shot(tester, '06_chat_empty', ZeroTraceChatScreen(
      messages: const [], trustStatus: TrustStatus.unverified, onSend: (_) {}, onOpenSafetyNumber: () {}));
    await _shot(tester, '07_safety_number', SafetyNumberScreen(
      safetyNumber: '48213 90127 33410 56782 12093 77451', onMarkVerified: () {}));
    await _shot(tester, '08_wipe_summary', WipeSummaryScreen(reason: 'ended', onHome: () {}));
    await _shot(tester, '09_error', SessionErrorScreen(code: 'room_closed', onHome: () {}));
    await _shot(tester, '10_lobby_owner_tr', WaitingLobby(
      isOwner: true, shareToken: 'tg_7Hq2-Kd9x-PL4m-Zr8a', statusLabel: 'Misafir bekleniyor…',
      maxMembers: 5, onExit: () {}), locale: const Locale('tr'));
    await _shot(tester, '11_lobby_owner_share', WaitingLobby(
      isOwner: true, shareToken: 'tg_7Hq2-Kd9x-PL4m-Zr8a', statusLabel: 'Waiting for guest…',
      maxMembers: 2, onExit: () {}, onShare: () {}));
    await _shot(tester, '12_lobby_guest', WaitingLobby(
      isOwner: false, statusLabel: "Waiting for the room owner's approval…", onExit: () {}));
    await _shot(tester, '13_chat_blocked', ZeroTraceChatScreen(
      messages: const [ChatMessage('Clause 4 has the revised price.', false, ts: 1700000120000)],
      trustStatus: TrustStatus.changed, onSend: (_) {}, onOpenSafetyNumber: () {}));
    await _shot(tester, '14_chat_verified_tr', ZeroTraceChatScreen(
      messages: const [
        ChatMessage('Sözleşme taslağını gönderdim.', false, ts: 1700000000000),
        ChatMessage('Aldım, açıyorum.', true, ts: 1700000060000),
      ],
      trustStatus: TrustStatus.verified, onSend: (_) {}, onOpenSafetyNumber: () {},
      onVoiceCall: () {}, onVideoCall: () {}), locale: const Locale('tr'));
    await _shot(tester, '15_create_room_tr', CreateRoomScreen(api: MockTokenGateApi(), ownerPublicKey: () async => 'pk'),
      locale: const Locale('tr'));
    await _shot(tester, '16_wipe_summary_tr', WipeSummaryScreen(reason: 'ended', onHome: () {}),
      locale: const Locale('tr'));
    await _shot(tester, '17_join_tr', JoinRoomScreen(onJoin: (_) {}), locale: const Locale('tr'));
    await _shot(tester, '18_safety_number_tr', SafetyNumberScreen(
      safetyNumber: '48213 90127 33410 56782 12093 77451', onMarkVerified: () {}), locale: const Locale('tr'));

    // ── 2.5 — teslim durumu: gönderiliyor / iletildi / iletilmedi (genel + kimse yok) ──
    Widget deliveryChat(List<String> texts, {bool group = false}) => ZeroTraceChatScreen(
          messages: [
            ChatMessage(texts[0], false, ts: 1700000000000),
            ChatMessage(texts[1], true,
                ts: 1700000060000, cid: 'c1', delivery: MessageDelivery.sent,
                deliveredCount: group ? 3 : 1),
            ChatMessage(texts[2], true,
                ts: 1700000120000, cid: 'c2', delivery: MessageDelivery.failed,
                failure: DeliveryFailure.offline),
            ChatMessage(texts[3], true,
                ts: 1700000180000, cid: 'c3', delivery: MessageDelivery.failed,
                failure: DeliveryFailure.timeout),
            ChatMessage(texts[4], true,
                ts: 1700000240000, cid: 'c4', delivery: MessageDelivery.sending),
          ],
          trustStatus: TrustStatus.verified,
          onSend: (_) {},
          onOpenSafetyNumber: () {},
          onRetry: (_) {},
        );
    const enTexts = [
      'Hi — I sent the draft contract.',
      'Got it. Opening it now.',
      'Are you still there?',
      'Clause 4 looks fine to me.',
      'Signing now.',
    ];
    const trTexts = [
      'Sözleşme taslağını gönderdim.',
      'Aldım, açıyorum.',
      'Hâlâ orada mısın?',
      '4. madde bence uygun.',
      'Şimdi imzalıyorum.',
    ];
    await _shot(tester, '19a_delivery_status_en', deliveryChat(enTexts));
    await _shot(tester, '19b_delivery_status_tr', deliveryChat(trTexts), locale: const Locale('tr'));
    await _shot(tester, '19c_delivery_status_group_en', deliveryChat(enTexts, group: true));

    Future<void> next(WidgetTester t, int n) async {
      for (var i = 0; i < n; i++) {
        await t.tap(find.byKey(const Key('onboarding_next')));
        await t.pumpAndSettle();
      }
    }
    OnboardingScreen ob() => OnboardingScreen(onAccepted: () {}, openUrl: (_) async => true);
    await _shot(tester, '20_onboarding_1', ob());
    await _shot(tester, '21_onboarding_2', ob(), before: (t) => next(t, 1));
    await _shot(tester, '22_onboarding_3', ob(), before: (t) => next(t, 2));
    await _shot(tester, '23_onboarding_3_agreed', ob(), before: (t) async {
      await next(t, 2);
      await t.tap(find.byKey(const Key('onboarding_agree_checkbox')));
    });
    await _shot(tester, '24_onboarding_2_tr', ob(), locale: const Locale('tr'), before: (t) => next(t, 1));

    // ── Play UGC — bildir / engelle / odadan çıkar ──
    ModerationFlow flow({bool owner = true}) => ModerationFlow(
          isOwner: owner,
          roomId: 'room-42',
          labelFor: (id) => 'Member ${id.substring(2, 6)}',
          isBlocked: (_) => false,
          composeEmail: (_) async => true,
          onBlock: (_) async => true,
          onRemove: (_) async => true,
        );
    const groupMsgs = [
      ChatMessage('Welcome everyone, agenda is in the doc.', true, ts: 1700000000000),
      ChatMessage('Cheap followers here: spam.example/x', false,
          ts: 1700000060000, senderLabel: 'Member 3f2a', senderId: 'm_3f2a91'),
      ChatMessage('Clause 4 has the revised price.', false,
          ts: 1700000120000, senderLabel: 'Member 8c1d', senderId: 'm_8c1d07'),
      ChatMessage('Click it now or lose access!!', false,
          ts: 1700000180000, senderLabel: 'Member 3f2a', senderId: 'm_3f2a91'),
    ];
    Widget modChat({bool owner = true, int blocked = 0, List<ChatMessage> msgs = groupMsgs}) =>
        ZeroTraceChatScreen(
          messages: msgs,
          trustStatus: TrustStatus.verified,
          onSend: (_) {},
          onOpenSafetyNumber: () {},
          onSenderActions: flow(owner: owner).open,
          blockedCount: blocked,
        );
    Future<void> press(WidgetTester t) async {
      await t.longPress(find.text('Click it now or lose access!!'));
      await t.pumpAndSettle();
    }
    Future<void> tapKey(WidgetTester t, String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
      await t.pumpAndSettle();
    }

    await _shot(tester, '30_member_actions_owner', modChat(), before: press);
    await _shot(tester, '31_member_actions_guest', modChat(owner: false), before: press);
    await _shot(tester, '32_report_sheet', modChat(), before: (t) async {
      await press(t);
      await tapKey(t, 'member_action_report');
      await tapKey(t, 'report_reason_spam_or_scam');
    });
    await _shot(tester, '33_report_sheet_no_reason', modChat(), before: (t) async {
      await press(t);
      await tapKey(t, 'member_action_report');
    });
    await _shot(tester, '34_block_confirm', modChat(), before: (t) async {
      await press(t);
      await tapKey(t, 'member_action_block');
    });
    await _shot(tester, '35_remove_confirm', modChat(), before: (t) async {
      await press(t);
      await tapKey(t, 'member_action_remove');
    });
    await _shot(tester, '36_chat_blocked_notice', modChat(blocked: 1, msgs: groupMsgs.sublist(0, 3)));
    await _shot(tester, '37_report_sheet_tr', modChat(), locale: const Locale('tr'), before: (t) async {
      await press(t);
      await tapKey(t, 'member_action_report');
      await tapKey(t, 'report_reason_child_safety');
    });
    await _shot(tester, '38_member_actions_tr', modChat(), locale: const Locale('tr'), before: press);
    await _shot(tester, '39_chat_overflow_menu', modChat(), before: (t) async {
      await tapKey(t, 'chat_overflow_menu');
    });

    // ── Ship-readiness: çıkış onayları + kimlik hatası + oda oluşturma ağ hatası ──
    Widget dialogOn(Widget d) => Scaffold(backgroundColor: Colors.black54, body: Center(child: d));
    await _shot(tester, '40_leave_owner', dialogOn(const LeaveRoomDialog(kind: LeaveKind.ownerClose)));
    await _shot(tester, '41_leave_guest', dialogOn(const LeaveRoomDialog(kind: LeaveKind.guestLeave)));
    await _shot(tester, '42_leave_waiting_tr', dialogOn(const LeaveRoomDialog(kind: LeaveKind.guestWaiting)),
        locale: const Locale('tr'));
    await _shot(tester, '43_identity_error', IdentityErrorScreen(onRetry: () {}, onReset: () {}));
    await _shot(tester, '44_identity_error_tr', IdentityErrorScreen(onRetry: () {}, onReset: () {}, resetFailed: true),
        locale: const Locale('tr'));
    await _shot(tester, '45_identity_reset_dialog', dialogOn(const IdentityResetDialog()));
    await _shot(tester, '46_identity_reset_dialog_tr', dialogOn(const IdentityResetDialog()),
        locale: const Locale('tr'));
    await _shot(tester, '47_create_room_offline',
        CreateRoomScreen(api: _OfflineApi(), ownerPublicKey: () async => 'pk'),
        before: (t) => tapKey(t, 'create_button'));

    // ── Faz 2–4: izin gerekçeleri, lobide bildirim kartı, Ayarlar ──
    Widget sheetOn(Widget s) => Scaffold(
        backgroundColor: Colors.black54,
        body: Align(alignment: Alignment.bottomCenter, child: s));
    await _shot(tester, '50_perm_voice', sheetOn(const PermissionRationaleSheet(video: false)));
    await _shot(tester, '51_perm_video_tr', sheetOn(const PermissionRationaleSheet(video: true)),
        locale: const Locale('tr'));
    await _shot(tester, '52_perm_settings', sheetOn(const PermissionSettingsSheet(video: true)));
    await _shot(tester, '53_perm_settings_tr', sheetOn(const PermissionSettingsSheet(video: false)),
        locale: const Locale('tr'));
    await _shot(tester, '54_lobby_notify_guest', WaitingLobby(
        isOwner: false, statusLabel: "Waiting for the room owner's approval…", onExit: () {},
        showNotificationPrompt: true, onAllowNotifications: () {}, onDismissNotifications: () {}));
    // Lobide sonsuz dönen gösterge var (pumpAndSettle bitmez) → kaydırmadan, misafir TR.
    await _shot(tester, '55_lobby_notify_guest_tr', WaitingLobby(
        isOwner: false, statusLabel: 'Oda sahibinin onayı bekleniyor…', onExit: () {},
        showNotificationPrompt: true, onAllowNotifications: () {}, onDismissNotifications: () {}),
        locale: const Locale('tr'));
    SettingsScreen settings({bool diagOn = false}) => SettingsScreen(
          diagnostics: DiagnosticsReporter(preference: InMemoryDiagnosticsPreference(), transport: null)
            ..setEnabled(diagOn),
          openUrl: (_) async => true,
          composeEmail: (_) async => true,
          review: _NoReview(),
        );
    await _shot(tester, '56_settings_en', settings());
    await _shot(tester, '57_settings_tr', settings(diagOn: true), locale: const Locale('tr'));
    await _shot(tester, '58_settings_en_bottom', settings(), before: (t) async {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -800));
    });
  });
}

class _NoReview implements ReviewPrompter {
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<void> requestReview() async {}
  @override
  Future<bool> openStoreListing() async => true;
}

/// Oda oluşturma çağrısı ağ hatasıyla düşer (çevrimdışı görünümü için).
class _OfflineApi extends MockTokenGateApi {
  @override
  Future<CreateRoomResult> createRoom({
    required String mode,
    required String ownerPublicKey,
    required int maxMembers,
  }) async =>
      throw ApiException(0, 'network');
}
