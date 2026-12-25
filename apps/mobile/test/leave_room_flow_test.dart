import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/notify/local_notifier.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Oturum ekranından çıkış TEK onay akışından geçer: sistem geri tuşu, AppBar geri/kapat
// ve görünür "Odadan çık"/"Odayı kapat" düğmeleri. Owner için çıkmak = odayı herkes için
// kapatmak (sunucu davranışı). Ağ yoksa bile yerel çıkış HER ZAMAN olur.

/// Fazı ve çıkış sonuçlarını test belirler; ağ/soket yok.
class _FakeSession extends SessionController {
  _FakeSession(
    SelfKeys self,
    this.fakePhase, {
    required super.role,
    this.leaveResult = LeaveOutcome.left,
    this.closeResult = true,
  }) : super(
          api: MockTokenGateApi(),
          self: self,
          socketFactory: () => throw StateError('soket yok'),
        );

  SessionPhase fakePhase;
  LeaveOutcome leaveResult;
  bool closeResult;
  int leaveCalls = 0;
  int closeCalls = 0;

  @override
  SessionPhase get phase => fakePhase;

  @override
  Future<LeaveOutcome> requestLeave() async {
    leaveCalls++;
    return leaveResult;
  }

  @override
  Future<bool> requestClose() async {
    closeCalls++;
    return closeResult;
  }
}

/// Bildirim eklentisi testte yok → no-op.
class _NoopNotifier extends LocalNotifier {
  @override
  Future<void> init() async {}
  @override
  Future<void> temizle() async {}
}

final _en = lookupAppLocalizations(const Locale('en'));

/// Lobide sonsuz dönen gösterge var → pumpAndSettle bitmez; sınırlı sayıda kare ilerlet.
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

  /// Ana ekran + "aç" düğmesi → SessionFlowScreen push'lanır.
  Future<void> openSession(WidgetTester tester, _FakeSession c, {bool isOwner = false}) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SessionFlowScreen(
                  controller: c,
                  isOwner: isOwner,
                  shareToken: isOwner ? 'tg_TOKEN' : null,
                  notifier: _NoopNotifier(),
                ),
              )),
              child: const Text('home'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('open')));
    await _settle(tester);
    expect(find.byType(SessionFlowScreen), findsOneWidget);
  }

  /// Sistem geri tuşunun yaptığı: en üstteki rotaya maybePop.
  Future<void> systemBack(WidgetTester tester) async {
    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await _settle(tester);
  }

  group('misafir — aktif sohbet', () {
    testWidgets('geri tuşu onay sorar; "Kal" ekranda bırakır', (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'participant');
      await openSession(tester, c);
      await systemBack(tester);

      expect(find.byKey(const Key('leave_dialog')), findsOneWidget);
      expect(find.text(_en.leaveGuestTitle), findsOneWidget);
      await tester.tap(find.byKey(const Key('leave_dialog_stay')));
      await _settle(tester);

      expect(find.byType(SessionFlowScreen), findsOneWidget);
      expect(c.leaveCalls, 0);
    });

    testWidgets('onay → requestLeave çağrılır ve ekran kapanır', (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'participant');
      await openSession(tester, c);
      await systemBack(tester);
      await tester.tap(find.byKey(const Key('leave_dialog_confirm')));
      await _settle(tester);

      expect(c.leaveCalls, 1);
      expect(find.byType(SessionFlowScreen), findsNothing);
      expect(find.text(_en.leaveOfflineGuest), findsNothing,
          reason: 'sunucu onayladıysa çevrimdışı uyarısı gösterilmez');
    });

    testWidgets('sohbette görünür "Odadan çık" düğmesi aynı onay akışını açar', (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'participant');
      await openSession(tester, c);
      expect(find.byKey(const Key('close_room_button')), findsNothing);
      await tester.tap(find.byKey(const Key('leave_room_button')));
      await _settle(tester);
      expect(find.byKey(const Key('leave_dialog')), findsOneWidget);
    });

    testWidgets('AppBar geri oku da onaydan geçer (doğrudan pop YOK)', (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'participant');
      await openSession(tester, c);
      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      expect(find.byKey(const Key('leave_dialog')), findsOneWidget);
      expect(find.byType(SessionFlowScreen), findsOneWidget);
    });

    testWidgets('çevrimdışı: yine de çıkılır + önceki ekranda dürüst uyarı', (tester) async {
      final c = _FakeSession(self, SessionPhase.active,
          role: 'participant', leaveResult: LeaveOutcome.notConfirmed);
      await openSession(tester, c);
      await tester.tap(find.byKey(const Key('leave_room_button')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('leave_dialog_confirm')));
      await _settle(tester);

      expect(find.byType(SessionFlowScreen), findsNothing);
      expect(find.text(_en.leaveOfflineGuest), findsOneWidget);
    });
  });

  group('owner', () {
    testWidgets('sohbette geri → "kapat ve çık" onayı; onay → requestClose + pop',
        (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'owner');
      await openSession(tester, c, isOwner: true);
      expect(find.byKey(const Key('leave_room_button')), findsNothing);
      expect(find.byKey(const Key('close_room_button')), findsOneWidget);

      await systemBack(tester);
      expect(find.text(_en.leaveOwnerTitle), findsOneWidget);
      expect(find.text(_en.leaveOwnerBody), findsOneWidget);
      await tester.tap(find.byKey(const Key('leave_dialog_confirm')));
      await _settle(tester);

      expect(c.closeCalls, 1);
      expect(find.byType(SessionFlowScreen), findsNothing);
    });

    testWidgets('owner çevrimdışı kapatamazsa da çıkar + oda açık kalabilir uyarısı',
        (tester) async {
      final c = _FakeSession(self, SessionPhase.active, role: 'owner', closeResult: false);
      await openSession(tester, c, isOwner: true);
      await systemBack(tester);
      await tester.tap(find.byKey(const Key('leave_dialog_confirm')));
      await _settle(tester);

      expect(find.byType(SessionFlowScreen), findsNothing);
      expect(find.text(_en.leaveOfflineOwner), findsOneWidget);
    });

    testWidgets('owner lobide: kapat (X) düğmesi aynı onayı açar; Kal → kalır',
        (tester) async {
      final c = _FakeSession(self, SessionPhase.connecting, role: 'owner');
      await openSession(tester, c, isOwner: true);
      await tester.tap(find.byKey(const Key('lobby_exit')));
      await _settle(tester);
      expect(find.text(_en.leaveOwnerTitle), findsOneWidget);
      await tester.tap(find.byKey(const Key('leave_dialog_stay')));
      await _settle(tester);
      expect(find.byType(SessionFlowScreen), findsOneWidget);
      expect(c.closeCalls, 0);
    });
  });

  group('misafir — onay bekliyor', () {
    testWidgets('geri tuşu "beklemeyi bırak" onayı sorar; onay → çıkış, uyarı YOK',
        (tester) async {
      final c = _FakeSession(self, SessionPhase.waiting,
          role: 'participant', leaveResult: LeaveOutcome.notMember);
      await openSession(tester, c);
      await systemBack(tester);
      expect(find.text(_en.leaveWaitingTitle), findsOneWidget);
      await tester.tap(find.byKey(const Key('leave_dialog_confirm')));
      await _settle(tester);

      expect(c.leaveCalls, 1);
      expect(find.byType(SessionFlowScreen), findsNothing);
      expect(find.text(_en.leaveOfflineGuest), findsNothing);
    });

    testWidgets('lobideki "Vazgeç" düğmesi de onaydan geçer', (tester) async {
      final c = _FakeSession(self, SessionPhase.waiting, role: 'participant');
      await openSession(tester, c);
      await tester.tap(find.byKey(const Key('lobby_cancel')));
      await _settle(tester);
      expect(find.byKey(const Key('leave_dialog')), findsOneWidget);
    });
  });

  testWidgets('oda kapanmışsa (closed) geri tuşu onaysız çıkar', (tester) async {
    final c = _FakeSession(self, SessionPhase.closed, role: 'participant');
    await openSession(tester, c);
    await systemBack(tester);
    expect(find.byKey(const Key('leave_dialog')), findsNothing);
    expect(find.byType(SessionFlowScreen), findsNothing);
    expect(c.leaveCalls, 0);
  });
}
