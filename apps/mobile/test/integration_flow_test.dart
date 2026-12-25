import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';
import 'package:tokengate_mobile/features/room_end/wipe_summary.dart';
import 'package:tokengate_mobile/features/security/trust_status_ui.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Integration-style: GERÇEK backend YOK. HttpTokenGateApi + RealTokenGateSocket,
// fake transport ile uçtan uca sürülür. Crypto GERÇEK (TG-WIRE-V1).
// ─────────────────────────────────────────────────────────────────────────────

/// Canned REST yanıtları. TokenPlain/JWT yanıtları yalnız body içinde döner.
class _FakeRest implements RestTransport {
  final List<String> calls = [];
  @override
  Future<RestResponse> post(String path,
      {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async {
    calls.add('POST $path');
    if (path == '/rooms') {
      return const RestResponse(201, {
        'roomId': 'room-int',
        'token': 'tg_TESTTOKEN',
        'qr': 'tokengate://join?t=tg_TESTTOKEN',
        'ownerJwt': 'owner.jwt',
        'ownerMemberId': 'owner-1',
      });
    }
    if (path == '/rooms/join') {
      // TokenPlain SADECE burada gelmeli. Alan adı API'nin JoinWaitingDto'suyla
      // AYNI olmalı (`tokenPlain`) — aksi halde gerçek API 400 döner.
      expect(body['tokenPlain'], 'tg_TESTTOKEN');
      return const RestResponse(200, {
        'candidateId': 'cand-1',
        'roomId': 'room-int',
        'waitingJwt': 'waiting.jwt',
        'status': 'waiting',
      });
    }
    if (path == '/rooms/room-int/approve') {
      expect(headers['Authorization'], 'Bearer owner.jwt');
      return const RestResponse(200, {
        'memberId': 'member-cand-1',
        'roomId': 'room-int',
        'role': 'participant',
        'memberJwt': 'guest.jwt',
        'roomState': 'active',
      });
    }
    return const RestResponse(404, {'error': 'not_found'});
  }

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async {
    calls.add('GET $path');
    return const RestResponse(200, {'candidates': []});
  }
}

/// Gateway taklidi: client frame'lerini peer'a server event olarak yönlendirir.
class _FakeGateway {
  final Map<String, _FakeWsTransport> _members = {};
  void register(String id, _FakeWsTransport t) => _members[id] = t;
  String _peerOf(String id) => _members.keys.firstWhere((k) => k != id);

  void handle(String fromId, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    switch (j['t']) {
      case 'auth':
        // auth eden üyeye auth_ok + approved.
        final me = _members[fromId]!;
        final role = fromId == 'owner' ? 'owner' : 'participant';
        me._deliver(jsonEncode({'t': 'auth_ok', 'memberId': fromId, 'role': role}));
        me._deliver(jsonEncode({'t': 'approved', 'roomId': j['roomId'], 'epoch': 1}));
        break;
      case 'key_bundle':
        _members[_peerOf(fromId)]?._deliver(jsonEncode({
          't': 'peer_key_bundle',
          'memberId': fromId,
          'identityPub': j['identityPub'],
          'identitySignPub': j['identitySignPub'],
          'ephPub': j['ephPub'],
          'ephPubSig': j['ephPubSig'],
        }));
        break;
      case 'msg':
        _members[_peerOf(fromId)]?._deliver(jsonEncode({'t': 'msg', 'env': j['env']}));
        break;
      case 'security_event':
        _members[_peerOf(fromId)]?._deliver(jsonEncode({
          't': 'security_event',
          'from': fromId,
          'kind': j['kind'],
        }));
        break;
      case 'ping':
        _members[fromId]?._deliver(jsonEncode({'t': 'pong'}));
        break;
    }
  }

  void pushRoomClosed(String toId, String reason) =>
      _members[toId]?._deliver(jsonEncode({'t': 'room_closed', 'reason': reason}));
}

class _FakeWsTransport implements WsTransport {
  final String memberId;
  final _FakeGateway gateway;
  final _in = StreamController<String>.broadcast();
  _FakeWsTransport(this.memberId, this.gateway) {
    gateway.register(memberId, this);
  }
  void _deliver(String frame) {
    if (!_in.isClosed) _in.add(frame);
  }
  @override
  Stream<String> get incoming => _in.stream;
  @override
  void send(String frame) => gateway.handle(memberId, frame);
  @override
  Future<void> close() async {
    if (!_in.isClosed) await _in.close();
  }
}

final _tr = lookupAppLocalizations(const Locale('tr'));

void main() {
  test('uçtan uca: create→join→approve→auth→key_bundle→E2EE msg→safety→room_closed→wipe', () async {
    // ── REST: owner create + guest join + owner approve ──
    final rest = _FakeRest();
    final TokenGateApi api = HttpTokenGateApi(rest);

    final ownerId = await ClientKeyPair.generate(); // identity
    final ownerEph = await ClientKeyPair.generate();
    final ownerSign = await SigningKeyPair.generate(); // CONTRACT-C3 identity signing
    final guestId = await ClientKeyPair.generate();
    final guestEph = await ClientKeyPair.generate();
    final guestSign = await SigningKeyPair.generate();
    final ownerEphSig = await ownerSign.signEphPub(ownerEph.publicKey);
    final guestEphSig = await guestSign.signEphPub(guestEph.publicKey);

    final created = await api.createRoom(
        mode: 'zero_trace', ownerPublicKey: ownerId.publicKey, maxMembers: 2);
    expect(created.roomId, 'room-int');

    final joined = await api.join(token: created.token, publicKey: guestId.publicKey);
    expect(joined.status, 'waiting');

    final approved = await api.approve(
      roomId: created.roomId,
      candidateId: joined.candidateId,
      memberJwt: created.ownerJwt,
    );
    expect(approved.role, 'participant');
    expect(rest.calls, contains('POST /rooms/join'));

    // ── WS: iki socket, fake gateway ──
    final gateway = _FakeGateway();
    final ownerSock = RealTokenGateSocket(_FakeWsTransport('owner', gateway));
    final guestSock = RealTokenGateSocket(_FakeWsTransport('guest', gateway));

    final ownerEvents = <ServerEvent>[];
    final guestEvents = <ServerEvent>[];
    ownerSock.events.listen(ownerEvents.add);
    guestSock.events.listen(guestEvents.add);

    // auth olmadan event YASAK
    expect(
      () => ownerSock.sendMsg(const CryptoEnvelope(
        v: 1, roomId: 'room-int', senderId: 'owner', epoch: 1,
        alg: cipherAlg, nonce: 'x', ct: 'x', ad: 'x', ts: 0,
      )),
      throwsStateError,
    );

    // ── auth (ilk frame) ──
    ownerSock.authenticate(jwt: created.ownerJwt, roomId: created.roomId);
    guestSock.authenticate(jwt: approved.memberJwt, roomId: approved.roomId);
    await pumpEventQueue();
    expect(ownerEvents.whereType<AuthOk>().single.role, 'owner');
    expect(guestEvents.whereType<Approved>().single.epoch, 1);

    // ── key_bundle exchange → peer_key_bundle receive (CONTRACT-C3: imzalı ephemeral) ──
    ownerSock.sendKeyBundle(
      roomId: 'room-int',
      identityPub: ownerId.publicKey,
      ephPub: ownerEph.publicKey,
      identitySignPub: ownerSign.publicKey,
      ephPubSig: ownerEphSig,
    );
    guestSock.sendKeyBundle(
      roomId: 'room-int',
      identityPub: guestId.publicKey,
      ephPub: guestEph.publicKey,
      identitySignPub: guestSign.publicKey,
      ephPubSig: guestEphSig,
    );
    await pumpEventQueue();

    final ownerPeer = ownerEvents.whereType<PeerKeyBundle>().single;
    final guestPeer = guestEvents.whereType<PeerKeyBundle>().single;
    expect(ownerPeer.identityPub, guestId.publicKey);
    expect(guestPeer.identityPub, ownerId.publicKey);

    // ── derive sessions + E2EE msg send/receive (imza doğrulaması dahil) ──
    final ownerSession = await E2eeSession.derive(
      SelfKeys(
        identityPub: ownerId.publicKey,
        eph: ownerEph,
        identitySignPub: ownerSign.publicKey,
        sign: ownerSign,
      ),
      PublicKeyBundle(ownerPeer.identityPub, ownerPeer.ephPub,
          identitySignPub: ownerPeer.identitySignPub, ephPubSig: ownerPeer.ephPubSig),
    );
    final guestSession = await E2eeSession.derive(
      SelfKeys(
        identityPub: guestId.publicKey,
        eph: guestEph,
        identitySignPub: guestSign.publicKey,
        sign: guestSign,
      ),
      PublicKeyBundle(guestPeer.identityPub, guestPeer.ephPub,
          identitySignPub: guestPeer.identitySignPub, ephPubSig: guestPeer.ephPubSig),
    );

    final env = await ownerSession.seal(
      SealParams(roomId: 'room-int', senderId: 'owner', epoch: 1, ts: 1700, ephPub: ownerEph.publicKey),
      'gizli mesaj',
    );
    ownerSock.sendMsg(env);
    await pumpEventQueue();

    final relayed = guestEvents.whereType<MsgIn>().single;
    expect(relayed.env.ct, env.ct); // opak relay
    expect(await guestSession.open(relayed.env), 'gizli mesaj');

    // ── safety status gösterimi (her iki tarafta AYNI safety number) ──
    final ownerSN = await createSafetyNumber(ownerId.publicKey, guestId.publicKey, 'room-int');
    final guestSN = await createSafetyNumber(guestId.publicKey, ownerId.publicKey, 'room-int');
    expect(ownerSN, guestSN);
    expect(trustBanner(TrustStatus.unverified).label, 'Unverified secure session');

    // ── security_event delivery (örn. screenshot) ──
    ownerSock.sendSecurityEvent(roomId: 'room-int', kind: 'screenshot');
    await pumpEventQueue();
    expect(guestEvents.whereType<SecurityEventIn>().single.kind, 'screenshot');

    // ── room_closed → wipe summary gösterimi ──
    gateway.pushRoomClosed('guest', 'ended');
    await pumpEventQueue();
    final closed = guestEvents.whereType<RoomClosed>().single;
    expect(closed.reason, 'ended');
    expect(wipeSummaryFor(_tr, closed.reason).title, 'Oda kapatıldı');

    await ownerSock.close();
    await guestSock.close();
  });
}
