@Tags(['screenshot'])
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';
import 'package:tokengate_mobile/features/rooms/create_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/join_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/features/security/safety_number_screen.dart';
import 'support/test_fonts.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Faz 6.11B — GERÇEK AKIŞ ekranlarının (UX fix sonrası) screenshot pack'i. Gerçek Flutter render.
// FLAG_SECURE ekranlar (lobby/chat/safety) cihazda screencap=0 byte verir; buradan gerçek görüntü alınır.
const _outDir = '../../docs/screenshots/phase6_11b_ux_mechanics';


Future<void> _capture(WidgetTester tester, Widget screen, String file) async {
  final key = GlobalKey();
  tester.view.physicalSize = const Size(900, 1950);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1565C0), useMaterial3: true),
      home: screen,
    ),
  ));
  await tester.pump(const Duration(milliseconds: 350));
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('$_outDir/$file').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// Etkileşim sonrası state'i yakalar (ör. validation hata mesajı).
Future<void> _captureInteractive(
  WidgetTester tester,
  Widget screen,
  String file,
  Future<void> Function(WidgetTester) interact,
) async {
  final key = GlobalKey();
  tester.view.physicalSize = const Size(900, 1950);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1565C0), useMaterial3: true),
      home: screen,
    ),
  ));
  await tester.pump(const Duration(milliseconds: 200));
  await interact(tester);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('$_outDir/$file').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

const _sampleToken = 'tg_46d237e2d1df9ad08615a9d786b88ea7b61c92d8a37606134ff81dd61640dd7c';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('02 create room', (t) async {
    await _capture(
      t,
      CreateRoomScreen(api: MockTokenGateApi(), ownerPublicKey: () async => 'pk'),
      '02_create_room.png',
    );
  });

  testWidgets('03 token created (owner lobby)', (t) async {
    await _capture(
      t,
      WaitingLobby(
          isOwner: true,
          shareToken: _sampleToken,
          statusLabel: 'Misafir bekleniyor…',
          onExit: () {}),
      '03_token_created.png',
    );
  });

  testWidgets('04 join empty validation', (t) async {
    await _captureInteractive(t, JoinRoomScreen(onJoin: (_) {}), '04_join_room_empty_validation.png',
        (t) async {
      await t.tap(find.byKey(const Key('join_button'))); // boş → "Token boş olamaz"
      await t.pump();
    });
  });

  testWidgets('05 join invalid token', (t) async {
    await _captureInteractive(t, JoinRoomScreen(onJoin: (_) {}), '05_join_room_invalid_token.png',
        (t) async {
      await t.enterText(find.byKey(const Key('token_field')), 'abc123');
      await t.tap(find.byKey(const Key('join_button'))); // → "Token “tg_” ile başlamalı"
      await t.pump();
    });
  });

  testWidgets('06 waiting lobby owner', (t) async {
    await _capture(
      t,
      WaitingLobby(
          isOwner: true,
          shareToken: _sampleToken,
          statusLabel: 'Misafir bekleniyor…',
          onExit: () {}),
      '06_waiting_lobby_owner.png',
    );
  });

  testWidgets('07 waiting lobby guest', (t) async {
    await _capture(
      t,
      WaitingLobby(isOwner: false, statusLabel: 'Owner onayı bekleniyor…', onExit: () {}),
      '07_waiting_lobby_guest.png',
    );
  });

  testWidgets('08 chat empty', (t) async {
    await _capture(
      t,
      ZeroTraceChatScreen(
          messages: const [],
          trustStatus: TrustStatus.unverified,
          onSend: (_) {},
          onOpenSafetyNumber: () {}),
      '08_chat_empty.png',
    );
  });

  testWidgets('10 chat message state', (t) async {
    await _capture(
      t,
      ZeroTraceChatScreen(
        messages: const [
          ChatMessage('Merhaba, teklif detaylarını paylaşıyorum.', false),
          ChatMessage('Tamam, güvenli bağlantı aktif.', true),
        ],
        trustStatus: TrustStatus.verified,
        onSend: (_) {},
        onOpenSafetyNumber: () {},
      ),
      '10_chat_message_state.png',
    );
  });

  testWidgets('11 safety number', (t) async {
    await _capture(
      t,
      SafetyNumberScreen(
          safetyNumber: '48291 05837 16204 93857 20481 65039 71824 40628 15937 82640 51093 76284',
          onMarkVerified: () {}),
      '11_safety_number.png',
    );
  });

  testWidgets('13 wipe summary', (t) async {
    await _capture(t, WipeSummaryScreen(reason: 'ended', onHome: () {}), '13_wipe_summary.png');
  });

  testWidgets('14 error state (invalid token)', (t) async {
    await _capture(
      t,
      SessionErrorScreen(code: 'invalid_token', onHome: () {}),
      '14_error_states.png',
    );
  });
}
