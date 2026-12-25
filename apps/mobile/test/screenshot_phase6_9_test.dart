@Tags(['screenshot'])
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_visual_screen.dart';
import 'package:tokengate_mobile/features/dev/error_states_visual_screen.dart';
import 'package:tokengate_mobile/features/dev/visual_kit.dart';
import 'package:tokengate_mobile/features/media/view_once_media_visual_screen.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary_visual_screen.dart';
import 'package:tokengate_mobile/features/rooms/join_room_visual_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby_visual_screen.dart';
import 'package:tokengate_mobile/features/security/safety_number_visual_screen.dart';
import 'support/test_fonts.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Faz 6.9 — Android pilot screenshot pack. Gerçek Flutter render; emülatör GEREKMEZ.
// raw → docs/screenshots/phase6_9_android_pilot/raw/
// framed → docs/screenshots/phase6_9_android_pilot/framed/
const _rawDir = '../../docs/screenshots/phase6_9_android_pilot/raw';
const _framedDir = '../../docs/screenshots/phase6_9_android_pilot/framed';


Future<void> _writePng(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(path.substring(0, path.lastIndexOf('/')));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _captureRaw(WidgetTester tester, Widget screen, String file) async {
  final key = GlobalKey();
  tester.view.physicalSize = const Size(900, 1950);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), debugShowCheckedModeBanner: false, theme: Tg.theme(), home: screen),
  ));
  await tester.pump(const Duration(milliseconds: 400));
  await _writePng(tester, key, '$_rawDir/$file');
}

Future<void> _captureFramed(WidgetTester tester, Widget screen, String file) async {
  final key = GlobalKey();
  tester.view.physicalSize = const Size(1040, 2160);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      debugShowCheckedModeBanner: false,
      theme: Tg.theme(),
      home: _AndroidFrame(child: screen),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 400));
  await _writePng(tester, key, '$_framedDir/$file');
}

void main() {
  setUpAll(loadAppFonts);

  const screens = <(String, Widget)>[
    ('01_join_room_pilot.png', JoinRoomVisualScreen()),
    ('02_waiting_lobby_pilot.png', WaitingLobbyVisualScreen()),
    ('03_chat_pilot.png', ZeroTraceChatVisualScreen()),
    ('04_view_once_pilot.png', ViewOnceMediaVisualScreen()),
    ('05_safety_pilot.png', SafetyNumberVisualScreen()),
    ('06_wipe_summary_pilot.png', WipeSummaryVisualScreen()),
    ('07_error_states_pilot.png', ErrorStatesVisualScreen()),
  ];

  for (final (file, widget) in screens) {
    testWidgets('raw $file', (t) => _captureRaw(t, widget, file));
    testWidgets('framed $file', (t) => _captureFramed(t, widget, file));
  }
}

/// Android pilot sunum çerçevesi (Material status bar + gesture bar). Gerçek cihaz mockup'ı DEĞİL.
class _AndroidFrame extends StatelessWidget {
  const _AndroidFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF05070A),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(22),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: const Color(0xFF2A323D), width: 8),
          boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 20))],
        ),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: SizedBox(
            width: 390,
            child: AspectRatio(
              aspectRatio: 390 / 844,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: MediaQuery(
                      data: const MediaQueryData(
                        size: Size(390, 844),
                        padding: EdgeInsets.only(top: 30, bottom: 18),
                      ),
                      child: child,
                    ),
                  ),
                  // Android status bar (saat + sistem ikonları)
                  const Positioned(
                    top: 0, left: 0, right: 0, height: 30,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      child: DefaultTextStyle(
                        style: TextStyle(fontFamily: 'Roboto', color: Tg.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('21:09'),
                            Row(children: [
                              Icon(Icons.signal_cellular_alt_rounded, size: 14, color: Tg.textPrimary),
                              SizedBox(width: 6),
                              Icon(Icons.wifi_rounded, size: 14, color: Tg.textPrimary),
                              SizedBox(width: 6),
                              Icon(Icons.battery_full_rounded, size: 14, color: Tg.textPrimary),
                            ]),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Android gesture/navigation bar
                  Positioned(
                    bottom: 7, left: 0, right: 0,
                    child: Center(
                      child: Container(
                        width: 120, height: 4,
                        decoration: BoxDecoration(color: Tg.textMuted.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
