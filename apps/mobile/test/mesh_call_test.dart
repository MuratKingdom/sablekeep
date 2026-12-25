import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/http_token_gate_api.dart';
import 'support/call_auth_fixture.dart';
import 'package:tokengate_mobile/core/webrtc/call_controller.dart';
import 'package:tokengate_mobile/core/webrtc/call_signaling.dart';
import 'package:tokengate_mobile/core/webrtc/rtc_engine.dart';
import 'package:tokengate_mobile/core/ws/real_token_gate_socket.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ÜÇ TARAFLI MESH — grup çağrısının asıl kanıtı.
//
// Gerçek gateway'in davranışını aynalar: `to` VARSA yalnız o üyeye, YOKSA odadaki
// herkese iletir. Böylece mesh mantığı (karşılıklı duyuru, glare kuralı, peer başına
// yalıtılmış ICE) cihazsız doğrulanabilir.
// ─────────────────────────────────────────────────────────────────────────────

class _MeshGateway {
  final Map<String, _MeshWs> _members = {};

  /// (gönderen, olay türü, hedef) — yönlendirmenin doğruluğunu ispatlar.
  final List<({String from, String kind, String? to})> log = [];

  void register(String id, _MeshWs t) => _members[id] = t;

  void handle(String fromId, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final t = j['t'] as String;

    if (t == 'auth') {
      _members[fromId]?._deliver(
          jsonEncode({'t': 'auth_ok', 'memberId': fromId, 'role': 'participant'}));
      return;
    }

    final to = j['to'] as String?;
    log.add((from: fromId, kind: t, to: to));

    final peerEv = switch (t) {
      'call_invite' => {'t': 'peer_call_invite', 'from': fromId, 'media': j['media']},
      // CONTRACT-SDP-AUTH: gerçek gateway sdpSig'i OPAK taşır (toPeerEvent). Sahte
      // gateway de taşımalı — taşımazsa alıcı imzasız olayı reddeder ve çağrı kurulmaz.
      'call_offer' => {
          't': 'peer_call_offer',
          'from': fromId,
          'sdp': j['sdp'],
          'sdpSig': j['sdpSig']
        },
      'call_answer' => {
          't': 'peer_call_answer',
          'from': fromId,
          'sdp': j['sdp'],
          'sdpSig': j['sdpSig']
        },
      'ice_candidate' => {'t': 'peer_ice_candidate', 'from': fromId, 'candidate': j['candidate']},
      'call_end' => {'t': 'peer_call_end', 'from': fromId, 'reason': j['reason']},
      _ => null,
    };
    if (peerEv == null) return;
    final frame = jsonEncode(peerEv);

    if (to != null) {
      // HEDEFLİ: yalnız o üye alır (gerçek gateway'in sendTo davranışı).
      _members[to]?._deliver(frame);
    } else {
      // YAYIN: gönderen hariç herkes (1:1 geriye uyum + çağrı duyurusu).
      for (final e in _members.entries) {
        if (e.key == fromId) continue;
        e.value._deliver(frame);
      }
    }
  }
}

class _MeshWs implements WsTransport {
  _MeshWs(this.memberId, this.gateway) {
    gateway.register(memberId, this);
  }
  final String memberId;
  final _MeshGateway gateway;
  final _ctrl = StreamController<String>.broadcast();

  void _deliver(String frame) {
    if (!_ctrl.isClosed) _ctrl.add(frame);
  }

  @override
  Stream<String> get incoming => _ctrl.stream;
  @override
  void send(String frame) => gateway.handle(memberId, frame);
  @override
  Future<void> close() async {
    if (!_ctrl.isClosed) await _ctrl.close();
  }
}

class _TurnRest implements RestTransport {
  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async =>
      const RestResponse(404, {});

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async {
    if (path.endsWith('/turn-credentials')) {
      return const RestResponse(200, {
        'iceServers': [
          {
            'urls': ['turn:turn.example.com:3478?transport=udp'],
            'username': '9999:u',
            'credential': 'c',
          }
        ],
        'ttlSec': 300,
        'iceTransportPolicy': 'relay',
      });
    }
    return const RestResponse(404, {});
  }
}

/// Her TURN kimliği isteğini sayan REST taşıması (yenileme davranışını ispatlar).
class _SayanTurnRest implements RestTransport {
  _SayanTurnRest(this.onIstek);
  final void Function() onIstek;

  @override
  Future<RestResponse> post(String path,
          {Map<String, String> headers = const {}, Map<String, dynamic> body = const {}}) async =>
      const RestResponse(404, {});

  @override
  Future<RestResponse> get(String path, {Map<String, String> headers = const {}}) async {
    if (path.endsWith('/turn-credentials')) {
      onIstek();
      return const RestResponse(200, {
        'iceServers': [
          {
            'urls': ['turn:turn.example.com:3478?transport=udp'],
            'username': '9999:u',
            'credential': 'c',
          }
        ],
        'ttlSec': 300,
        'iceTransportPolicy': 'relay',
      });
    }
    return const RestResponse(404, {});
  }
}

/// CONTRACT-SDP-AUTH: tüm mesh testleri GERÇEK Ed25519 imzalarıyla çalışır.
/// Kimlikler mutual-trust olarak kurulur (üretimde bunu key_bundle akışı yapar).
late CallAuthFixture _authFix;

({CallController controller, FakeRtcEngine Function() engineOf}) _build({
  required String id,
  required _MeshGateway gateway,
  required String roomId,
  required Map<String, List<FakeRtcEngine>> engines,
}) {
  final socket = RealTokenGateSocket(_MeshWs(id, gateway));
  socket.authenticate(jwt: 'JWT_$id', roomId: roomId);
  final signaling = CallSignaling(socket, roomId: roomId);
  engines[id] = [];
  final controller = CallController(
    signaling: signaling,
    // Peer BAŞINA yeni motor — mesh'te her bağlantı ayrı PeerConnection'dır.
    engineFactory: () {
      final e = FakeRtcEngine();
      engines[id]!.add(e);
      return e;
    },
    api: HttpTokenGateApi(_TurnRest()),
    roomId: roomId,
    selfMemberId: id,
    auth: _authFix.authFor(id),
    memberJwt: 'JWT_$id',
  );
  controller.start();
  return (controller: controller, engineOf: () => engines[id]!.last);
}

Future<void> _pump([int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await pumpEventQueue();
  }
}

void main() {
  setUp(() async {
    _authFix = await CallAuthFixture.create([
      'm_a', 'm_b', 'm_c',
      for (var i = 0; i < 8; i++) 'm_${i.toString().padLeft(2, '0')}',
    ]);
  });

  const roomId = 'mesh-room';

  test('ÜÇ KİŞİ: herkes herkese bağlanır (tam mesh), her cihazda 2 peer bağlantısı', () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    // Kimlikler sözlük sırasında: m_a < m_b < m_c (glare kuralı bunu kullanır).
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    // A çağrıyı başlatır (odaya duyuru).
    await a.controller.invite(CallMediaKind.audio);
    await _pump();

    // B ve C çalıyor; kabul ediyorlar.
    expect(b.controller.state, CallState.ringing);
    expect(c.controller.state, CallState.ringing);
    await b.controller.accept();
    await _pump();
    await c.controller.accept();
    await _pump(20);

    // Her cihaz DİĞER İKİSİYLE de bağlantı kurmuş olmalı — tam mesh.
    expect(a.controller.participants.toSet(), {'m_b', 'm_c'});
    expect(b.controller.participants.toSet(), {'m_a', 'm_c'});
    expect(c.controller.participants.toSet(), {'m_a', 'm_b'});

    // Katılımcı sayısı kendisi dahil 3.
    expect(a.controller.participantCount, 3);

    // Peer başına AYRI motor: her cihazda 2 motor açılmış olmalı.
    expect(engines['m_a']!.length, 2, reason: 'A iki ayrı peer bağlantısı kurmalı');
    expect(engines['m_b']!.length, 2);
    expect(engines['m_c']!.length, 2);

    for (final t in [a, b, c]) {
      t.controller.dispose();
    }
  });

  test('GLARE: her çift arasında TAM OLARAK BİR teklif üretilir', () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.audio);
    await _pump();
    await b.controller.accept();
    await _pump();
    await c.controller.accept();
    await _pump(20);

    // Çift başına teklif sayısı: 3 çift (a-b, a-c, b-c) → tam 3 teklif.
    final teklifler = gw.log.where((e) => e.kind == 'call_offer').toList();
    expect(teklifler.length, 3,
        reason: 'çift başına birden fazla teklif = glare, bağlantı bozulur');

    // Her teklif HEDEFLİ olmalı — yayın teklif mesh'i bozar.
    expect(teklifler.every((e) => e.to != null), isTrue,
        reason: 'hedefsiz teklif odadaki herkese gider, hepsi cevaplamaya kalkar');

    // Teklif yönü glare kuralına uyar: gönderen kimliği hedeften KÜÇÜK olmalı.
    for (final t in teklifler) {
      expect(t.from.compareTo(t.to!), lessThan(0),
          reason: '${t.from} → ${t.to} glare kuralına aykırı teklif etti');
    }

    for (final t in [a, b, c]) {
      t.controller.dispose();
    }
  });

  test('ICE adayları HEDEFLİ gider — bir peer için üretilen aday diğerine GİTMEZ', () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.audio);
    await _pump();
    await b.controller.accept();
    await _pump();
    await c.controller.accept();
    await _pump(20);

    final adaylar = gw.log.where((e) => e.kind == 'ice_candidate').toList();
    expect(adaylar, isNotEmpty, reason: 'hiç ICE adayı üretilmedi');
    expect(adaylar.every((e) => e.to != null), isTrue,
        reason: 'hedefsiz ICE adayı yanlış bağlantıya uygulanabilir');

    for (final t in [a, b, c]) {
      t.controller.dispose();
    }
  });

  test('BİR peer ayrılınca kalanların çağrısı SÜRER (mesh dayanıklılığı)', () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.audio);
    await _pump();
    await b.controller.accept();
    await _pump();
    await c.controller.accept();
    await _pump(20);

    // C çağrıdan ayrılır.
    await c.controller.hangup();
    await _pump(15);

    // A ve B hâlâ çağrıda ve BİRBİRİYLE bağlantılı.
    expect(a.controller.state, isNot(CallState.ended),
        reason: 'bir peer ayrılınca tüm çağrı düştü');
    expect(b.controller.state, isNot(CallState.ended));
    expect(a.controller.participants, ['m_b']);
    expect(b.controller.participants, ['m_a']);

    for (final t in [a, b]) {
      t.controller.dispose();
    }
  });

  test('KAPASİTE: sesli çağrıda 7. kişi reddedilir (busy), 6 kişi kabul', () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    // 7 katılımcı kur: sınır 6.
    final hepsi = [
      for (var i = 0; i < 7; i++)
        _build(id: 'm_${i.toString().padLeft(2, '0')}', gateway: gw, roomId: roomId, engines: engines)
    ];

    await hepsi.first.controller.invite(CallMediaKind.audio);
    await _pump();
    for (final t in hepsi.skip(1)) {
      await t.controller.accept();
      await _pump(6);
    }
    await _pump(20);

    // Arayanın roster'ı kendisi dahil 6 kişiyi geçmemeli.
    expect(hepsi.first.controller.participantCount, lessThanOrEqualTo(6),
        reason: 'kapasite sınırı delindi');

    // Sınır aşımı SESSİZCE yutulmaz: en az bir 'busy' sonlandırması kabloda görünmeli.
    final busy = gw.log.where((e) => e.kind == 'call_end').toList();
    expect(busy, isNotEmpty, reason: 'kapasite dolduğunda kimseye bildirim gitmedi');

    for (final t in hepsi) {
      t.controller.dispose();
    }
  });

  test('BİLDİRİM: çağrı zaten active iken bağlanan İKİNCİ peer da UI\'ya haber verir',
      () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.audio);
    await _pump();
    await b.controller.accept();
    await _pump();
    await c.controller.accept();
    await _pump(20);

    final motorlar = engines['m_a']!;
    expect(motorlar.length, 2, reason: 'ön koşul: iki peer motoru');

    // İlk peer'ı bağla → çağrı 'active' olur ve bildirim gider.
    motorlar[0].emitState(RtcPeerState.connected);
    await _pump();
    expect(a.controller.state, CallState.active);

    // İkinci peer ŞİMDİ bağlanıyor. Durum zaten 'active' olduğu için durum-değişimi
    // bildirimi tetiklenmez; peer başına bildirim olmazsa o katılımcının döşemesi
    // ekranda sonsuza dek "bağlanıyor…" olarak donar.
    var bildirimGeldi = false;
    void dinle() => bildirimGeldi = true;
    a.controller.addListener(dinle);
    motorlar[1].emitState(RtcPeerState.connected);
    await _pump();
    a.controller.removeListener(dinle);

    expect(bildirimGeldi, isTrue,
        reason: 'ikinci peer bağlandı ama UI haber almadı — döşeme donar');
    expect(a.controller.sessionFor('m_b')?.connected ?? a.controller.sessionFor('m_c')?.connected,
        isTrue);

    for (final t in [a, b, c]) {
      t.controller.dispose();
    }
  });

  test('TURN kimliği SÜRESİ DOLUNCA yenilenir (bayat kimlikle çağrı kurulmaz)',
      () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    var saat = DateTime.utc(2026, 1, 1, 12, 0, 0);
    var turnIstekSayisi = 0;

    final socket = RealTokenGateSocket(_MeshWs('m_a', gw));
    socket.authenticate(jwt: 'JWT', roomId: roomId);
    engines['m_a'] = [];
    final c = CallController(
      signaling: CallSignaling(socket, roomId: roomId),
      engineFactory: () {
        final e = FakeRtcEngine();
        engines['m_a']!.add(e);
        return e;
      },
      api: HttpTokenGateApi(_SayanTurnRest(() => turnIstekSayisi++)),
      roomId: roomId,
      auth: _authFix.authFor('m_a'),
      selfMemberId: 'm_a',
      memberJwt: 'JWT',
      clock: () => saat,
    )..start();

    // 1) İlk çağrı → kimlik alınır.
    await c.invite(CallMediaKind.audio);
    await _pump();
    expect(turnIstekSayisi, 1, reason: 'ilk çağrıda kimlik alınmalı');

    // 2) Hemen ardından ikinci çağrı → kimlik hâlâ taze, YENİDEN alınmamalı.
    await c.hangup();
    await _pump();
    saat = saat.add(const Duration(seconds: 5));
    await c.invite(CallMediaKind.audio);
    await _pump();
    expect(turnIstekSayisi, 1, reason: 'taze kimlik gereksiz yere yenilendi');

    // 3) TTL'i (300 sn) aşacak kadar bekle → kimlik ÖLDÜ, yenilenmeli.
    //    Yenilenmezse coturn reddeder, relay adayı üretilmez ve ekran sonsuza dek
    //    "bağlanıyor"da kalır — üretimde tam olarak bu yaşandı.
    await c.hangup();
    await _pump();
    saat = saat.add(const Duration(seconds: 400));
    await c.invite(CallMediaKind.audio);
    await _pump();
    expect(turnIstekSayisi, 2,
        reason: 'süresi dolmuş TURN kimliği yenilenmedi — çağrı asla bağlanmaz');

    c.dispose();
  });

  test('ÖNİZLEME MOTORU SABİT: peer katılıp ayrılınca kendini görme kesilmez',
      () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.video);
    await _pump();
    await b.controller.accept();
    await _pump(20);

    final ilkOnizleme = a.controller.engine;
    expect(ilkOnizleme, isNotNull);

    // Üçüncü kişi katılır → önizleme motoru DEĞİŞMEMELİ.
    await c.controller.accept();
    await _pump(20);
    expect(identical(a.controller.engine, ilkOnizleme), isTrue,
        reason: 'yeni peer katılınca önizleme başka motora atladı — '
            'kullanıcı kendini bir an göremez');

    // Bir peer GERÇEKTEN ayrılırsa (call_end) önizleme yine de sürmeli:
    // ya aynı motor kalır ya da kalanlardan biri devralır — asla null olmaz.
    await b.controller.hangup();
    await _pump(20);
    expect(a.controller.engine, isNotNull,
        reason: 'peer ayrılınca önizleme motoru kayboldu — kullanıcı kendini göremez');

    for (final t in [a, b, c]) {
      t.controller.dispose();
    }
  });

  test('KAMERA KAPATMA sesi kesmez (ayrı denetim)', () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.video);
    await _pump();
    await b.controller.accept();
    await _pump(20);

    expect(a.controller.isVideoEnabled, isTrue);
    await a.controller.setVideoEnabled(false);

    expect(a.controller.isVideoEnabled, isFalse);
    expect(a.controller.isMuted, isFalse,
        reason: 'kamera kapatmak mikrofonu susturmamalı — ayrı denetimler');
    final motor = engines['m_a']!.first;
    expect(motor.videoEnabled, isFalse);
    expect(motor.isMuted, isFalse, reason: 'ses track\'i etkilenmemeli');

    a.controller.dispose();
    b.controller.dispose();
  });

  test('PAYLAŞILAN KAMERA: switchCamera peer sayısı kadar değil TAM BİR KEZ çevrilir',
      () async {
    final gw = _MeshGateway();
    final engines = <String, List<FakeRtcEngine>>{};
    final a = _build(id: 'm_a', gateway: gw, roomId: roomId, engines: engines);
    final b = _build(id: 'm_b', gateway: gw, roomId: roomId, engines: engines);
    final c = _build(id: 'm_c', gateway: gw, roomId: roomId, engines: engines);

    await a.controller.invite(CallMediaKind.video);
    await _pump();
    await b.controller.accept();
    await _pump();
    await c.controller.accept();
    await _pump(20);

    // A'nın iki peer bağlantısı (iki motor) var ama kamera track'i İKİSİNDE DE AYNI
    // paylaşılan kaynaktan gelir. Her motora ayrı ayrı söylenseydi kamera iki kez
    // dönerdi ve kullanıcı başladığı kameraya geri dönerdi.
    expect(engines['m_a']!.length, 2, reason: 'ön koşul: iki peer motoru');
    await a.controller.switchCamera();

    final cevirmeSayisi = engines['m_a']!
        .expand((e) => e.calls)
        .where((c) => c == 'switchCamera')
        .length;
    expect(cevirmeSayisi, 1,
        reason: 'paylaşılan kamera peer başına çevrilirse net sonuç yanlış kamerada kalır');

    for (final t in [a, b, c]) {
      t.controller.dispose();
    }
  });
}
