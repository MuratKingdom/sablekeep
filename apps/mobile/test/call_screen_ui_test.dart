import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/security/capture_guard.dart';
import 'support/call_auth_fixture.dart';
import 'package:tokengate_mobile/core/webrtc/call_controller.dart';
import 'package:tokengate_mobile/core/webrtc/call_roster.dart';
import 'package:tokengate_mobile/core/webrtc/call_signaling.dart';
import 'package:tokengate_mobile/core/webrtc/rtc_engine.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';
import 'package:tokengate_mobile/features/call/call_screen.dart';
import 'package:tokengate_mobile/features/call/call_honesty_banner.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ÇOK KATILIMCILI ÇAĞRI EKRANI (Faz 6.21)
//
// Mesh mantığı `mesh_call_test.dart`'ta kanıtlandı; burada kanıtlanan şey EKRANIN
// o mantığı doğru gösterip göstermediği: peer BAŞINA döşeme, kapasite metninin
// SABİTTEN okunması ve oda/çağrı kapasite AYRIMI.
// ─────────────────────────────────────────────────────────────────────────────

/// Giden sinyalleri yutan, gelenleri elle besleyebildiğimiz sahte taşıma.
class _SessizWs implements WsTransport {
  final _ctrl = StreamController<String>.broadcast();

  @override
  Stream<String> get incoming => _ctrl.stream;

  @override
  void send(String frame) {
    final j = jsonDecode(frame) as Map<String, dynamic>;
    if (j['t'] == 'auth' && !_ctrl.isClosed) {
      _ctrl.add(jsonEncode(
          {'t': 'auth_ok', 'memberId': 'm_self', 'role': 'participant'}));
    }
  }

  /// Karşı taraftan gelen çağrı duyurusunu simüle eder (gerçek kablo biçimi).
  void peerInvite(String from, CallMediaKind media) {
    if (_ctrl.isClosed) return;
    _ctrl.add(jsonEncode({
      't': 'peer_call_invite',
      'from': from,
      'media': media == CallMediaKind.video ? 'video' : 'audio',
    }));
  }

  @override
  Future<void> close() async {
    if (!_ctrl.isClosed) await _ctrl.close();
  }
}

class _TurnYok implements RestTransport {
  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {},
          Map<String, dynamic> body = const {}}) async =>
      const RestResponse(404, {});

  @override
  Future<RestResponse> get(String path,
          {Map<String, String> headers = const {}}) async =>
      const RestResponse(404, {});
}

/// FLAG_SECURE platform kanalını testte sessizce karşılar.
CaptureGuard _sahteGuard() {
  const kanal = MethodChannel('tokengate/capture_guard_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(kanal, (call) async => true);
  return CaptureGuard(platform: kanal);
}

/// CONTRACT-SDP-AUTH: ekran testinde de gerçek authenticator kullanılır.
late CallAuthFixture _authFix;

({CallController controller, _SessizWs ws}) _controllerKur() {
  final ws = _SessizWs();
  final socket = RealTokenGateSocket(ws);
  socket.authenticate(jwt: 'JWT', roomId: 'oda');
  final controller = CallController(
    signaling: CallSignaling(socket, roomId: 'oda'),
    engineFactory: FakeRtcEngine.new,
    api: HttpTokenGateApi(_TurnYok()),
    roomId: 'oda',
    selfMemberId: 'm_self',
    auth: _authFix.authFor('m_self'),
    memberJwt: 'JWT',
    // TURN yok → ekran testinde gerçek ICE gerekmiyor; çağrı 'unsupported' ile
    // kapanmasın diye doğrudan ICE'a izin verilir.
    allowInsecureDirectIce: true,
  )..start();
  return (controller: controller, ws: ws);
}

/// Roster'ı GERÇEK akışla doldurur: çağrı başlatılır, sonra her peer kendini
/// duyurur (sunucu çağrı durumu tutmaz — roster bu duyurularla kurulur).
Future<CallController> _cagriKur(
  List<String> peers, {
  required CallMediaKind media,
}) async {
  final t = _controllerKur();
  await t.controller.invite(media);
  await pumpEventQueue();
  for (final p in peers) {
    t.ws.peerInvite(p, media);
    await pumpEventQueue();
  }
  await pumpEventQueue();
  return t.controller;
}

Future<void> _ekranaBas(
  WidgetTester tester,
  CallController controller, {
  int? roomMemberCount,
}) async {
  await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
    home: CallScreen(
      controller: controller,
      captureGuard: _sahteGuard(),
      roomMemberCount: roomMemberCount,
    ),
  ));
  await tester.pump();
}

void main() {
  setUp(() async {
    _authFix = await CallAuthFixture.create(['m_self', 'm_peer']);
  });

  testWidgets('GRUP: her peer için AYRI döşeme çizilir', (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b', 'm_c', 'm_d'], media: CallMediaKind.audio)))!;

    await _ekranaBas(tester, c);

    expect(find.byKey(const Key('mesh_grid')), findsOneWidget);
    for (final p in ['m_b', 'm_c', 'm_d']) {
      expect(find.byKey(Key('peer_tile_$p')), findsOneWidget,
          reason: '$p için döşeme yok — katılımcı ekranda görünmüyor');
    }
    c.dispose();
  });

  testWidgets('TEK PEER: ızgara yok (1:1 tam ekran kalır)', (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b'], media: CallMediaKind.audio)))!;

    await _ekranaBas(tester, c);

    expect(find.byKey(const Key('mesh_grid')), findsNothing);
    c.dispose();
  });

  testWidgets('KAPASİTE metni sabitten okunur (sesli sınırı hardcode değil)',
      (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b', 'm_c'], media: CallMediaKind.audio)))!;

    await _ekranaBas(tester, c);

    final metin = tester
        .widget<Text>(find.byKey(const Key('call_capacity_label')))
        .data!;
    expect(metin, contains('3/${CallLimitsMobile.maxAudioParticipants}'));
    expect(metin, contains('Sesli'));
    c.dispose();
  });

  testWidgets('GÖRÜNTÜLÜ çağrıda sınır video sabitine düşer', (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b'], media: CallMediaKind.video)))!;

    await _ekranaBas(tester, c);

    final metin = tester
        .widget<Text>(find.byKey(const Key('call_capacity_label')))
        .data!;
    expect(metin, contains('/${CallLimitsMobile.maxVideoParticipants}'));
    expect(metin, contains('Görüntülü'));
    // Ses ve video sınırları farklı olmalı — aksi halde bu test hiçbir şey ispatlamaz.
    expect(CallLimitsMobile.maxVideoParticipants,
        isNot(CallLimitsMobile.maxAudioParticipants));
    c.dispose();
  });

  testWidgets(
      'ODA ≠ ÇAĞRI kapasitesi: oda çağrı sınırından kalabalıksa oda mevcudu gösterilir',
      (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b', 'm_c'], media: CallMediaKind.audio)))!;

    await _ekranaBas(tester, c, roomMemberCount: 12);

    final metin = tester
        .widget<Text>(find.byKey(const Key('call_capacity_label')))
        .data!;
    expect(metin, contains('Oda 12 kişi'),
        reason:
            'oda kapasitesi (100) ile çağrı kapasitesi (6/4) ayrımı gizlenirse '
            'kullanıcı ürünü bozuk sanar');
    c.dispose();
  });

  testWidgets('ODA küçükken kafa karıştıran oda satırı gösterilmez',
      (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b'], media: CallMediaKind.audio)))!;

    await _ekranaBas(tester, c, roomMemberCount: 2);

    final metin = tester
        .widget<Text>(find.byKey(const Key('call_capacity_label')))
        .data!;
    expect(metin, isNot(contains('Oda')));
    c.dispose();
  });

  testWidgets('DÜRÜSTLÜK bannerı grup çağrısında da korunur', (tester) async {
    final c = (await tester.runAsync(() => _cagriKur(['m_b', 'm_c'], media: CallMediaKind.video)))!;

    await _ekranaBas(tester, c);

    expect(find.byType(CallHonestyBanner), findsOneWidget,
        reason: '"karşı taraf kaydedebilir" uyarısı hiçbir çağrı türünde düşmemeli');
    c.dispose();
  });
}
