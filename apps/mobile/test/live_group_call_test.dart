@Tags(['live'])
library;

// ─────────────────────────────────────────────────────────────────────────────
// Faz 6.21 — CANLI GRUP ÇAĞRISI (manuel koşum aracı; normal CI'da SKIP).
//
// NEDEN VAR: Mesh çağrısının anlamlı olduğu en küçük senaryo ÜÇ kişidir (A-B, A-C
// ve B-C bağlantılarının hepsi kurulmalı). Elde üç fiziksel cihaz yoksa bu hiç
// denenemez. Bu araç eksik katılımcıları HOST üzerinde koşturur: cihazdaki gerçek
// uygulama çağrıyı başlatır, laptop iki katılımcı olarak katılır ve mesh'in
// GERÇEK sunucu üzerinden kurulduğunu doğrular.
//
// SINIR — DÜRÜSTÇE: host katılımcıları FakeRtcEngine kullanır; gerçek ses/görüntü
// AKMAZ. Bu araç SİNYALİZASYONU ve mesh kurulumunu kanıtlar (kimin kime teklif
// ettiği, `to` hedeflemesinin sunucuda doğru çalıştığı, roster'ın üç kişiye
// ulaştığı). Gerçek medyanın aktığı, kameranın tek açıldığı ve paylaşıldığı
// YALNIZ iki fiziksel cihazda doğrulanabilir.
//
// Kullanım (önce cihazda odaya girip token'ı al):
//   flutter test test/live_group_call_test.dart --tags live \
//     --dart-define=TG_LIVE_TOKEN=tg_... \
//     [--dart-define=TG_LIVE_API=http://127.0.0.1:3000] \
//     [--dart-define=TG_LIVE_WS=ws://127.0.0.1:3001/ws]
//
// Sonra CİHAZDAN sesli çağrı başlat. Bu araç iki katılımcı olarak otomatik kabul
// eder ve üç taraflı mesh'in kurulduğunu raporlar.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:io' show HttpOverrides;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_rest_transport.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/webrtc/call_auth.dart';
import 'package:tokengate_mobile/core/webrtc/call_controller.dart';
import 'package:tokengate_mobile/core/webrtc/call_signaling.dart';
import 'package:tokengate_mobile/core/webrtc/rtc_engine.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/ws_channel_transport.dart';

const _token = String.fromEnvironment('TG_LIVE_TOKEN');
const _apiBase =
    String.fromEnvironment('TG_LIVE_API', defaultValue: 'http://127.0.0.1:3000');
const _wsUrl =
    String.fromEnvironment('TG_LIVE_WS', defaultValue: 'ws://127.0.0.1:3001/ws');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // flutter_test tüm HTTP'yi sahte istemciyle bloklar; CANLI araç olduğu için açılır.
  HttpOverrides.global = null;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('tokengate/capture_guard'),
      (call) async => true,
    );
  });

  test('canlı mesh: cihaz çağrıyı başlatır, iki host katılımcı üç taraflı bağlanır',
      () async {
    if (_token.isEmpty) {
      markTestSkipped('TG_LIVE_TOKEN verilmedi — canlı koşum aracı, CI değil.');
      return;
    }

    final api = HttpTokenGateApi(HttpRestTransport(_apiBase));

    Future<({SessionController session, CallController call})> katilimciKur() async {
      final self = await SelfKeys.generate();
      final session = SessionController(
        api: api,
        self: self,
        role: 'participant',
        socketFactory: () =>
            RealTokenGateSocket(WsChannelTransport.connect(Uri.parse(_wsUrl))),
      );
      await session.joinAndAwaitApproval(_token);

      final socket = session.callSocket;
      if (socket == null) {
        throw StateError('oturum soketi yok — onay akışı tamamlanmadı');
      }
      final call = CallController(
        signaling: CallSignaling(socket, roomId: session.roomId),
        // Host tarafında GERÇEK medya yok: bu araç sinyalizasyonu kanıtlar.
        engineFactory: FakeRtcEngine.new,
        api: api,
        roomId: session.roomId,
        selfMemberId: session.selfMemberId,
        // CONTRACT-SDP-AUTH: canlı araç ÜRETİM authenticator'ını kullanır — SDP
        // imzalama/doğrulama yolu gerçek sunucuya karşı da kanıtlanır.
        auth: TrustRootedCallAuthenticator(
          signer: session.self.sign,
          selfMemberId: session.selfMemberId,
          trustStore: session.trustStore,
        ),
        memberJwt: session.memberJwt,
      )..start();
      return (session: session, call: call);
    }

    final a = await katilimciKur();
    // Owner'ın onaylaması + token'ın multi-use kalması için ara.
    await Future<void>.delayed(const Duration(seconds: 4));
    final b = await katilimciKur();

    for (var i = 0;
        i < 60 &&
            !(a.session.phase == SessionPhase.active &&
                b.session.phase == SessionPhase.active);
        i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(a.session.phase, SessionPhase.active, reason: 'host katılımcı A aktif olmalı');
    expect(b.session.phase, SessionPhase.active, reason: 'host katılımcı B aktif olmalı');

    // ── CİHAZDAN ÇAĞRI BEKLENİYOR ──
    // Kullanıcı burada telefondan sesli çağrı başlatmalı.
    for (var i = 0;
        i < 120 &&
            !(a.call.state == CallState.ringing && b.call.state == CallState.ringing);
        i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    expect(a.call.state, CallState.ringing,
        reason: 'cihazdan gelen çağrı duyurusu A\'ya ulaşmadı — '
            'sunucu hedefsiz call_invite\'ı odaya YAYINLAMIYOR olabilir');
    expect(b.call.state, CallState.ringing,
        reason: 'duyuru B\'ye ulaşmadı — tek peer\'a gönderiliyor olabilir (1:1 varsayımı)');

    await a.call.accept();
    await b.call.accept();

    // ÜÇ TARAFLI MESH: her host katılımcı hem cihazı hem DİĞER host katılımcıyı
    // görmeli. Yalnız cihazı görüyorsa accept'teki yeniden-duyuru çalışmıyordur
    // (A-B ve A-C kurulur, B-C kurulmaz).
    for (var i = 0;
        i < 60 && !(a.call.participantCount >= 3 && b.call.participantCount >= 3);
        i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(a.call.participantCount, 3,
        reason: 'A üç kişilik mesh kuramadı: ${a.call.participants}');
    expect(b.call.participantCount, 3,
        reason: 'B üç kişilik mesh kuramadı: ${b.call.participants}');

    // Karşılıklı görüş: A, B'yi kendi roster'ında görmeli ve tersi.
    expect(a.call.participants.contains(b.session.selfMemberId), isTrue,
        reason: 'A, B\'yi görmüyor — hedefli tanıtma duyurusu sunucuda düşüyor');
    expect(b.call.participants.contains(a.session.selfMemberId), isTrue,
        reason: 'B, A\'yı görmüyor');

    await a.call.hangup();
    await b.call.hangup();
    a.call.dispose();
    b.call.dispose();
    await a.session.dispose();
    await b.session.dispose();
  }, timeout: const Timeout(Duration(minutes: 6)));
}
