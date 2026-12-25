import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/notify/local_notifier.dart';
import 'package:tokengate_mobile/core/notify/notification_prompt.dart';
import 'package:tokengate_mobile/core/permissions/app_permissions.dart';
import 'package:tokengate_mobile/core/review/review_policy.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

import 'call_permission_flow_test.dart' show FakePermissions;
import 'review_policy_test.dart' show FakeReviewPrompter;

// Faz 2–4 ship-readiness: oturum ekranına bağlanan küçük davranışlar
// (bildirim kartı, kapat düğmesinin güvenli alanı, ...).

class _FakeSession extends SessionController {
  _FakeSession(SelfKeys self, this.fakePhase, {required super.role})
      : super(
          api: MockTokenGateApi(),
          self: self,
          socketFactory: () => throw StateError('soket yok'),
        );

  SessionPhase fakePhase;
  List<WaitingCandidate> fakeCandidates = const [];
  List<ChatMessage> fakeMessages = const [];
  String? fakeError;
  final sent = <String>[];

  @override
  List<ChatMessage> get messages => fakeMessages;

  @override
  String? get errorCode => fakeError;

  @override
  SessionPhase get phase => fakePhase;

  @override
  List<WaitingCandidate> get pendingCandidates => fakeCandidates;

  @override
  Future<bool> sendText(String text) async {
    sent.add(text);
    return true;
  }

  @override
  Future<bool> approveCandidate(String candidateId) async => true;

  @override
  Future<bool> rejectCandidate(String candidateId) async => true;

  void setPhase(SessionPhase p) {
    fakePhase = p;
    notifyListeners();
  }
}

class _NoopNotifier extends LocalNotifier {
  @override
  Future<void> init() async {}
  @override
  Future<void> temizle() async {}
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late SelfKeys self;
  setUpAll(() async => self = await SelfKeys.generate());

  setUp(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in const [
      MethodChannel('tokengate/capture_guard'),
      MethodChannel('tokengate/keepalive'),
    ]) {
      m.setMockMethodCallHandler(ch, (call) async => call.method == 'enableSecure' ? true : null);
    }
  });

  Future<void> pumpSession(
    WidgetTester tester,
    _FakeSession c, {
    bool isOwner = false,
    PermissionGateway? permissions,
    NotificationPromptPolicy? prompt,
    ReviewPolicy? review,
  }) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: SessionFlowScreen(
        controller: c,
        isOwner: isOwner,
        shareToken: isOwner ? 'tg_TOKEN' : null,
        notifier: _NoopNotifier(),
        permissions: permissions ?? FakePermissions({}),
        notificationPrompt: prompt,
        reviewPolicy: review,
      ),
    ));
    await _settle(tester);
  }

  group('2.7 kapat/çık düğmesi güvenli alanda', () {
    for (final owner in [true, false]) {
      testWidgets('${owner ? 'owner "Odayı kapat"' : 'misafir "Odadan çık"'} hareket çubuğunun ÜSTÜNDE',
          (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.0;
        // 3 düğmeli/hareket çubuğu: alt sistem inseti 48dp.
        tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 96);
        tester.view.padding = const FakeViewPadding(top: 48, bottom: 96);
        addTearDown(tester.view.reset);

        await pumpSession(tester,
            _FakeSession(self, SessionPhase.active, role: owner ? 'owner' : 'participant'),
            isOwner: owner);
        final button = find.byKey(Key(owner ? 'close_room_button' : 'leave_room_button'));
        expect(button, findsOneWidget);
        final rect = tester.getRect(button);
        final screenH = tester.view.physicalSize.height / tester.view.devicePixelRatio;
        final insetBottom = tester.view.viewPadding.bottom / tester.view.devicePixelRatio;
        expect(rect.bottom, lessThanOrEqualTo(screenH - insetBottom),
            reason: 'düğme sistem hareket çubuğunun altına giriyor');
        // Sohbet yazma alanı ayrıca alt inset almaz (düğme zaten araya giriyor).
        final composer = find.byType(TextField);
        expect(tester.getRect(composer).bottom, lessThan(rect.top));
      });
    }
  });

  group('4.15 değerlendirme isteği', () {
    ChatMessage m(int i) =>
        ChatMessage(senderId: 'm_x', text: 't$i', mine: i.isEven, ts: 1700000000000 + i);

    Future<(FakeReviewPrompter, _FakeSession)> runRoom(WidgetTester tester,
        {required int messages, required String reason}) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final prompter = FakeReviewPrompter();
      final store = InMemoryReviewStateStore();
      await store.writeCompletedSessions(4); // ilk oturum değil
      final c = _FakeSession(self, SessionPhase.active, role: 'participant');
      await pumpSession(tester, c, review: ReviewPolicy(prompter: prompter, store: store));
      c
        ..fakeMessages = [for (var i = 0; i < messages; i++) m(i)]
        ..setPhase(SessionPhase.active);
      await _settle(tester);
      expect(prompter.requests, 0, reason: 'aktif odada ASLA sorulmaz');
      // Oda kapanınca mesajlar silinse bile görülen en yüksek sayı esas alınır.
      c
        ..fakeMessages = const []
        ..fakeError = reason
        ..setPhase(SessionPhase.closed);
      await _settle(tester);
      return (prompter, c);
    }

    testWidgets('normal kapanış + 3 mesaj → özet ekranında bir kez sorulur', (tester) async {
      final (prompter, c) = await runRoom(tester, messages: 3, reason: 'ended');
      expect(prompter.requests, 1);
      c.setPhase(SessionPhase.closed);
      await _settle(tester);
      expect(prompter.requests, 1, reason: 'aynı oda için ikinci kez sorulmaz');
    });

    testWidgets('2 mesaj → sorulmaz', (tester) async {
      final (prompter, _) = await runRoom(tester, messages: 2, reason: 'ended');
      expect(prompter.requests, 0);
    });

    testWidgets('normal olmayan kapanış (wiped) → sorulmaz', (tester) async {
      final (prompter, _) = await runRoom(tester, messages: 9, reason: 'wiped');
      expect(prompter.requests, 0);
    });
  });

  group('4.13 haptik', () {
    late List<String> haptics;
    setUp(() {
      haptics = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments as String);
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    testWidgets('mesaj gönderilince hafif titreşim (lightImpact)', (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'participant');
      await pumpSession(tester, c);
      await tester.enterText(find.byKey(const Key('composer_field')), 'merhaba');
      await tester.tap(find.byKey(const Key('send_button')));
      await _settle(tester);
      expect(c.sent, ['merhaba']);
      expect(haptics, contains('HapticFeedbackType.lightImpact'));
    });

    testWidgets('onay / ret → selectionClick', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final c = _FakeSession(self, SessionPhase.active, role: 'owner')
        ..fakeCandidates = [WaitingCandidate('cand1', self.identityPub)];
      await pumpSession(tester, c, isOwner: true);
      await tester.tap(find.byKey(const Key('approval_approve_inline')));
      await _settle(tester);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      await tester.tap(find.byKey(const Key('approval_reject_inline')));
      await _settle(tester);
      expect(haptics, ['HapticFeedbackType.selectionClick', 'HapticFeedbackType.selectionClick']);
    });
  });

  group('2.6 bildirim kartı', () {
    testWidgets('izin sorulabilir → lobide kart; "İzin ver" sistem sorusunu açar, kart kalkar',
        (tester) async {
      final p = FakePermissions({AppPermission.notifications: PermissionState.denied});
      final prompt =
          NotificationPromptPolicy(permissions: p, store: InMemoryNotificationPromptStore());
      await pumpSession(tester, _FakeSession(self, SessionPhase.waiting, role: 'participant'),
          permissions: p, prompt: prompt);
      expect(find.byKey(const Key('notify_prompt_card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notify_prompt_allow')));
      await _settle(tester);
      expect(p.requested, [AppPermission.notifications]);
      expect(find.byKey(const Key('notify_prompt_card')), findsNothing);
    });

    testWidgets('"Şimdi değil" → kart kalkar ve ertelenir (istek YOK)', (tester) async {
      final p = FakePermissions({AppPermission.notifications: PermissionState.denied});
      final store = InMemoryNotificationPromptStore();
      final prompt = NotificationPromptPolicy(permissions: p, store: store);
      await pumpSession(tester, _FakeSession(self, SessionPhase.waiting, role: 'owner'),
          isOwner: true, permissions: p, prompt: prompt);
      await tester.ensureVisible(find.byKey(const Key('notify_prompt_not_now')));
      await tester.tap(find.byKey(const Key('notify_prompt_not_now')));
      await _settle(tester);
      expect(find.byKey(const Key('notify_prompt_card')), findsNothing);
      expect(p.requested, isEmpty);
      expect(await store.readSnoozedUntilMs(), isNotNull);
    });

    testWidgets('izin zaten varsa kart yok', (tester) async {
      final p = FakePermissions({});
      await pumpSession(tester, _FakeSession(self, SessionPhase.waiting, role: 'participant'),
          permissions: p,
          prompt: NotificationPromptPolicy(
              permissions: p, store: InMemoryNotificationPromptStore()));
      expect(find.byKey(const Key('notify_prompt_card')), findsNothing);
    });
  });
}
