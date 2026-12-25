import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';

/// WebRTC medya motoru soyutlaması (V2 — 1:1 sesli/görüntülü çağrı).
///
/// AMAÇ: CallController + CallSignaling'i CİHAZSIZ unit-test edilebilir kılmak.
/// Gerçek WebRTC (DTLS-SRTP, ICE, medya) yalnız [FlutterWebrtcRtcEngine] içinde;
/// testte [FakeRtcEngine]. Bu dosya `package:flutter_webrtc`'e BAĞIMLI DEĞİLDİR.
///
/// GÜVENLİK / Zero-Trace:
///  - Medya uçtan uca DTLS-SRTP ile şifrelenir; sunucu/gateway/TURN plaintext medyayı
///    GÖREMEZ (invariant #1/#7). TURN yalnız şifreli SRTP'yi forward eder.
///  - `iceTransportPolicy: relay` → yalnız TURN relay adayları; peer IP'leri gizlenir.
///  - Çağrılar EPHEMERAL: SDP/ICE/medya hiçbir yerde persist EDİLMEZ; sdp/candidate loglanmaz.
///  - Custom crypto YOK (invariant #9): DTLS-SRTP tarayıcı/OS stack'inden gelir.

/// ICE taşıma politikası. Gizlilik için üretimde daima [relay].
enum RtcIceTransportPolicy { relay, all }

/// Peer bağlantı durumu (flutter_webrtc RTCPeerConnectionState eşlemesi).
enum RtcPeerState { connecting, connected, failed, closed }

/// Tek bir STUN/TURN sunucusu (efemer kimlik bilgisiyle).
/// username/credential SECRET'tir → ASLA loglanmaz.
class RtcIceServer {
  final List<String> urls;
  final String? username;
  final String? credential;
  const RtcIceServer({required this.urls, this.username, this.credential});

  /// flutter_webrtc `iceServers` yapılandırma haritası.
  Map<String, dynamic> toConfigMap() => {
        'urls': urls,
        if (username != null) 'username': username,
        if (credential != null) 'credential': credential,
      };
}

/// Oturum açıklaması (SDP). `sdp` OPAK sinyalizasyondur → ASLA loglanmaz.
class RtcSdp {
  final String type; // 'offer' | 'answer'
  final String sdp;
  const RtcSdp(this.type, this.sdp);
}

/// ICE adayı. Kablo üzerinde CONTRACT-SIGNALING tek bir `candidate:string` taşır;
/// bu yüzden sdpMid/sdpMLineIndex OPAK JSON olarak paketlenir (gateway incelemez).
class RtcIceCandidate {
  final String candidate;
  final String? sdpMid;
  final int? sdpMLineIndex;
  const RtcIceCandidate(this.candidate, {this.sdpMid, this.sdpMLineIndex});

  /// CONTRACT-SIGNALING `ice_candidate.candidate` (<=4000) için opak JSON paket.
  String encodeForWire() => jsonEncode({
        'candidate': candidate,
        if (sdpMid != null) 'sdpMid': sdpMid,
        if (sdpMLineIndex != null) 'sdpMLineIndex': sdpMLineIndex,
      });

  /// Peer'dan gelen opak `candidate` string'ini çözer. Bozuk veri → boş aday.
  static RtcIceCandidate decodeFromWire(String wire) {
    try {
      final j = jsonDecode(wire);
      if (j is! Map<String, dynamic>) return RtcIceCandidate(wire);
      return RtcIceCandidate(
        j['candidate'] as String? ?? '',
        sdpMid: j['sdpMid'] as String?,
        sdpMLineIndex: j['sdpMLineIndex'] as int?,
      );
    } on FormatException {
      return RtcIceCandidate(wire);
    }
  }
}

typedef RtcIceCandidateCallback = void Function(RtcIceCandidate candidate);
typedef RtcStateCallback = void Function(RtcPeerState state);
typedef RtcRemoteStreamCallback = void Function();

/// WebRTC motoru sözleşmesi. Concrete impl device gerektirir; fake etmez.
/// Motor hazır olmadan gelen uzak ICE adaylarını tutar.
///
/// NEDEN VAR (üretimde yaşandı): Aranan tarafta WebRTC motoru yalnız kullanıcı çağrıyı
/// KABUL edince kurulur; arayan ise adaylarını teklifin hemen ardından yollar. Aradaki
/// insan gecikmesinde gelen adaylar eskiden sessizce düşüyordu (`_engine?.add...`).
/// Sonuç: aranan tarafın hiç uzak adayı olmuyor → `relay` politikasında arayanın relay
/// adresine TURN izni açılamıyor → coturn gelen paketleri engelliyor → ICE hiç tamamlanmıyor.
/// Çağrı "bağlanıyor"da kalıyordu.
///
/// Sınırlıdır: bozuk/kötü niyetli bir peer sonsuz aday yollayarak belleği şişiremez.
class IceCandidateBuffer {
  IceCandidateBuffer({this.maxSize = 64});

  /// Üst sınır — aşılınca EN ESKİ aday düşer (yeniler daha alakalıdır).
  final int maxSize;
  final List<RtcIceCandidate> _items = [];

  int get length => _items.length;

  void add(RtcIceCandidate c) {
    _items.add(c);
    while (_items.length > maxSize) {
      _items.removeAt(0);
    }
  }

  /// Tamponu boşaltıp adayları SIRAYLA döner. İkinci çağrı boş liste verir.
  List<RtcIceCandidate> drain() {
    final out = List<RtcIceCandidate>.unmodifiable(_items);
    _items.clear();
    return out;
  }

  /// Çağrı sonlanınca iz bırakmamak için temizler.
  void clear() => _items.clear();
}

abstract interface class RtcEngine {
  /// Yerel medyayı (mikrofon + opsiyonel kamera) açar ve peer connection kurar.
  /// [iceTransportPolicy] daima relay olmalı (gizlilik). Callback'ler ICE/durum/uzak akış.
  Future<void> initialize({
    required bool enableVideo,
    required List<RtcIceServer> iceServers,
    required RtcIceTransportPolicy iceTransportPolicy,
    RtcIceCandidateCallback? onLocalCandidate,
    RtcStateCallback? onStateChange,
    RtcRemoteStreamCallback? onRemoteStream,
  });

  /// Teklif oluşturur ve local description olarak uygular (arayan taraf).
  Future<RtcSdp> createOffer();

  /// Yanıt oluşturur ve local description olarak uygular (aranan taraf).
  Future<RtcSdp> createAnswer();

  /// Peer'ın SDP'sini remote description olarak uygular.
  Future<void> setRemoteDescription(RtcSdp description);

  /// Peer'ın ICE adayını ekler.
  Future<void> addRemoteCandidate(RtcIceCandidate candidate);

  /// Mikrofonu susturur/açar (yerel track enable/disable).
  ///
  /// Bu GİDEN sesi keser (karşı taraf bizi duymaz). Gelen sesin nereden çıkacağı
  /// AYRI bir karardır — bkz. [setSpeakerphoneOn]. İkisi tek düğmeye bağlanırsa
  /// kullanıcı "sesi aç" derken farkında olmadan mikrofonunu da açar.
  Future<void> setMuted(bool muted);
  bool get isMuted;

  /// Gelen sesi hoparlörden mi yoksa kulaklıktan mı çalacağını belirler.
  ///
  /// Mikrofonla ilgisi YOKTUR: susturulmuşken de hoparlör açık olabilir.
  Future<void> setSpeakerphoneOn(bool on);

  /// Kamerayı (giden görüntüyü) açar/kapatır — SES ETKİLENMEZ.
  ///
  /// Track durdurulmaz, yalnız devre dışı bırakılır: durdurulsaydı yeniden açmak
  /// için tüm peer bağlantılarında yeniden görüşme (renegotiation) gerekirdi.
  /// Kapalıyken karşı taraf siyah kare alır, ses akmaya devam eder.
  Future<void> setVideoEnabled(bool enabled);

  /// Ön/arka kamerayı değiştirir (yalnız görüntülü çağrı).
  Future<void> switchCamera();

  /// Yerel önizleme video widget'ı (arayüz için — impl detayı gizli).
  Widget localVideoView();

  /// Uzak (peer) video widget'ı.
  Widget remoteVideoView();

  /// Tüm medyayı ve bağlantıyı kapatır/serbest bırakır (ephemeral temizlik).
  Future<void> dispose();
}

// ─────────────────────────────────────────────────────────────────────────────
// FakeRtcEngine — CİHAZSIZ test double (repo konvansiyonu: Mock*/Fake* lib içinde,
// bkz. MockTokenGateSocket / MockTokenGateApi). Gerçek medya YOK; sinyalizasyon
// akışını deterministik sürer. SDP/candidate'lar benzersiz işaretçi içerir ki
// testler "sdp/candidate loglanmıyor" invariantını kanıtlayabilsin.
// ─────────────────────────────────────────────────────────────────────────────

/// Test amaçlı sahte WebRTC motoru. Gerçek ağ/medya kullanmaz.
class FakeRtcEngine implements RtcEngine {
  // Gözlem
  bool initialized = false;
  bool disposed = false;
  bool? enableVideo;
  RtcIceTransportPolicy? policy;
  List<RtcIceServer> iceServers = const [];
  final List<String> calls = [];
  final List<RtcIceCandidate> addedRemoteCandidates = [];
  RtcSdp? lastRemoteDescription;

  // Deterministik SDP/candidate — benzersiz işaretçiler (log sızıntısı testi için).
  final String offerSdp;
  final String answerSdp;
  final String candidateString;

  // Davranış anahtarları
  bool emitCandidateOnRemote;
  bool autoConnectOnRemote;

  bool _muted = false;
  RtcIceCandidateCallback? _onLocalCandidate;
  RtcStateCallback? _onStateChange;
  RtcRemoteStreamCallback? _onRemoteStream;

  FakeRtcEngine({
    this.offerSdp = 'v=0\r\no=- FAKE_OFFER_SDP_MARKER 1 IN IP4 0.0.0.0\r\n',
    this.answerSdp = 'v=0\r\no=- FAKE_ANSWER_SDP_MARKER 1 IN IP4 0.0.0.0\r\n',
    this.candidateString = 'candidate:FAKE_ICE_CANDIDATE_MARKER 1 udp 2 1.2.3.4 5 typ relay',
    this.emitCandidateOnRemote = true,
    this.autoConnectOnRemote = true,
  });

  @override
  bool get isMuted => _muted;

  @override
  Future<void> initialize({
    required bool enableVideo,
    required List<RtcIceServer> iceServers,
    required RtcIceTransportPolicy iceTransportPolicy,
    RtcIceCandidateCallback? onLocalCandidate,
    RtcStateCallback? onStateChange,
    RtcRemoteStreamCallback? onRemoteStream,
  }) async {
    initialized = true;
    this.enableVideo = enableVideo;
    this.iceServers = iceServers;
    policy = iceTransportPolicy;
    _onLocalCandidate = onLocalCandidate;
    _onStateChange = onStateChange;
    _onRemoteStream = onRemoteStream;
    calls.add('initialize');
  }

  @override
  Future<RtcSdp> createOffer() async {
    calls.add('createOffer');
    return RtcSdp('offer', offerSdp);
  }

  @override
  Future<RtcSdp> createAnswer() async {
    calls.add('createAnswer');
    return RtcSdp('answer', answerSdp);
  }

  @override
  Future<void> setRemoteDescription(RtcSdp description) async {
    calls.add('setRemoteDescription');
    lastRemoteDescription = description;
    // Gerçek stack'i taklit: remote desc uygulanınca ICE trickle başlar ve bağlantı
    // kurulur. Timer(zero) ile SONRAKI olay-döngüsü turunda tetiklenir → böylece
    // yerel taraf offer/answer'ı ÖNCE gönderir (answer→ice sırası korunur).
    if (emitCandidateOnRemote) {
      Timer(Duration.zero, () {
        _onLocalCandidate?.call(
          RtcIceCandidate(candidateString, sdpMid: '0', sdpMLineIndex: 0),
        );
      });
    }
    if (autoConnectOnRemote) {
      Timer(Duration.zero, () {
        _onRemoteStream?.call();
        _onStateChange?.call(RtcPeerState.connected);
      });
    }
  }

  @override
  Future<void> addRemoteCandidate(RtcIceCandidate candidate) async {
    calls.add('addRemoteCandidate');
    addedRemoteCandidates.add(candidate);
  }

  @override
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    calls.add('setMuted:$muted');
  }

  /// Son ayarlanan hoparlör durumu (test gözlemi için).
  bool speakerphoneOn = false;

  /// Kamera açık mı (test gözlemi için).
  bool videoEnabled = true;

  @override
  Future<void> setVideoEnabled(bool enabled) async {
    videoEnabled = enabled;
    calls.add('setVideoEnabled:$enabled');
  }

  @override
  Future<void> setSpeakerphoneOn(bool on) async {
    speakerphoneOn = on;
    calls.add('setSpeakerphoneOn:$on');
  }

  @override
  Future<void> switchCamera() async {
    calls.add('switchCamera');
  }

  @override
  Widget localVideoView() =>
      const SizedBox.shrink(key: Key('fake_local_video'));

  @override
  Widget remoteVideoView() =>
      const SizedBox.shrink(key: Key('fake_remote_video'));

  @override
  Future<void> dispose() async {
    disposed = true;
    calls.add('dispose');
  }

  // ── Test sürücüleri (manuel tetikleme) ──
  void emitState(RtcPeerState state) => _onStateChange?.call(state);
  void emitLocalCandidate([RtcIceCandidate? c]) => _onLocalCandidate
      ?.call(c ?? RtcIceCandidate(candidateString, sdpMid: '0', sdpMLineIndex: 0));
  void emitRemoteStream() => _onRemoteStream?.call();
}
