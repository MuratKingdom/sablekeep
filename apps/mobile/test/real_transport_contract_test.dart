import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';
import 'package:tokengate_mobile/core/api/http_rest_transport.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/ws_channel_transport.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Faz 6.6 — GERÇEK transport contract smoke. Docker/prod backend YOK; in-process
// dart:io HttpServer (REST) + WebSocket upgrade ile gerçek http / web_socket_channel
// paketleri WIRE JSON üzerinden sürülür.
// ─────────────────────────────────────────────────────────────────────────────

/// Kaydedilen REST isteği (assertion için ham gövde dahil).
class _Req {
  final String method;
  final String path;
  final String body;
  final Map<String, String> headers;
  _Req(this.method, this.path, this.body, this.headers);
}

final _tr = lookupAppLocalizations(const Locale('tr'));

void main() {
  group('REST contract (gerçek http + dart:io server)', () {
    late HttpServer server;
    late List<_Req> reqs;
    late TokenGateApi api;
    late HttpRestTransport transport;

    setUp(() async {
      reqs = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decoder.bind(req).join();
        reqs.add(_Req(req.method, req.uri.path, body, {
          for (final h in ['authorization']) h: req.headers.value(h) ?? '',
        }));
        final path = req.uri.path;
        Map<String, dynamic> json = {};
        var status = 200;
        if (path == '/rooms') {
          status = 201;
          json = {
            'roomId': 'room-int',
            'token': 'tg_SECRET_TOKEN',
            'qr': 'tokengate://join?t=tg_SECRET_TOKEN',
            'ownerJwt': 'owner.JWT.SECRET',
            'ownerMemberId': 'owner-1',
          };
        } else if (path == '/rooms/join') {
          // Alan adı API sözleşmesiyle aynı: JoinWaitingDto.tokenPlain
          final token = (jsonDecode(body) as Map)['tokenPlain'] as String?;
          if (token != null && token.startsWith('ERR_')) {
            status = int.parse(token.substring(4));
            json = {'error': 'server_detail_should_not_be_logged'};
          } else {
            json = {
              'candidateId': 'cand-1',
              'roomId': 'room-int',
              'waitingJwt': 'waiting.JWT',
              'status': 'waiting',
            };
          }
        } else if (path == '/rooms/room-int/leave') {
          // Son üye çıktı → sunucu odayı kapattı.
          json = {'roomId': 'room-int', 'roomClosed': true};
        } else if (path == '/rooms/room-int/members/member-2/remove') {
          // Play UGC — owner üyeyi çıkarır (Nest @Post varsayılanı 201).
          status = 201;
          json = {'roomId': 'room-int', 'memberId': 'member-2', 'epoch': 3};
        } else if (path == '/rooms/room-int/members/owner-1/remove') {
          status = 409;
          json = {'code': 'owner_cannot_be_removed', 'message': 'detail_should_not_leak'};
        } else if (path == '/rooms/room-int/approve') {
          json = {
            'memberId': 'member-1',
            'roomId': 'room-int',
            'role': 'participant',
            'memberJwt': 'guest.JWT',
            'roomState': 'active',
          };
        } else {
          status = 404;
          json = {'error': 'not_found'};
        }
        req.response.statusCode = status;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(json));
        await req.response.close();
      });
      transport = HttpRestTransport('http://127.0.0.1:${server.port}');
      api = HttpTokenGateApi(transport);
    });

    tearDown(() async {
      transport.dispose();
      await server.close(force: true);
    });

    // DECISION_2026-08-16_NO_TIME_LIMITS.md §3 — süre yerine olay tabanlı kapanış.
    test('3b. leave doğru path\'e POST eder ve roomClosed döner', () async {
      final closed = await api.leave(roomId: 'room-int', memberJwt: 'member.JWT');
      expect(closed, isTrue);

      final leave = reqs.firstWhere((x) => x.path == '/rooms/room-int/leave');
      expect(leave.method, 'POST');
      expect(leave.headers['authorization'], 'Bearer member.JWT');
    });

    test("3d. removeMember doğru path'e owner JWT ile POST eder; gövdede JWT yok", () async {
      await api.removeMember(roomId: 'room-int', memberId: 'member-2', memberJwt: 'owner.JWT');

      final rm = reqs.firstWhere((x) => x.path == '/rooms/room-int/members/member-2/remove');
      expect(rm.method, 'POST');
      expect(rm.headers['authorization'], 'Bearer owner.JWT');
      expect(rm.body.contains('JWT'), isFalse);
    });

    test("3e. removeMember sunucu hatası → whitelist'li serverCode", () async {
      try {
        await api.removeMember(roomId: 'room-int', memberId: 'owner-1', memberJwt: 'owner.JWT');
        fail('409 için ApiException bekleniyordu');
      } on ApiException catch (e) {
        expect(e.statusCode, 409);
        expect(e.serverCode, 'owner_cannot_be_removed');
      }
    });

    test('3c. create room gövdesinde SÜRE alanı YOKTUR, maxMembers vardır', () async {
      await api.createRoom(
          mode: 'zero_trace', ownerPublicKey: 'PUBKEY_A', maxMembers: 9);
      final create = reqs.firstWhere((x) => x.path == '/rooms');
      final sent = jsonDecode(create.body) as Map<String, dynamic>;
      expect(sent['maxMembers'], 9);
      expect(sent.containsKey('ttlSec'), isFalse);
      expect(sent.containsKey('tokenTtlSec'), isFalse);
    });

    test('3. create room doğru JSON gönderir', () async {
      final r = await api.createRoom(
          mode: 'zero_trace', ownerPublicKey: 'PUBKEY_A', maxMembers: 2);
      expect(r.roomId, 'room-int');
      final create = reqs.firstWhere((x) => x.path == '/rooms');
      expect(create.method, 'POST');
      final sent = jsonDecode(create.body) as Map<String, dynamic>;
      expect(sent['mode'], 'zero_trace');
      expect(sent['ownerPublicKey'], 'PUBKEY_A');
    });

    test('4. TokenPlain YALNIZ /rooms/join gövdesinde gider', () async {
      final created = await api.createRoom(
          mode: 'zero_trace', ownerPublicKey: 'PUBKEY_A', maxMembers: 2);
      await api.join(token: created.token, publicKey: 'PUBKEY_B');
      await api.approve(roomId: created.roomId, candidateId: 'cand-1', memberJwt: created.ownerJwt);

      // Token yalnız /rooms/join body'sinde görünmeli.
      for (final r in reqs) {
        final tokenInBody = r.body.contains('tg_SECRET_TOKEN');
        if (r.path == '/rooms/join') {
          expect(tokenInBody, isTrue, reason: 'join body token taşımalı');
        } else {
          expect(tokenInBody, isFalse, reason: '${r.path} TokenPlain TAŞIMAMALI');
        }
      }
      // JWT hiçbir gövdede olmamalı (yalnız Authorization header).
      for (final r in reqs) {
        expect(r.body.contains('JWT'), isFalse, reason: '${r.path} body JWT taşımamalı');
      }
      final approve = reqs.firstWhere((x) => x.path == '/rooms/room-int/approve');
      expect(approve.headers['authorization'], 'Bearer owner.JWT.SECRET');
    });

    test('5. HTTP error mapping doğru (400/401/403/404/429/5xx)', () async {
      final cases = {400: 'bad_request', 401: 'unauthorized', 403: 'forbidden', 404: 'not_found', 429: 'rate_limited', 500: 'server_error', 503: 'server_error'};
      for (final entry in cases.entries) {
        try {
          await api.join(token: 'ERR_${entry.key}', publicKey: 'X');
          fail('status ${entry.key} için exception bekleniyordu');
        } on ApiException catch (e) {
          expect(e.statusCode, entry.key);
          expect(e.code, entry.value);
        }
      }
    });
  });

  group('WS contract (gerçek web_socket_channel + dart:io WS upgrade)', () {
    late HttpServer server;
    late List<Map<String, dynamic>> serverMsgs; // tüm bağlantılardan 'msg' frame'leri
    late List<String> firstFrames; // her bağlantının ilk frame'i

    Uri wsUri() => Uri.parse('ws://127.0.0.1:${server.port}/ws');

    setUp(() async {
      serverMsgs = [];
      firstFrames = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        if (req.uri.path != '/ws') {
          req.response.statusCode = 404;
          await req.response.close();
          return;
        }
        final ws = await WebSocketTransformer.upgrade(req);
        var seenFirst = false;
        ws.listen((data) {
          final frame = data as String;
          if (!seenFirst) {
            seenFirst = true;
            firstFrames.add(frame);
          }
          final j = jsonDecode(frame) as Map<String, dynamic>;
          switch (j['t']) {
            case 'auth':
              if (j['jwt'] == 'BAD') {
                ws.add(jsonEncode({'t': 'auth_err', 'reason': 'invalid_jwt'}));
              } else {
                ws.add(jsonEncode({'t': 'auth_ok', 'memberId': 'me', 'role': 'participant'}));
                ws.add(jsonEncode({'t': 'approved', 'roomId': j['roomId'], 'epoch': 1}));
                if (j['roomId'] == 'close-me') {
                  ws.add(jsonEncode({'t': 'room_closed', 'reason': 'ended'}));
                }
              }
              break;
            case 'key_bundle':
              ws.add(jsonEncode({
                't': 'peer_key_bundle',
                'memberId': 'peer',
                'identityPub': 'PEER_ID',
                'identitySignPub': 'PEER_SIGN',
                'ephPub': 'PEER_EPH',
                'ephPubSig': 'PEER_SIG',
              }));
              break;
            case 'msg':
              serverMsgs.add(j['env'] as Map<String, dynamic>);
              // wire roundtrip: env'i aynen geri yolla
              ws.add(jsonEncode({'t': 'msg', 'env': j['env']}));
              break;
          }
        });
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('6. WS ilk frame auth{jwt, roomId}', () async {
      final sock = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final authOk = sock.events.firstWhere((e) => e is AuthOk);
      sock.authenticate(jwt: 'good.jwt', roomId: 'room-int');
      await authOk;
      expect(firstFrames, hasLength(1));
      final first = jsonDecode(firstFrames.single) as Map<String, dynamic>;
      expect(first['t'], 'auth');
      expect(first['jwt'], 'good.jwt');
      expect(first['roomId'], 'room-int');
      await sock.close();
    });

    test('7. auth_ok ÖNCESİ msg gönderimi FAIL', () async {
      final sock = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      expect(
        () => sock.sendMsg(const CryptoEnvelope(
          v: 1, roomId: 'r', senderId: 's', epoch: 1, alg: cipherAlg,
          nonce: 'n', ct: 'c', ad: 'a', ts: 0,
        )),
        throwsStateError,
      );
      await sock.close();
    });

    test('8. auth_ok SONRASI key_bundle gönderimi PASS → peer_key_bundle', () async {
      final sock = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final authOk = sock.events.firstWhere((e) => e is AuthOk);
      sock.authenticate(jwt: 'good.jwt', roomId: 'room-int');
      await authOk;
      final peer = sock.events.firstWhere((e) => e is PeerKeyBundle);
      sock.sendKeyBundle(
        roomId: 'room-int',
        identityPub: 'ID_A',
        ephPub: 'EPH_A',
        identitySignPub: 'SIGN_A',
        ephPubSig: 'SIG_A',
      );
      final peerBundle = await peer as PeerKeyBundle;
      expect(peerBundle.identityPub, 'PEER_ID');
      expect(peerBundle.identitySignPub, 'PEER_SIGN');
      expect(peerBundle.ephPubSig, 'PEER_SIG');
      await sock.close();
    });

    test('9. msg envelope JSON encode/decode roundtrip PASS', () async {
      final sock = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final authOk = sock.events.firstWhere((e) => e is AuthOk);
      sock.authenticate(jwt: 'good.jwt', roomId: 'room-int');
      await authOk;
      const env = CryptoEnvelope(
        v: 1, roomId: 'room-int', senderId: 'A', epoch: 7,
        alg: cipherAlg, ephPub: 'EPHPUB', nonce: 'NONCE_B64',
        ct: 'CT_B64', ad: 'AD_B64', ts: 1700,
      );
      final back = sock.events.firstWhere((e) => e is MsgIn);
      sock.sendMsg(env);
      final received = (await back as MsgIn).env;
      // Tüm wire alanları korunur.
      expect(received.toJson(), env.toJson());
      // Sunucu da aynı JSON'u görmüş olmalı.
      expect(serverMsgs.single, env.toJson());
      await sock.close();
    });

    test('10. room_closed event → wipe summary state', () async {
      final sock = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final closed = sock.events.firstWhere((e) => e is RoomClosed);
      // 'close-me' odası: sunucu auth_ok+approved sonrası room_closed yollar (gerçek wire).
      sock.authenticate(jwt: 'good.jwt', roomId: 'close-me');
      final reason = (await closed as RoomClosed).reason;
      expect(reason, 'ended');
      // room_closed reason → wipe summary state mapping.
      expect(wipeSummaryFor(_tr, reason).title, 'Oda kapatıldı');
      await sock.close();
    });

    test('auth_err → error/closed state; sonraki gönderim FAIL', () async {
      final sock = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final err = sock.events.firstWhere((e) => e is AuthErr);
      sock.authenticate(jwt: 'BAD', roomId: 'room-int');
      expect((await err as AuthErr).reason, 'invalid_jwt');
      // auth_err sonrası socket kapalı/hatalı; gönderim engellenir.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        () => sock.sendKeyBundle(
          roomId: 'room-int',
          identityPub: 'x',
          ephPub: 'y',
          identitySignPub: 's',
          ephPubSig: 'g',
        ),
        throwsStateError,
      );
    });

    test('11. reconnect sırasında offline queue oluşmaz', () async {
      // Bağlantı 1: auth + bir msg gönder.
      final sock1 = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final ok1 = sock1.events.firstWhere((e) => e is AuthOk);
      sock1.authenticate(jwt: 'good.jwt', roomId: 'room-int');
      await ok1;
      const sent = CryptoEnvelope(
        v: 1, roomId: 'room-int', senderId: 'A', epoch: 1,
        alg: cipherAlg, nonce: 'N1', ct: 'C1', ad: 'A1', ts: 1,
      );
      final echoed = sock1.events.firstWhere((e) => e is MsgIn);
      sock1.sendMsg(sent);
      await echoed;
      expect(serverMsgs, hasLength(1));

      // Bağlantı kapanır; kapalı socket'e yazılan mesaj KUYRUĞA ALINMAZ.
      await sock1.close();
      expect(
        () => sock1.sendMsg(const CryptoEnvelope(
          v: 1, roomId: 'room-int', senderId: 'A', epoch: 1,
          alg: cipherAlg, nonce: 'N2', ct: 'C2_DROPPED', ad: 'A2', ts: 2,
        )),
        throwsStateError, // kapalı: buffer YOK
      );

      // Reconnect = YENİ socket. Eski mesaj replay edilmez.
      final sock2 = RealTokenGateSocket(WsChannelTransport.connect(wsUri()));
      final ok2 = sock2.events.firstWhere((e) => e is AuthOk);
      sock2.authenticate(jwt: 'good.jwt', roomId: 'room-int');
      await ok2;
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Sunucu yalnız ilk (bağlıyken gönderilen) mesajı görmüş olmalı; C2 asla.
      expect(serverMsgs, hasLength(1));
      expect(serverMsgs.single['ct'], 'C1');
      expect(serverMsgs.any((m) => m['ct'] == 'C2_DROPPED'), isFalse);
      await sock2.close();
    });
  });
}
