import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'support/call_auth_fixture.dart';
import 'package:tokengate_mobile/core/webrtc/call_controller.dart';
import 'package:tokengate_mobile/core/webrtc/call_signaling.dart';
import 'package:tokengate_mobile/core/webrtc/rtc_engine.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CallController — FakeRtcEngine + fake gateway/socket ile CİHAZSIZ uçtan uca.
// GERÇEK WebRTC/medya YOK; sinyalizasyon akışı (invite→offer→answer→ice→active→hangup)
// ve "sdp/candidate ASLA loglanmaz" invariantı doğrulanır. RealTokenGateSocket kullanılır
// ki gerçek gönderim/parse + SafeLog yolu (içeriksiz meta) de kapsanır.
// ─────────────────────────────────────────────────────────────────────────────

/// call_* frame'lerini peer'a peer_call_* olarak relay eden + sırayı kaydeden sahte gateway.
class _FakeGateway {
  final Map<String, _FakeWsTransport> _members = {};
  final List<String> log = []; // OPAK relay sırası (yalnız event türü; içerik YOK)

  /// CONTRACT-SDP-AUTH: KÖTÜ NİYETLİ GATEWAY benzetimi. Verilirse relay edilen her
  /// SDP bu fonksiyondan geçer — aktif MITM'in tam olarak yapacağı şey (`a=fingerprint`
  /// satırını kendi parmak iziyle değiştirmek).
  String Function(String sdp)? sdpTampering;

  String _relaySdp(String sdp) => sdpTampering?.call(sdp) ?? sdp;

  void register(String id, _FakeWsTransport t) => _members[id] = t;

  String? _peerOf(String id) {
    for (final k in _members.keys) {
      if (k != id) return k;
    }
    return null;
  }

  void handle(String fromId, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final t = j['t'] as String;
    final peer = _peerOf(fromId);
    switch (t) {
      case 'auth':
        // auth-first istemci tarafında; opsiyonel auth_ok yanıtı.
        final role = fromId == 'owner' ? 'owner' : 'participant';
        _members[fromId]
            ?._deliver(jsonEncode({'t': 'auth_ok', 'memberId': fromId, 'role': role}));
      case 'call_invite':
        log.add('call_invite');
        _members[peer]?._deliver(jsonEncode(
            {'t': 'peer_call_invite', 'from': fromId, 'media': j['media']}));
      // CONTRACT-SDP-AUTH: gerçek gateway sdpSig'i OPAK taşır (toPeerEvent). Sahte
      // gateway de taşımalı — taşımazsa alıcı imzasız olayı reddeder ve çağrı kurulmaz.
      case 'call_offer':
        log.add('call_offer');
        _members[peer]?._deliver(jsonEncode({
          't': 'peer_call_offer',
          'from': fromId,
          'sdp': _relaySdp(j['sdp'] as String),
          'sdpSig': j['sdpSig'],
        }));
      case 'call_answer':
        log.add('call_answer');
        _members[peer]?._deliver(jsonEncode({
          't': 'peer_call_answer',
          'from': fromId,
          'sdp': _relaySdp(j['sdp'] as String),
          'sdpSig': j['sdpSig'],
        }));
      case 'ice_candidate':
        log.add('ice_candidate');
        _members[peer]?._deliver(jsonEncode({
          't': 'peer_ice_candidate',
          'from': fromId,
          'candidate': j['candidate'],
        }));
      case 'call_end':
        log.add('call_end');
        _members[peer]?._deliver(jsonEncode(
            {'t': 'peer_call_end', 'from': fromId, 'reason': j['reason']}));
    }
  }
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

/// TURN kimlik bilgisi (ve opsiyonel 501 turn_not_configured) döndüren sahte REST.
class _FakeRest implements RestTransport {
  final bool turnConfigured;
  _FakeRest({this.turnConfigured = true});

  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {},
          Map<String, dynamic> body = const {}}) async =>
      const RestResponse(404, {});

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async {
    if (path.endsWith('/turn-credentials')) {
      if (!turnConfigured) {
        return const RestResponse(501, {'error': 'turn_not_configured'});
      }
      return const RestResponse(200, {
        'iceServers': [
          {
            'urls': ['turn:turn.example.com:3478?transport=udp'],
            'username': '9999:owner',
            'credential': 'SECRET_TURN_CRED_MARKER',
          }
        ],
        'ttlSec': 300,
        'iceTransportPolicy': 'relay',
      });
    }
    return const RestResponse(404, {});
  }
}

/// Bir taraf için (controller, socket, engine) kurar; socket auth-first ile kimlik doğrular.
/// CONTRACT-SDP-AUTH: testler GERÇEK Ed25519 imzalarıyla çalışır (sahte doğrulayıcı YOK).
late CallAuthFixture _authFix;

({CallController controller, RealTokenGateSocket socket}) _build({
  required String id,
  required _FakeGateway gateway,
  required FakeRtcEngine engine,
  required String roomId,
  bool turnConfigured = true,
  bool allowInsecureDirectIce = false,
}) {
  final socket = RealTokenGateSocket(_FakeWsTransport(id, gateway));
  socket.authenticate(jwt: 'SECRET_JWT_MARKER_$id', roomId: roomId);
  final signaling = CallSignaling(socket, roomId: roomId);
  final controller = CallController(
    signaling: signaling,
    engineFactory: () => engine,
    api: HttpTokenGateApi(_FakeRest(turnConfigured: turnConfigured)),
    roomId: roomId,
    selfMemberId: id,
    auth: _authFix.authFor(id),
    memberJwt: 'SECRET_JWT_MARKER_$id',
    allowInsecureDirectIce: allowInsecureDirectIce,
  );
  controller.start();
  return (controller: controller, socket: socket);
}

void main() {
  const roomId = 'room-call';

  setUp(() async {
    _authFix = await CallAuthFixture.create(['owner', 'guest']);
  });

  // debugPrint yakalayıcı — SafeLog çıktısını gözler (sdp/candidate/jwt sızıntısı testi).
  late List<String> logs;
  late DebugPrintCallback originalDebugPrint;
  setUp(() {
    logs = [];
    originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
  });
  tearDown(() {
    debugPrint = originalDebugPrint;
  });

  test(
      'uçtan uca sinyalizasyon: invite→offer→answer→ice→active→hangup (sdp/candidate loglanmaz)',
      () async {
    final gateway = _FakeGateway();
    final callerEngine = FakeRtcEngine();
    final calleeEngine = FakeRtcEngine();

    final caller =
        _build(id: 'owner', gateway: gateway, engine: callerEngine, roomId: roomId);
    final callee =
        _build(id: 'guest', gateway: gateway, engine: calleeEngine, roomId: roomId);

    // 1) Arayan giden görüntülü çağrı başlatır → invite + offer.
    await caller.controller.invite(CallMediaKind.video);
    await pumpEventQueue();

    expect(caller.controller.direction, CallDirection.outgoing);
    expect(caller.controller.state, CallState.ringing);

    // 2) Aranan çalıyor (incoming) ve bekleyen teklife sahip.
    expect(callee.controller.state, CallState.ringing);
    expect(callee.controller.isIncoming, isTrue);
    expect(callee.controller.media, CallMediaKind.video);

    // 3) Aranan kabul eder → answer + ICE + bağlantı.
    await callee.controller.accept();
    await pumpEventQueue();
    await pumpEventQueue();

    // 4) Her iki taraf da aktif.
    expect(caller.controller.state, CallState.active,
        reason: 'arayan answer + connected sonrası aktif olmalı');
    expect(callee.controller.state, CallState.active);

    // 5) GİZLİLİK: iceTransportPolicy relay zorlandı (peer IP gizli).
    expect(callerEngine.policy, RtcIceTransportPolicy.relay);
    expect(calleeEngine.policy, RtcIceTransportPolicy.relay);
    // TURN sunucusu motora geçti.
    expect(callerEngine.iceServers.single.urls,
        contains('turn:turn.example.com:3478?transport=udp'));
    // Uzak açıklamalar BİRBİRİNİ TAMAMLAR. Teklifi kimin yaptığı GLARE kuralıyla
    // belirlenir (memberId sözlük sırası), "arayan" olmasıyla değil — mesh'te iki taraf
    // birbirini aynı anda keşfeder ve sabit bir başlatan yoktur. 'guest' < 'owner'
    // olduğu için burada teklifi aranan taraf yapar; WebRTC için rol farkı yoktur.
    expect(callerEngine.lastRemoteDescription?.type, 'offer');
    expect(calleeEngine.lastRemoteDescription?.type, 'answer');

    // 6) Kablo üzerinde protokol dizisi: karşılıklı duyuru → tek teklif → tek cevap.
    // (İkinci call_invite, aranan tarafın kendini tanıtmasıdır; roster böyle kurulur,
    // sunucu çağrı durumu TUTMAZ.)
    final nonIce = gateway.log.where((t) => t != 'ice_candidate').toList();
    expect(nonIce.where((t) => t == 'call_offer').length, 1,
        reason: 'birden fazla teklif = glare, bağlantı bozulur');
    expect(nonIce.where((t) => t == 'call_answer').length, 1);
    expect(nonIce.first, 'call_invite');
    expect(nonIce.indexOf('call_offer'), lessThan(nonIce.indexOf('call_answer')));
    // ICE her iki taraftan da aktı ve answer'DAN SONRA (protokol: offer→answer→ice).
    expect(gateway.log.where((t) => t == 'ice_candidate').length,
        greaterThanOrEqualTo(2));
    expect(gateway.log.indexOf('ice_candidate'),
        greaterThan(gateway.log.indexOf('call_answer')));

    // 7) Mikrofon susturma kontrolü motora yansır.
    await caller.controller.setMuted(true);
    expect(caller.controller.isMuted, isTrue);

    // 8) Arayan kapatır → call_end(hangup); her iki taraf ended + motor dispose.
    await caller.controller.hangup();
    await pumpEventQueue();

    expect(gateway.log.last, 'call_end');
    expect(caller.controller.state, CallState.ended);
    expect(caller.controller.endReason, 'hangup');
    expect(callee.controller.state, CallState.ended);
    expect(callee.controller.endReason, 'hangup');
    expect(callerEngine.disposed, isTrue);
    expect(calleeEngine.disposed, isTrue);

    // 9) DÜRÜSTLÜK/GÜVENLİK: sdp/candidate/jwt/TURN-credential ASLA loglanmadı.
    //    (SafeLog yalnız içeriksiz meta yayınlar.)
    expect(logs, isNotEmpty, reason: 'debugPrint yakalayıcı aktif olmalı');
    expect(logs.any((l) => l.contains('ws_call_offer_send')), isTrue,
        reason: 'offer gönderim yolu çalıştı ve yalnız içeriksiz meta loglandı');
    for (final line in logs) {
      expect(line.contains('FAKE_OFFER_SDP_MARKER'), isFalse, reason: 'sdp loglandı!');
      expect(line.contains('FAKE_ANSWER_SDP_MARKER'), isFalse, reason: 'sdp loglandı!');
      expect(line.contains('FAKE_ICE_CANDIDATE_MARKER'), isFalse,
          reason: 'candidate loglandı!');
      expect(line.contains('SECRET_JWT_MARKER'), isFalse, reason: 'jwt loglandı!');
      expect(line.contains('SECRET_TURN_CRED_MARKER'), isFalse,
          reason: 'TURN credential loglandı!');
    }

    caller.controller.dispose();
    callee.controller.dispose();
    await caller.socket.close();
    await callee.socket.close();
  });

  test('aranan reddeder → call_end(declined); arayan ended(declined)', () async {
    final gateway = _FakeGateway();
    final caller = _build(
        id: 'owner', gateway: gateway, engine: FakeRtcEngine(), roomId: roomId);
    final callee = _build(
        id: 'guest', gateway: gateway, engine: FakeRtcEngine(), roomId: roomId);

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();
    expect(callee.controller.state, CallState.ringing);

    callee.controller.decline();
    await pumpEventQueue();

    expect(callee.controller.state, CallState.ended);
    expect(callee.controller.endReason, 'declined');
    expect(caller.controller.state, CallState.ended);
    expect(caller.controller.endReason, 'declined');
    expect(gateway.log.contains('call_answer'), isFalse);

    caller.controller.dispose();
    callee.controller.dispose();
    await caller.socket.close();
    await callee.socket.close();
  });

  test('TURN yapılandırılmamış → çağrı zarifçe reddedilir (unsupported)', () async {
    final gateway = _FakeGateway();
    final engine = FakeRtcEngine();
    final caller = _build(
      id: 'owner',
      gateway: gateway,
      engine: engine,
      roomId: roomId,
      turnConfigured: false,
    );

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();

    // TURN yok → motor hiç başlatılmadı, çağrı unsupported ile sonlandı.
    expect(engine.initialized, isFalse);
    expect(caller.controller.state, CallState.ended);
    expect(caller.controller.endReason, 'unsupported');
    // TURN kontrolü davetten ÖNCE yapılır: kimsenin telefonu çalmaz, dolayısıyla
    // iptal bildirimi de gerekmez. Kabloya hiçbir çağrı sinyali çıkmaz — kullanıcı
    // yine de `unsupported` sebebiyle dürüstçe bilgilendirilir.
    expect(gateway.log.contains('call_invite'), isFalse);
    expect(gateway.log.contains('call_offer'), isFalse);
    expect(gateway.log.contains('call_end'), isFalse);

    caller.controller.dispose();
    await caller.socket.close();
  });

  test(
      'LOCAL PILOT: TURN yok + allowInsecureDirectIce → doğrudan ICE ile çağrı kurulur (Faz 6.16)',
      () async {
    final gateway = _FakeGateway();
    final callerEngine = FakeRtcEngine();
    final calleeEngine = FakeRtcEngine();
    final caller = _build(
      id: 'owner',
      gateway: gateway,
      engine: callerEngine,
      roomId: roomId,
      turnConfigured: false,
      allowInsecureDirectIce: true,
    );
    final callee = _build(
      id: 'guest',
      gateway: gateway,
      engine: calleeEngine,
      roomId: roomId,
      turnConfigured: false,
      allowInsecureDirectIce: true,
    );

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();
    expect(callee.controller.state, CallState.ringing);

    await callee.controller.accept();
    await pumpEventQueue();
    await pumpEventQueue();

    // Çağrı TURN'süz kuruldu; motor doğrudan (relay'siz) ICE ile başlatıldı.
    expect(caller.controller.state, CallState.active);
    expect(callee.controller.state, CallState.active);
    expect(callerEngine.policy, RtcIceTransportPolicy.all,
        reason: 'pilot fallback: relay yerine doğrudan ICE');
    expect(callerEngine.iceServers, isEmpty);

    // Üretim davranışı DEĞİŞMEDİ: bayrak kapalıyken unsupported (üstteki test).
    caller.controller.dispose();
    callee.controller.dispose();
    await caller.socket.close();
    await callee.socket.close();
  });

  // ── CONTRACT-ICE-BUFFER (üretimde yaşanan hata) ───────────────────────────
  //
  // Aranan taraf motoru YALNIZ accept() ile kurar; arayan ise adaylarını teklifin
  // hemen ardından yollar. Gerçek ölçüm (gateway logu 2026-08-16):
  //   offer 21:32:48.851 → ice ×4 21:32:48.9 → answer 21:32:51.719 (~3 sn insan gecikmesi)
  // Eski kod `_engine?.addRemoteCandidate(...)` diyordu; motor yokken aday SESSİZCE
  // düşüyordu. Aranan tarafta hiç uzak aday kalmayınca 'relay' politikasında arayanın
  // relay adresine TURN izni açılamıyor, coturn paketleri engelliyor, ICE tamamlanmıyor →
  // çağrı HER SEFERİNDE "bağlanıyor"da kalıyordu.
  test('KABUL GECİKİRSE arayanın ICE adayları KAYBOLMAZ (tamponlanır, accept sonrası uygulanır)',
      () async {
    final gateway = _FakeGateway();
    final callerEngine = FakeRtcEngine();
    final calleeEngine = FakeRtcEngine();

    final caller =
        _build(id: 'owner', gateway: gateway, engine: callerEngine, roomId: roomId);
    final callee =
        _build(id: 'guest', gateway: gateway, engine: calleeEngine, roomId: roomId);

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();

    // Aranan ÇALIYOR ama HENÜZ KABUL ETMEDİ → motoru yok.
    expect(callee.controller.state, CallState.ringing);

    // Bu aralıkta arayanın adayları gelir (gerçek hayatta hep böyle olur).
    caller.controller.signaling.sendIce(
      const RtcIceCandidate('candidate:1 1 UDP 2130706431 203.0.113.10 49230 typ relay',
              sdpMid: '0', sdpMLineIndex: 0)
          .encodeForWire(),
    );
    caller.controller.signaling.sendIce(
      const RtcIceCandidate('candidate:2 1 UDP 2130706430 203.0.113.10 49231 typ relay',
              sdpMid: '0', sdpMLineIndex: 0)
          .encodeForWire(),
    );
    await pumpEventQueue();

    // Kabul etmeden önce motora hiçbir şey uygulanmamış olmalı (motor yok).
    expect(calleeEngine.addedRemoteCandidates, isEmpty);

    // Kullanıcı geç kabul ediyor.
    await callee.controller.accept();
    await pumpEventQueue();
    await pumpEventQueue();

    // KRİTİK: tamponlanan adaylar motora AKTARILMIŞ olmalı — düşmemeli.
    expect(calleeEngine.addedRemoteCandidates.length, greaterThanOrEqualTo(2),
        reason: 'accept öncesi gelen adaylar düştü → ICE tamamlanamaz, çağrı bağlanmaz');
    final uygulanan =
        calleeEngine.addedRemoteCandidates.map((c) => c.candidate).toList();
    expect(uygulanan.any((c) => c.contains('49230')), isTrue);
    expect(uygulanan.any((c) => c.contains('49231')), isTrue);

    // Aday içerikleri ASLA loglanmaz (yalnız sayı).
    expect(logs.any((l) => l.contains('49230')), isFalse);
  });

  // ── CONTRACT-SDP-AUTH — teslim denetimi iddia 3 (uçtan uca) ──────────────────
  //
  // Birim testler (sdp_auth_test.dart) imzanın matematiğini kanıtlar. Buradakiler
  // CallController'ın o cevaba GERÇEKTEN uyduğunu kanıtlar: doğrulanamayan SDP
  // motora GİRMEZ ve çağrı kurulmaz.

  test('MITM: gateway SDP kurcalarsa çağrı KURULMAZ (motora girmez)', () async {
    final gateway = _FakeGateway()
      // Saldırgan kendi DTLS parmak izini yerleştiriyor.
      ..sdpTampering = (sdp) => sdp + r'a=fingerprint:sha-256 FF:EE:DD';
    final callerEngine = FakeRtcEngine();
    final calleeEngine = FakeRtcEngine();
    final caller =
        _build(id: 'owner', gateway: gateway, engine: callerEngine, roomId: roomId);
    final callee =
        _build(id: 'guest', gateway: gateway, engine: calleeEngine, roomId: roomId);

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();
    await callee.controller.accept();
    await pumpEventQueue();
    await pumpEventQueue();

    // KRİTİK: kurcalanmış SDP HİÇBİR tarafta setRemoteDescription'a ulaşmamalı.
    // (Teklifi kimin yaptığı glare kuralına göre belirlenir — bu test iki yönü de kapsar.)
    expect(callerEngine.lastRemoteDescription, isNull,
        reason: 'kurcalanmış SDP arayan tarafın motoruna girdi');
    expect(calleeEngine.lastRemoteDescription, isNull,
        reason: 'kurcalanmış SDP aranan tarafın motoruna girdi');
    expect(caller.controller.state, CallState.ended);
    expect(callee.controller.state, CallState.ended);

    // Doğrulanamayan peer KULLANICIYA bildirilmeli — sessiz düşüş, aktif MITM'i
    // sıradan bir ağ arızası gibi gösterir.
    final bildirilen = {
      ...caller.controller.unverifiedPeers,
      ...callee.controller.unverifiedPeers,
    };
    expect(bildirilen, isNotEmpty,
        reason: 'doğrulanamayan peer sessizce düşürüldü');
  });

  test('İMZASIZ RELAY: gateway sdpSig alanını düşürürse çağrı KURULMAZ', () async {
    final gateway = _SigDropGateway();
    final callerEngine = FakeRtcEngine();
    final calleeEngine = FakeRtcEngine();
    final caller =
        _build(id: 'owner', gateway: gateway, engine: callerEngine, roomId: roomId);
    final callee =
        _build(id: 'guest', gateway: gateway, engine: calleeEngine, roomId: roomId);

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();
    await callee.controller.accept();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(callerEngine.lastRemoteDescription, isNull,
        reason: 'imzasız SDP arayan tarafın motoruna girdi — geriye uyum sızıntısı');
    expect(calleeEngine.lastRemoteDescription, isNull,
        reason: 'imzasız SDP aranan tarafın motoruna girdi — geriye uyum sızıntısı');
    expect(callee.controller.state, CallState.ended);
  });

  test('DÜRÜST YOL kontrolü: kurcalama yokken çağrı normal kurulur', () async {
    final gateway = _FakeGateway();
    final callerEngine = FakeRtcEngine();
    final calleeEngine = FakeRtcEngine();
    final caller =
        _build(id: 'owner', gateway: gateway, engine: callerEngine, roomId: roomId);
    final callee =
        _build(id: 'guest', gateway: gateway, engine: calleeEngine, roomId: roomId);

    await caller.controller.invite(CallMediaKind.audio);
    await pumpEventQueue();
    await callee.controller.accept();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(callerEngine.lastRemoteDescription, isNotNull);
    expect(calleeEngine.lastRemoteDescription, isNotNull);
    expect(caller.controller.hasUnverifiedPeer, isFalse);
    expect(callee.controller.hasUnverifiedPeer, isFalse);
  });
}

/// CONTRACT-SDP-AUTH: imza alanını DÜŞÜREN gateway — "geriye uyum" sızıntısı testi.
/// Saldırgan imzayı silip istemciyi imzasız çalışmaya düşürebilseydi tüm koruma
/// anlamsız olurdu; bu yüzden istemci fail-closed'dır.
class _SigDropGateway extends _FakeGateway {
  @override
  void handle(String fromId, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['t'] == 'call_offer' || j['t'] == 'call_answer') {
      j.remove('sdpSig');
      super.handle(fromId, jsonEncode(j));
      return;
    }
    super.handle(fromId, raw);
  }
}
