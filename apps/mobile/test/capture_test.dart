import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/security/capture_guard.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

const _channel = MethodChannel('tokengate/capture_guard');

void main() {
  group('SecureMediaViewer state machine', () {
    test('ilk açılış viewing, ikinci açılış FAIL (view-once)', () {
      final c = SecureMediaViewerController(10000);
      expect(c.open(1000), isTrue);
      expect(c.state, SecureViewerState.viewing);
      expect(c.open(2000), isFalse);
    });

    test('TTL geçmiş → açılış FAIL + expired', () {
      final c = SecureMediaViewerController(1000);
      expect(c.open(2000), isFalse);
      expect(c.state, SecureViewerState.expired);
      expect(c.isBlocked, isTrue);
    });

    test('capture event → captured (black), isBlocked', () {
      final c = SecureMediaViewerController(10000);
      c.open(100);
      c.onCaptureEvent();
      expect(c.state, SecureViewerState.captured);
      expect(c.isBlocked, isTrue);
    });

    test('app background → captured (black/locked)', () {
      final c = SecureMediaViewerController(10000);
      c.open(100);
      c.onBackground();
      expect(c.state, SecureViewerState.captured);
    });

    test('consume → consumed', () {
      final c = SecureMediaViewerController(10000);
      c.open(100);
      c.consume();
      expect(c.state, SecureViewerState.consumed);
    });
  });

  group('CaptureGuard dürüst-rapor (Invariant #8)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    test('Android bool true → secured=true', () async {
      messenger.setMockMethodCallHandler(_channel, (c) async => true);
      final res = await CaptureGuard().enableSecure();
      expect(res.secured, isTrue);
    });

    test('iOS map {secured:false} → secured=false (sessiz başarı YOK)', () async {
      messenger.setMockMethodCallHandler(
        _channel,
        (c) async => {'secured': false, 'reason': 'ios_no_flag_secure'},
      );
      final guard = CaptureGuard();
      final res = await guard.enableSecure();
      expect(res.secured, isFalse);
      expect(res.reason, 'ios_no_flag_secure');
      expect(guard.isSecureSupported, isFalse);
    });

    test('plugin yok (MissingPlugin) → secured=false (unavailable)', () async {
      // Handler kayıtlı değil → invokeMethod MissingPluginException atar.
      final guard = CaptureGuard();
      final res = await guard.enableSecure();
      expect(res.secured, isFalse);
    });
  });

  group('CaptureGuard.registerHandlers (native → Dart yönlendirme)', () {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();

    test('captureStateChanged/appBackgrounded/screenshotDetected callback\'leri tetikler',
        () async {
      final guard = CaptureGuard();
      var screenshot = 0, capture = 0, background = 0;
      guard.registerHandlers(
        onScreenshot: () => screenshot++,
        onCaptureEvent: () => capture++,
        onBackground: () => background++,
      );

      Future<void> dispatch(String method) async {
        await binding.defaultBinaryMessenger.handlePlatformMessage(
          _channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
          (_) {},
        );
      }

      await dispatch('screenshotDetected');
      await dispatch('captureStateChanged');
      await dispatch('appBackgrounded');
      expect(screenshot, 1);
      expect(capture, 1);
      expect(background, 1);
      guard.clearHandlers();
    });
  });

  group('SecureScreen route-aware FLAG_SECURE', () {
    final calls = <String>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (c) async {
        calls.add(c.method);
        return true;
      });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null);
    });

    testWidgets('chat ekranına girince enableSecure; çıkınca disableSecure', (tester) async {
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: SecureScreen(
          child: ZeroTraceChatScreen(
            messages: const [],
            trustStatus: TrustStatus.unverified,
            onSend: (_) {},
            onOpenSafetyNumber: () {},
          ),
        ),
      ));
      await tester.pump();
      expect(calls, contains('enableSecure'));

      // Ekrandan çık → SecureScreen dispose → disableSecure.
      await tester.pumpWidget(const MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: Locale('tr'), home: SizedBox.shrink()));
      await tester.pump();
      expect(calls, contains('disableSecure'));
    });
  });
}
