@Tags(['live'])
library;

// ─────────────────────────────────────────────────────────────────────────────
// Faz 6.17 — CANLI GRUP İSTEMCİSİ (manuel koşum aracı; normal CI'da SKIP).
//
// Amaç: fiziksel cihaz sayısı yetmediğinde host üzerinde GERÇEK HTTP+WS ile
// local-pilot-server'a bağlanan ek grup üyeleri koşturmak. İki guest token'la
// katılır (owner cihazda otomatik onaylar), pairwise E2EE kurulur, birer mesaj
// gönderirler ve owner'dan (cihazdan) 'grup-canli' içeren mesajı beklerler.
//
// Kullanım:
//   flutter test test/live_group_client_test.dart \
//     --dart-define=TG_LIVE_TOKEN=tg_... [--dart-define=TG_LIVE_API=http://127.0.0.1:3000]
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:io' show HttpOverrides;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_rest_transport.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/ws_channel_transport.dart';

const _token = String.fromEnvironment('TG_LIVE_TOKEN');
const _apiBase =
    String.fromEnvironment('TG_LIVE_API', defaultValue: 'http://127.0.0.1:3000');
const _wsUrl =
    String.fromEnvironment('TG_LIVE_WS', defaultValue: 'ws://127.0.0.1:3001/ws');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // flutter_test tüm HTTP'yi 400'lük sahte istemciyle bloklar; bu bir CANLI koşum
  // aracı olduğundan gerçek ağ geri açılır (yalnız bu suite).
  HttpOverrides.global = null;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('tokengate/capture_guard'),
      (call) async => true,
    );
  });

  test('canlı grup: 2 host-guest katılır, mesajlaşır, owner mesajını bekler',
      () async {
    if (_token.isEmpty) {
      markTestSkipped('TG_LIVE_TOKEN verilmedi — canlı koşum aracı, CI değil.');
      return;
    }
    final api = HttpTokenGateApi(HttpRestTransport(_apiBase));

    Future<SessionController> spawnGuest(String tag) async {
      final self = await SelfKeys.generate();
      final c = SessionController(
        api: api,
        self: self,
        role: 'participant',
        socketFactory: () =>
            RealTokenGateSocket(WsChannelTransport.connect(Uri.parse(_wsUrl))),
      );
      await c.joinAndAwaitApproval(_token);
      return c;
    }

    final a = await spawnGuest('A');
    // Owner'ın A'yı onaylaması + token'ın multi-use kalması için kısa ara.
    await Future<void>.delayed(const Duration(seconds: 4));
    final b = await spawnGuest('B');

    // Her iki guest aktif olana dek bekle (owner cihazda otomatik onaylıyor).
    for (var i = 0;
        i < 60 && !(a.phase == SessionPhase.active && b.phase == SessionPhase.active);
        i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(a.phase, SessionPhase.active, reason: 'guest A aktif olmalı');
    expect(b.phase, SessionPhase.active, reason: 'guest B aktif olmalı');

    // Pairwise oturumlar kuruldu mu (owner + diğer guest = 2 peer hedefi;
    // B geç katıldıysa A'nın 2. session'ı replay ile gelmeli).
    for (var i = 0; i < 40 && (a.peerCount < 2 || b.peerCount < 2); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(a.peerCount, 2, reason: 'A: owner + B pairwise');
    expect(b.peerCount, 2, reason: 'B: owner + A pairwise');

    await a.sendText('merhaba, ben host-guest A');
    await b.sendText('ben de host-guest B');

    // Owner'ın (cihaz) mesajını bekle — dış otomasyon bu pencerede gönderir.
    var gotOwnerMsg = false;
    for (var i = 0; i < 90 && !gotOwnerMsg; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      gotOwnerMsg = a.messages.any((m) => !m.mine && m.text.contains('grup-canli')) &&
          b.messages.any((m) => !m.mine && m.text.contains('grup-canli'));
    }
    expect(gotOwnerMsg, isTrue,
        reason: 'owner mesajı her iki host-guest\'e de ulaşmalı');

    // Guest'ler birbirinin mesajını da gördü mü (A↔B pairwise)?
    expect(a.messages.any((m) => m.text.contains('host-guest B')), isTrue);
    expect(b.messages.any((m) => m.text.contains('host-guest A')), isTrue);

    await a.dispose();
    await b.dispose();
  }, timeout: const Timeout(Duration(minutes: 4)));
}
