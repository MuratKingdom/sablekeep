import 'dart:async';
import 'package:flutter/foundation.dart';

import '../api/http_token_gate_api.dart' show ApiException;
import '../api/token_gate_api.dart';
import '../safe_log.dart';
import '../ws/token_gate_socket.dart';
import 'call_auth.dart';
import 'call_roster.dart';
import 'call_signaling.dart';
import 'peer_session.dart';
import 'rtc_engine.dart';

/// Çağrı yaşam döngüsü (V2). Gözlemlenebilir durumlar UI'ya bağlanır.
enum CallState { idle, ringing, connecting, active, ended }

/// Çağrı yönü — arayan mı, aranan mı?
enum CallDirection { none, outgoing, incoming }

/// Sablekeep sesli/görüntülü çağrı orkestratörü — MESH.
///
/// MİMARİ: Her katılımcı çifti arasında AYRI bir peer bağlantısı kurulur (full mesh).
/// Ortada akışları birleştiren bir sunucu (SFU) YOKTUR — olsaydı sunucu sesi/görüntüyü
/// açabilirdi ve E2EE vaadi çökerdi. 1:1 çağrı bu yapının N=2 özel hâlidir; ayrı kod
/// yolu YOKTUR.
///
/// GÜVENLİK / Zero-Trace / DÜRÜSTLÜK (invariant #1/#7/#8/#9):
///  - Medya E2EE'dir (WebRTC DTLS-SRTP). Sunucu/gateway/TURN plaintext medyayı GÖREMEZ.
///  - iceTransportPolicy: relay → peer IP'leri gizli (TURN relay zorlanır).
///  - EPHEMERAL: SDP/ICE/medya persist EDİLMEZ; sdp/candidate ASLA loglanmaz.
///  - TURN yapılandırılmamışsa çağrı zarifçe reddedilir (reason: unsupported).
///  - DÜRÜSTLÜK: canlı çağrı karşı tarafça KAYDEDİLEBİLİR (engellenemez). UI kalıcı
///    "Bu çağrı karşı tarafça kaydedilebilir" bannerı gösterir; asla "kaydedilemez" denmez.
///  - Custom crypto YOK: DTLS-SRTP OS/WebRTC stack'inden gelir.
///  - CONTRACT-SDP-AUTH: DTLS parmak izini taşıyan SDP, uzun-ömürlü Ed25519 identity
///    key ile İMZALANIR ve alıcıda doğrulanır ([CallAuthenticator]). Doğrulanmayan
///    offer/answer İŞLENMEZ, o peer düşürülür — böylece gateway `a=fingerprint`
///    satırını değiştirip aktif MITM yapamaz. Şifreleme (DTLS-SRTP) zaten vardı;
///    eksik olan kimlik doğrulamasıydı ve burada kapanır (fail-closed, geriye uyum YOK).
///
/// GLARE: İki taraf aynı anda teklif ederse iki bağlantı kurulur ve ikisi de bozulur.
/// Çift başına teklifi KİMİN yapacağı [CallRoster.shouldOfferTo] ile deterministik
/// belirlenir (memberId sözlük sırası) — merkezî koordinasyon gerekmez.
class CallController extends ChangeNotifier {
  final CallSignaling signaling;
  final RtcEngine Function() engineFactory;
  final TokenGateApi api;
  final String roomId;
  final String selfMemberId;

  /// CONTRACT-SDP-AUTH: SDP'yi imzalar ve gelen SDP'nin imzasını doğrular.
  /// TrustStore'a kökleşir → metin yolunun güvendiği anahtarın AYNISI kullanılır.
  final CallAuthenticator auth;

  /// TURN kimlik bilgisi almak için member JWT — YALNIZ REST header'ında; ASLA loglanmaz.
  final String memberJwt;

  /// Faz 6.16 — YALNIZ LOCAL PILOT: TURN yoksa doğrudan (relay'siz) ICE'a izin ver.
  /// GÜVENLİK TAKASI (dürüstçe): peer IP'leri birbirine görünür — bu yüzden yalnız
  /// aynı-makine/adb pilot senaryosunda (AppConfig.isLocalPilot, kDebugMode kapılı)
  /// açılır. Üretimde DAİMA false → TURN yoksa çağrı 'unsupported' ile reddedilir.
  final bool allowInsecureDirectIce;

  /// Saat kaynağı. TURN kimliğinin süresi dolduğunda yenilenmesi ancak zamanı
  /// ilerletebilen bir testle kanıtlanabilir; üretimde [DateTime.now] kullanılır.
  final DateTime Function() clock;

  CallController({
    required this.signaling,
    required this.engineFactory,
    required this.api,
    required this.roomId,
    required this.selfMemberId,
    required this.auth,
    required this.memberJwt,
    this.allowInsecureDirectIce = false,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  CallState _state = CallState.idle;
  CallDirection _direction = CallDirection.none;
  CallMediaKind _media = CallMediaKind.audio;
  String? _endReason;

  StreamSubscription<CallSignal>? _sub;
  bool _accepted = false;
  bool _started = false;
  bool _muted = false;

  /// Hoparlör açık mı? Mikrofon susturmasından TAMAMEN ayrıdır.
  /// Görüntülü çağrıda varsayılan AÇIK (telefon kulağa götürülmez), seslide KAPALI
  /// (kulaklıktan çalar — mahremiyet: yanındaki kişi duymasın).
  bool _speakerphoneOn = false;

  /// Kamera açık mı? Kapatınca karşı taraf siyah kare alır ama SES akmaya devam eder
  /// (görüntülü çağrıyı sesliye düşürmek yerine görüntüyü geçici kesmek için).
  bool _videoEnabled = true;

  /// Peer başına yalıtılmış oturumlar. Mesh'in çekirdeği.
  final Map<String, PeerSession> _sessions = {};

  /// Çağrıdaki katılımcılar + kapasite + glare kuralı.
  late CallRoster _roster = CallRoster(
    selfMemberId: selfMemberId,
    maxParticipants: CallLimitsMobile.limitFor(video: false),
  );

  /// Oturum kurulmadan ÖNCE gelen adaylar peer başına burada bekler.
  /// (Aranan taraf motoru ancak kabul edince kurar; arayanın adayları o ana kadar gelir.)
  final Map<String, IceCandidateBuffer> _preSessionIce = {};

  /// Aranan tarafta kabul öncesi gelen teklifler (peer başına).
  /// CONTRACT-SDP-AUTH: imza SDP ile BİRLİKTE saklanır — doğrulama teklifin gerçekten
  /// kullanıldığı anda ([_answerTo]) yapılır. Erken doğrulamak, peer'ın `key_bundle`'ı
  /// henüz işlenmemişken gelen meşru bir teklifi haksız yere düşürürdü.
  final Map<String, _PendingOffer> _pendingOffers = {};

  /// CONTRACT-SDP-AUTH: imzası doğrulanamadığı için düşürülen peer'lar.
  /// UI bunu okuyup "bu katılımcı doğrulanamadı" der — sessizce düşürmek, kullanıcıya
  /// ağ hatası gibi görünür ve aktif MITM'i sıradan bir arıza sanmasına yol açar.
  final Set<String> _unverifiedPeers = {};

  /// TURN kimliği aynı çağrıdaki tüm peer bağlantılarınca paylaşılır.
  ///
  /// KISA ÖMÜRLÜDÜR (`ttlSec`, tipik 300 sn) ve bu denetleyici ODA boyunca yaşar.
  /// Bir kez alınıp sonsuza dek saklanırsa, odaya girdikten 5 dakika sonra başlatılan
  /// çağrı ÖLÜ kimlikle TURN'e gider; coturn reddeder, relay adayı üretilmez ve ekran
  /// sonsuza dek "bağlanıyor"da kalır (üretimde tam olarak bu yaşandı).
  TurnCredentials? _turn;

  /// Önbellekteki kimliğin ne zamana kadar kullanılabileceği (güvenlik payı düşülmüş).
  DateTime? _turnGecerliligiBitis;

  /// Alım başarısız olduğunda bir sonraki denemeden önce beklenecek an — her peer
  /// için arka arkaya istek yağdırmamak için.
  DateTime? _turnYenidenDenemeZamani;

  /// Kimlik ömrünün sonuna bu kadar kala yenilenir: çağrı kurulumu birkaç saniye
  /// sürer, tam sınırda alınan kimlik kurulum ortasında ölebilir.
  static const _turnGuvenlikPayi = Duration(seconds: 45);

  /// Alım hatasından sonraki bekleme (ağ geçici bozulduysa çağrı büsbütün ölmesin).
  static const _turnHataBeklemesi = Duration(seconds: 10);

  // ── Gözlemlenebilir durum ──
  CallState get state => _state;
  CallDirection get direction => _direction;
  CallMediaKind get media => _media;
  bool get isVideo => _media == CallMediaKind.video;
  bool get isIncoming => _direction == CallDirection.incoming;
  String? get endReason => _endReason;

  /// CONTRACT-SDP-AUTH: SDP imzası doğrulanamadığı için düşürülen katılımcılar.
  Set<String> get unverifiedPeers => Set.unmodifiable(_unverifiedPeers);

  /// Bu çağrıda en az bir katılımcının imzası doğrulanamadı mı?
  bool get hasUnverifiedPeer => _unverifiedPeers.isNotEmpty;
  bool get isMuted => _muted;

  /// Hoparlör açık mı (mikrofon durumundan bağımsız).
  bool get isSpeakerphoneOn => _speakerphoneOn;

  /// Kamera (giden görüntü) açık mı. Sesten bağımsızdır.
  bool get isVideoEnabled => _videoEnabled;

  /// Çağrıdaki diğer katılımcıların kimlikleri.
  List<String> get participants => _roster.peers.toList(growable: false);

  /// Kendisi dahil toplam katılımcı sayısı.
  int get participantCount => _roster.participantCount;

  /// Bu medya türü için katılımcı üst sınırı (UI metni buradan okur).
  int get participantLimit => _roster.maxParticipants;

  /// 1:1 uyumluluğu — tek peer varsa onun kimliği.
  String? get peerId => _sessions.isEmpty ? _roster.peers.firstOrNull : _sessions.keys.first;

  /// Herhangi bir peer'dan video geliyor mu?
  bool get remoteVideoAvailable =>
      _sessions.values.any((s) => s.remoteVideoAvailable);

  /// Yerel önizlemeyi sağlayan motor. SABİT tutulur.
  ///
  /// Neden alan: "ilk oturumun motoru" denseydi, gruba biri katılıp ayrıldığında
  /// hangi oturumun "ilk" olduğu DEĞİŞİR; önizleme her seferinde renderer'ı henüz
  /// kurulmamış başka bir motora atlar ve kullanıcı kendini arada göremez
  /// (cihaz testinde tam olarak bu yaşandı). Motor ancak kendi oturumu düşerse
  /// değişir. Tüm motorlar aynı paylaşılan kamerayı kullandığı için hangisinin
  /// seçildiği görüntüyü değiştirmez — sadece kararlılık kazandırır.
  RtcEngine? _previewEngine;

  /// UI yerel önizlemeyi buradan alır.
  /// (Çok katılımcılı ekran uzak görüntüleri [sessionFor] ile peer başına alır.)
  RtcEngine? get engine =>
      _previewEngine ?? _sessions.values.firstOrNull?.engine;

  /// Belirli bir peer'ın oturumu (çok katılımcılı UI için).
  PeerSession? sessionFor(String peerId) => _sessions[peerId];

  /// Gelen sinyalleri dinlemeye başlar. connect'ten sonra bir kez çağrılır.
  void start() {
    if (_started) return;
    _started = true;
    _sub = signaling.signals.listen(_onSignal);
  }

  void _set(CallState s) {
    if (_state == s) return;
    _state = s;
    SafeLog.event('call_state', {'roomId': roomId, 'state': s.name});
    notifyListeners();
  }

  // ── Arayan taraf ──

  /// Giden çağrı başlatır (audio/video).
  ///
  /// Odaya DUYURU yapılır (hedefsiz `call_invite`). Duyuruyu alan her üye kendini
  /// hedefli bir `call_invite` ile tanıtır; roster böyle kurulur — sunucu çağrı
  /// durumu TUTMAZ.
  Future<void> invite(CallMediaKind media) async {
    if (_state == CallState.ended) _resetForNextCall();
    if (_state != CallState.idle) return;
    _media = media;
    _direction = CallDirection.outgoing;
    // Görüntülü çağrıda telefon kulağa götürülmez → hoparlör; seslide kulaklık
    // (yanındaki kişi konuşmayı duymasın). Kullanıcı çağrı içinde değiştirebilir.
    _speakerphoneOn = media == CallMediaKind.video;
    _accepted = true; // arayan zaten kabul etmiş sayılır
    _roster = CallRoster(
      selfMemberId: selfMemberId,
      maxParticipants: CallLimitsMobile.limitFor(video: media == CallMediaKind.video),
    );
    _set(CallState.ringing);

    // CONTRACT-TURN: TURN yoksa çağrı HEMEN ve dürüstçe reddedilir — kullanıcı boşuna
    // çalan bir ekranda beklemesin. (Kontrol peer beklemeden burada yapılır; TURN
    // kimliği bir kez alınır ve tüm peer bağlantıları paylaşır.)
    final turn = await _resolveTurn();
    if (turn == null && !allowInsecureDirectIce) {
      // Henüz KİMSE davet edilmedi → kimsenin telefonu çalmadı → iptal bildirimi de
      // gerekmez. Sessizce değil, kullanıcıya `unsupported` sebebiyle dürüstçe kapanır.
      await _teardown('unsupported');
      return;
    }

    signaling.sendInvite(media); // hedefsiz duyuru
  }

  // ── Aranan taraf ──

  /// Gelen çağrıyı kabul eder: bilinen tüm peer'larla oturum kurar.
  Future<void> accept() async {
    if (_direction != CallDirection.incoming || _state != CallState.ringing) return;
    _accepted = true;

    // ODAYA DUYURU: çağrıdaki HERKES bizi keşfetsin. Yalnız bizi arayana cevap
    // verseydik, aynı çağrıdaki diğer katılımcılar bizden habersiz kalırdı ve mesh
    // eksik kurulurdu (A-B ve A-C kurulur, B-C hiç kurulmazdı). Sunucu çağrı durumu
    // tutmadığı için roster'ı istemciler bu duyurularla kurar.
    signaling.sendInvite(_media);

    for (final peer in _roster.peers) {
      await _ensureSession(peer);
    }
  }

  /// Gelen çağrıyı reddeder (reason: declined).
  void decline() {
    if (_direction != CallDirection.incoming || _state != CallState.ringing) return;
    signaling.sendEnd('declined');
    unawaited(_teardown('declined'));
  }

  // ── Ortak kontroller ──

  /// Çağrıyı TAMAMEN sonlandırır (tüm peer'lar).
  Future<void> hangup() async {
    if (_state == CallState.idle || _state == CallState.ended) return;
    signaling.sendEnd('hangup');
    await _teardown('hangup');
  }

  /// Mikrofonu susturur/açar — TÜM peer bağlantılarında.
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    for (final s in _sessions.values) {
      await s.engine.setMuted(muted);
    }
    notifyListeners();
  }

  /// Hoparlörü açar/kapatır — MİKROFONDAN BAĞIMSIZ.
  ///
  /// Ses yönlendirmesi cihaz genelinde bir ayardır; mesh'te peer başına ayrı ayrı
  /// uygulanması gerekmez (ve gerekseydi son çağrı diğerlerini ezerdi). Bu yüzden
  /// tek motora gönderilir — [switchCamera] ile aynı gerekçe.
  Future<void> setSpeakerphoneOn(bool on) async {
    _speakerphoneOn = on;
    final ilk = _sessions.values.firstOrNull;
    if (ilk != null) await ilk.engine.setSpeakerphoneOn(on);
    notifyListeners();
  }

  /// Kamerayı açar/kapatır — MİKROFON VE HOPARLÖRDEN BAĞIMSIZ.
  ///
  /// Track paylaşıldığı için tek motora uygulanır; değişiklik tüm peer'lara yansır.
  Future<void> setVideoEnabled(bool enabled) async {
    if (!isVideo) return; // sesli çağrıda kamera zaten yok
    _videoEnabled = enabled;
    final ilk = _sessions.values.firstOrNull;
    if (ilk != null) await ilk.engine.setVideoEnabled(enabled);
    notifyListeners();
  }

  /// Ön/arka kamera değiştirir (görüntülü çağrı).
  ///
  /// YALNIZ BİR motora gönderilir. Mesh'te peer başına ayrı motor vardır ama hepsi AYNI
  /// paylaşılan kamera track'ini kullanır (bkz. [LocalMediaSource]); her motora ayrı ayrı
  /// söylenseydi kamera peer sayısı kadar çevrilirdi — 3 peer'da üç kez dönüp yanlış
  /// kamerada kalırdı. Track paylaşıldığı için tek çevirme hepsinde görünür.
  Future<void> switchCamera() async {
    if (!isVideo) return;
    final ilk = _sessions.values.firstOrNull;
    if (ilk == null) return;
    await ilk.engine.switchCamera();
  }

  // ── İç akış ──

  /// Bir peer için oturum kurar (yoksa). Glare kuralına göre teklif eder ya da bekler.
  Future<PeerSession?> _ensureSession(String peerId) async {
    final mevcut = _sessions[peerId];
    if (mevcut != null) return mevcut;
    if (_state == CallState.ended) return null;

    final turn = await _resolveTurn();
    if (turn == null && !allowInsecureDirectIce) {
      // CONTRACT-TURN: TURN yok → çağrı dürüstçe reddedilir (unsupported).
      signaling.sendEnd('unsupported');
      await _teardown('unsupported');
      return null;
    }

    final engine = engineFactory();
    final session = PeerSession(peerId: peerId, engine: engine);
    _sessions[peerId] = session;

    try {
      return await _kurVeTeklifEt(session, peerId, turn);
    } on Object catch (_) {
      // Motor kurulumu patlarsa (native createPeerConnection/getUserMedia hatası)
      // yarım kurulmuş oturum haritada KALMAMALI: kalırsa mikrofon/kamera bu peer
      // için release edilmeden çağrı sonuna kadar açık durur ve kullanıcı sebebini
      // hiç öğrenmez. Yalnız BU peer düşürülür; mesh'in kalanı sürer.
      SafeLog.event('call_peer_setup_failed', {'roomId': roomId});
      signaling.sendEndTo(peerId, 'failed');
      await _dropPeer(peerId, 'failed');
      // Hata yukarı SIZDIRILMAZ: sızsaydı `accept()` döngüsü kalan peer'ları hiç
      // kurmazdı ve tek bozuk peer bütün grup çağrısını düşürürdü.
      return null;
    }
  }

  /// Motoru başlatır, bekleyen adayları/teklifi işler ve gerekiyorsa teklif eder.
  Future<PeerSession?> _kurVeTeklifEt(
    PeerSession session,
    String peerId,
    TurnCredentials? turn,
  ) async {
    final engine = session.engine;
    final video = _media == CallMediaKind.video;
    if (turn == null) {
      // LOCAL PILOT fallback: TURN'süz doğrudan ICE (host adayları). Peer IP görünür —
      // yalnız aynı-makine pilotu; içeriksiz olayla dürüstçe kayda geçer.
      SafeLog.event('call_direct_ice_local_pilot', {'roomId': roomId});
      await engine.initialize(
        enableVideo: video,
        iceServers: const [],
        iceTransportPolicy: RtcIceTransportPolicy.all,
        onLocalCandidate: (c) => _onLocalCandidate(peerId, c),
        onStateChange: (s) => _onRtcState(peerId, s),
        onRemoteStream: () => _onRemoteStream(peerId),
      );
    } else {
      await engine.initialize(
        enableVideo: video,
        iceServers: turn.iceServers
            .map((s) => RtcIceServer(urls: s.urls, username: s.username, credential: s.credential))
            .toList(growable: false),
        iceTransportPolicy: turn.iceTransportPolicy == 'relay'
            ? RtcIceTransportPolicy.relay
            : RtcIceTransportPolicy.all,
        onLocalCandidate: (c) => _onLocalCandidate(peerId, c),
        onStateChange: (s) => _onRtcState(peerId, s),
        onRemoteStream: () => _onRemoteStream(peerId),
      );
    }
    if (_muted) await engine.setMuted(true);
    // İlk başarılı motor önizleme kaynağı olur ve oturumu düşene dek DEĞİŞMEZ.
    _previewEngine ??= engine;
    // Kamera kapalıyken katılan peer bizi açık görmemeli (track paylaşılsa da
    // yeni motorun durumu yürürlükteki tercihi yansıtsın).
    if (!_videoEnabled) await engine.setVideoEnabled(false);
    // Ses yönlendirmesi cihaz genelindedir → yalnız İLK kurulan oturumda uygulanır.
    // Her peer için tekrar uygulansaydı kullanıcının çağrı sırasında yaptığı değişiklik
    // yeni katılan biri yüzünden varsayılana geri döner ve ses aniden kulaklığa kaçardı.
    if (_sessions.length == 1) {
      await engine.setSpeakerphoneOn(_speakerphoneOn);
    }

    // Oturum kurulmadan önce biriken adayları aktar.
    final erken = _preSessionIce.remove(peerId);
    if (erken != null) {
      for (final c in erken.drain()) {
        await session.addRemoteCandidate(c);
      }
    }

    // Bekleyen teklif varsa yanıtla; yoksa glare kuralına göre teklif et.
    final bekleyenTeklif = _pendingOffers.remove(peerId);
    if (bekleyenTeklif != null) {
      await _answerTo(session, bekleyenTeklif);
    } else if (_roster.shouldOfferTo(peerId)) {
      _set(CallState.connecting);
      final offer = await engine.createOffer();
      if (_state == CallState.ended) return session;
      // CONTRACT-SDP-AUTH: teklif, uzun-ömürlü identity key'imizle imzalanır.
      final sig = await auth.sign(
        roomId: roomId,
        to: peerId,
        kind: SdpKind.offer,
        sdp: offer.sdp,
      );
      if (_state == CallState.ended) return session;
      signaling.sendOfferTo(peerId, offer.sdp, sig);
    }
    return session;
  }

  Future<void> _answerTo(PeerSession session, _PendingOffer offer) async {
    // CONTRACT-SDP-AUTH: İMZA ÖNCE DOĞRULANIR. setRemoteDescription'dan sonra doğrulamak
    // işe yaramazdı: DTLS parmak izi o an motora girmiş olurdu.
    if (!await _verified(session.peerId, SdpKind.offer, offer.sdp, offer.sdpSig)) {
      return;
    }
    _set(CallState.connecting);
    await session.engine.setRemoteDescription(RtcSdp('offer', offer.sdp));
    await session.flushPendingCandidates();
    if (_state == CallState.ended) return;
    final answer = await session.engine.createAnswer();
    if (_state == CallState.ended) return;
    final sig = await auth.sign(
      roomId: roomId,
      to: session.peerId,
      kind: SdpKind.answer,
      sdp: answer.sdp,
    );
    if (_state == CallState.ended) return;
    signaling.sendAnswerTo(session.peerId, answer.sdp, sig);
  }

  /// CONTRACT-SDP-AUTH doğrulama kapısı. Başarısızsa peer DÜŞÜRÜLÜR ve `false` döner.
  ///
  /// Sebep olarak tel üzerinde 'failed' gider (protokol enum'ı sabittir), ama yerel
  /// [unverifiedPeers] kaydı UI'nın "bu çağrı doğrulanamadı" demesini sağlar — sessiz
  /// başarısızlık, gizli MITM'den ayırt edilemez ve kullanıcı yanılır.
  Future<bool> _verified(
      String peerId, SdpKind kind, String sdp, String sdpSig) async {
    final ok = await auth.verify(
      roomId: roomId,
      from: peerId,
      kind: kind,
      sdp: sdp,
      sdpSig: sdpSig,
    );
    if (ok) return true;
    // sdp/sdpSig ASLA loglanmaz; yalnız olayın kendisi.
    SafeLog.event('call_sdp_auth_failed', {'kind': kind.name});
    _unverifiedPeers.add(peerId);
    signaling.sendEndTo(peerId, 'failed');
    await _dropPeer(peerId, 'failed');
    return false;
  }

  /// Geçerli TURN kimliğini döner; süresi dolduysa (ya da dolmak üzereyse) YENİLER.
  Future<TurnCredentials?> _resolveTurn() async {
    final simdi = _now();

    // Elde hâlâ geçerli kimlik varsa onu kullan (aynı çağrının peer'ları paylaşsın).
    final bitis = _turnGecerliligiBitis;
    if (_turn != null && bitis != null && simdi.isBefore(bitis)) return _turn;

    // Az önce başarısız olduysa hemen tekrar deneme (istek yağmuru olmasın).
    final yenidenDeneme = _turnYenidenDenemeZamani;
    if (_turn == null && yenidenDeneme != null && simdi.isBefore(yenidenDeneme)) {
      return null;
    }

    try {
      final yeni = await api.getTurnCredentials(roomId: roomId, memberJwt: memberJwt);
      if (yeni == null) {
        // TURN yapılandırılmamış → çağrı 'unsupported' ile dürüstçe reddedilecek.
        _turnBasarisiz(simdi);
        return null;
      }
      _turn = yeni;
      _turnYenidenDenemeZamani = null;
      // Güvenlik payı ömürden büyükse yenilemeyi ömrün yarısına çek (negatif olmasın).
      final omur = Duration(seconds: yeni.ttlSec);
      final kullanilabilir =
          omur > _turnGuvenlikPayi ? omur - _turnGuvenlikPayi : omur ~/ 2;
      _turnGecerliligiBitis = simdi.add(kullanilabilir);
    } on ApiException {
      _turnBasarisiz(simdi);
    } on TimeoutException {
      _turnBasarisiz(simdi);
    }
    return _turn;
  }

  void _turnBasarisiz(DateTime simdi) {
    _turn = null;
    _turnGecerliligiBitis = null;
    _turnYenidenDenemeZamani = simdi.add(_turnHataBeklemesi);
  }

  /// Test edilebilirlik için saat tek noktadan okunur.
  DateTime _now() => clock();

  void _onLocalCandidate(String peerId, RtcIceCandidate candidate) {
    if (_state == CallState.ended) return;
    // candidate opak paketlenir; içerik ASLA loglanmaz. HEDEFLİ gönderilir —
    // mesh'te A'nın B için ürettiği aday C'ye gitmemelidir.
    signaling.sendIceTo(peerId, candidate.encodeForWire());
  }

  void _onRtcState(String peerId, RtcPeerState s) {
    final session = _sessions[peerId];
    switch (s) {
      case RtcPeerState.connected:
        session?.connected = true;
        if (_state != CallState.ended) _set(CallState.active);
        // AYRICA bildir: `_set` durum DEĞİŞMEDİĞİNDE erken çıkar. Mesh'te ilk peer
        // bağlanınca durum zaten `active` olur; sonraki peer'lar bağlandığında
        // `_set` sessizce döner ve o peer'ın döşemesi "bağlanıyor…" olarak DONAR.
        // Peer başına durum, çağrının toplam durumundan bağımsızdır.
        notifyListeners();
      case RtcPeerState.failed:
        // MESH DAYANIKLILIĞI: yalnız BU peer düşer, çağrının tamamı değil.
        signaling.sendEndTo(peerId, 'failed');
        unawaited(_dropPeer(peerId, 'failed'));
      case RtcPeerState.connecting:
      case RtcPeerState.closed:
        break;
    }
  }

  void _onRemoteStream(String peerId) {
    _sessions[peerId]?.remoteVideoAvailable = true;
    notifyListeners();
  }

  /// Tek bir peer'ı çağrıdan düşürür. Kalanlar DEVAM EDER; son peer da düşerse çağrı biter.
  Future<void> _dropPeer(String peerId, String reason) async {
    final session = _sessions.remove(peerId);
    // Önizlemeyi sağlayan motor gidiyorsa kalanlardan biri devralır.
    if (session != null && identical(session.engine, _previewEngine)) {
      _previewEngine = _sessions.values.firstOrNull?.engine;
    }
    _roster.remove(peerId);
    _preSessionIce.remove(peerId);
    _pendingOffers.remove(peerId);
    await session?.dispose();
    notifyListeners();
    if (_sessions.isEmpty && _roster.peers.isEmpty && _state != CallState.ended) {
      await _teardown(reason);
    }
  }

  Future<void> _onSignal(CallSignal s) async {
    switch (s) {
      case CallInviteSignal(:final from, :final media):
        await _onInvite(from, media);
      case CallOfferSignal(:final from, :final sdp, :final sdpSig):
        final session = _sessions[from];
        if (session != null) {
          await _answerTo(session, _PendingOffer(sdp, sdpSig));
        } else {
          // Henüz oturum yok (kabul edilmedi) — teklifi İMZASIYLA sakla, kabulde
          // doğrulanıp yanıtlanır.
          _pendingOffers[from] = _PendingOffer(sdp, sdpSig);
          if (!_roster.contains(from) && _state == CallState.ringing) _roster.add(from);
        }
      case CallAnswerSignal(:final from, :final sdp, :final sdpSig):
        final session = _sessions[from];
        if (session == null) return;
        // CONTRACT-SDP-AUTH: yanıtın imzası setRemoteDescription'dan ÖNCE doğrulanır.
        if (!await _verified(from, SdpKind.answer, sdp, sdpSig)) return;
        _set(CallState.connecting);
        await session.engine.setRemoteDescription(RtcSdp('answer', sdp));
        await session.flushPendingCandidates();
      case IceCandidateSignal(:final from, :final candidate):
        final decoded = RtcIceCandidate.decodeFromWire(candidate);
        final session = _sessions[from];
        if (session != null) {
          await session.addRemoteCandidate(decoded);
        } else {
          // Oturum henüz yok → PEER BAŞINA tamponla (düşürme).
          (_preSessionIce[from] ??= IceCandidateBuffer()).add(decoded);
        }
      case CallEndSignal(:final from, :final reason):
        // Tek peer'ın ayrılması çağrının tamamını bitirmez (mesh).
        if (_sessions.containsKey(from) || _roster.contains(from)) {
          await _dropPeer(from, reason);
        } else if (_sessions.isEmpty && _roster.peers.isEmpty) {
          await _teardown(reason);
        }
    }
  }

  Future<void> _onInvite(String from, CallMediaKind media) async {
    // CONTRACT-SDP-AUTH: imzası bir kez doğrulanamamış peer bu odada TEKRAR
    // çağıramaz. Aksi hâlde saldırgan davet döngüsüne girer; kullanıcı sürekli çalan
    // telefonu bir noktada kabul eder ve koruma pratikte aşınır.
    if (_unverifiedPeers.contains(from)) {
      signaling.sendEndTo(from, 'failed');
      return;
    }
    if (_state == CallState.ended) _resetForNextCall();

    if (_state == CallState.idle) {
      // Gelen çağrı: çal, kullanıcı kabul edene kadar oturum kurma.
      _media = media;
      _direction = CallDirection.incoming;
      _speakerphoneOn = media == CallMediaKind.video;
      _roster = CallRoster(
        selfMemberId: selfMemberId,
        maxParticipants: CallLimitsMobile.limitFor(video: media == CallMediaKind.video),
      );
      _roster.add(from);
      _set(CallState.ringing);
      // Kendini tanıt: arayan roster'ını böyle kurar (sunucu çağrı durumu tutmaz).
      signaling.sendInviteTo(from, media);
      return;
    }

    // Zaten çağrıdayız: yeni katılan biri duyuru yaptı.
    if (_roster.contains(from)) return; // duplike duyuru
    if (!_roster.add(from)) {
      // KAPASİTE DOLU — sessizce yutma, açıkça reddet (kullanıcı neden giremediğini bilsin).
      SafeLog.event('call_capacity_reached', {'roomId': roomId, 'limit': _roster.maxParticipants});
      signaling.sendEndTo(from, 'busy');
      return;
    }
    // Kendini tanıt ki karşı taraf da bizi roster'ına eklesin.
    signaling.sendInviteTo(from, _media);
    if (_accepted) await _ensureSession(from);
    notifyListeners();
  }

  Future<void> _teardown(String reason) async {
    if (_state == CallState.ended) return;
    _endReason = reason;
    _accepted = false;
    _pendingOffers.clear();
    for (final b in _preSessionIce.values) {
      b.clear();
    }
    _preSessionIce.clear();
    final oturumlar = List<PeerSession>.of(_sessions.values);
    _sessions.clear();
    _previewEngine = null;
    _roster.clear();
    // EPHEMERAL: medya/bağlantı serbest bırakılır (hiçbir iz kalmaz).
    for (final s in oturumlar) {
      await s.dispose();
    }
    _set(CallState.ended);
  }

  void _resetForNextCall() {
    _direction = CallDirection.none;
    _media = CallMediaKind.audio;
    _endReason = null;
    _accepted = false;
    _muted = false;
    _videoEnabled = true;
    _pendingOffers.clear();
    // CONTRACT-SDP-AUTH: _unverifiedPeers BİLEREK temizlenmez. "Bu odada bir katılımcı
    // doğrulanamadı" güvenlik olgusudur; sonraki çağrı denemesinde silinseydi, arayan
    // tarafın tekrar tekrar davet göndermesi kaydı sıfırlar ve kullanıcı MITM uyarısını
    // hiç göremezdi. Kayıt oda oturumu boyunca yaşar (dispose'da gider).
    _preSessionIce.clear();
    _sessions.clear();
    _previewEngine = null;
    _roster.clear();
    _state = CallState.idle;
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    for (final s in _sessions.values) {
      unawaited(s.dispose());
    }
    _sessions.clear();
    super.dispose();
  }
}

/// CONTRACT-SDP-AUTH: kabul öncesi bekleyen teklif — SDP ve imzası AYRILMAZ.
/// İkisini ayrı map'lerde tutmak, birinin temizlenip diğerinin kalması gibi bir
/// durumda imzasız bir SDP'nin işlenmesine kapı aralardı.
class _PendingOffer {
  final String sdp;
  final String sdpSig;
  const _PendingOffer(this.sdp, this.sdpSig);
}
