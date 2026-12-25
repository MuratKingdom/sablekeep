@Tags(['screenshot'])
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/features/rooms/create_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/ui/visual_kit.dart';
import 'support/test_fonts.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Faz 6.15(+b) — süreli bağlantılar + davet QR screenshot pack'i (gerçek render).
const _outDir = '../../docs/screenshots/phase6_15_timed_links';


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
      theme: Tg.theme(),
      home: screen,
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('$_outDir/$file').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  // Countdown timer'ları sarkmasın.
  await tester.pumpWidget(const SizedBox());
}

const _tok =
    'tg_46d237e2d1df9ad08615a9d786b88ea7b61c92d8a37606134ff81dd61640dd7c';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('01 create room (kişi sayısı girişi)', (t) async {
    await _capture(
      t,
      CreateRoomScreen(api: MockTokenGateApi(), ownerPublicKey: () async => 'pk'),
      '01_create_room_capacity.png',
    );
  });

  testWidgets('02 owner lobby (QR + davet token)', (t) async {
    await _capture(
      t,
      WaitingLobby(
        isOwner: true,
        shareToken: _tok,
        shareQr: 'tokengate://join?t=$_tok',
        statusLabel: 'Misafir bekleniyor…',
        onExit: () {},
      ),
      '02_lobby_qr.png',
    );
  });

  testWidgets('03 chat (süreli mesaj)', (t) async {
    final base = DateTime(2026, 7, 6, 14, 24).millisecondsSinceEpoch;
    await _capture(
      t,
      ZeroTraceChatScreen(
        messages: [
          ChatMessage('bu mesaj 30 saniyede kaybolacak', false, ts: base),
        ],
        trustStatus: TrustStatus.unverified,
        onSend: (_) {},
        onOpenSafetyNumber: () {},
      ),
      '03_chat.png',
    );
  });
}
