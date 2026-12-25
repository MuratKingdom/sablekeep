import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:tokengate_mobile/core/orientation.dart';
import 'package:tokengate_mobile/core/webrtc/call_controller.dart' show CallState;
import 'package:tokengate_mobile/features/call/call_haptics.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// 4.13 — saat biçimi (yerel 12/24 saat), dikey yön kilidi, hafif haptik.
void main() {
  final dt = DateTime(2026, 10, 6, 13, 5);
  final msg = ChatMessage('hi', true, ts: dt.millisecondsSinceEpoch);

  Future<void> pumpBubble(WidgetTester tester, Locale locale, {required bool use24}) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: use24),
        child: child!,
      ),
      home: Scaffold(body: MessageBubble(msg)),
    ));
    await tester.pump();
  }

  testWidgets('EN 12 saat: "1:05 PM" (jm)', (tester) async {
    await pumpBubble(tester, const Locale('en'), use24: false);
    expect(find.text(DateFormat.jm('en').format(dt)), findsOneWidget);
    expect(find.text('13:05'), findsNothing);
  });

  testWidgets('cihaz 24 saat → Hm', (tester) async {
    await pumpBubble(tester, const Locale('en'), use24: true);
    expect(find.text('13:05'), findsOneWidget);
  });

  testWidgets('TR yerel biçimi 24 saat', (tester) async {
    await pumpBubble(tester, const Locale('tr'), use24: false);
    expect(find.text('13:05'), findsOneWidget);
  });

  test('dikey yön kilidi: yalnız portraitUp', () async {
    final calls = <MethodCall>[];
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await lockPortrait();
    final c = calls.singleWhere((c) => c.method == 'SystemChrome.setPreferredOrientations');
    expect(c.arguments, ['DeviceOrientation.portraitUp']);
  });

  test('çağrı BAĞLANINCA bir kez mediumImpact', () {
    var n = 0;
    final h = CallHaptics(onConnected: () => n++);
    for (final s in [
      CallState.ringing,
      CallState.connecting,
      CallState.active,
      CallState.active,
      CallState.ended,
      CallState.connecting,
      CallState.active,
    ]) {
      h.onState(s);
    }
    expect(n, 2);
  });
}
