import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;

import '../safe_log.dart';
import 'local_media_source.dart';
import 'rtc_engine.dart';

/// Mesh çağrısında tüm peer motorlarının paylaştığı yerel medya kaynağı.
///
/// Platform akış tipi (`MediaStream`) BURADA kapsüllenir; çağıranlar (app.dart) bu takma
/// adı kullanarak `flutter_webrtc`'i içe aktarmak zorunda kalmaz — motor dosyasının
/// izolasyonu korunur.
typedef SharedLocalMedia = LocalMediaSource<rtc.MediaStream>;

/// [RtcEngine]'in `package:flutter_webrtc` ile GERÇEK uygulaması (DTLS-SRTP E2EE medya).
///
/// İZOLASYON: `flutter_webrtc`'i içe aktaran TEK dosya budur. CallController/CallSignaling
/// ve testler buraya BAĞIMLI DEĞİLDİR (RtcEngine arayüzü + FakeRtcEngine kullanır) — böylece
/// analyze/test cihazsız yeşil kalır. Bu sınıf ancak gerçek cihazda/emülatörde çalışır.
///
/// GÜVENLİK:
///  - Medya uçtan uca DTLS-SRTP; sunucu/gateway/TURN plaintext GÖREMEZ (invariant #1/#7).
///  - iceTransportPolicy: relay → yalnız TURN relay adayları; peer IP gizli.
///  - Custom crypto YOK (invariant #9): şifreleme WebRTC/OS stack'inden.
///  - sdp/candidate ASLA loglanmaz (yalnız içeriksiz durum olayları).
class FlutterWebrtcRtcEngine implements RtcEngine {
  /// [mediaSource] verilmezse motor KENDİ yerel medyasını açar (1:1 davranışı, geriye uyum).
  /// Mesh grup çağrısında çağıran TEK bir kaynağı tüm motorlara PAYLAŞTIRMALIDIR —
  /// bkz. [sharedMediaSource]. Android'de kamera özel kaynaktır: her motor kendi
  /// `getUserMedia`'sını çağırırsa ikinci açılış başarısız olur ve görüntülü grup
  /// çağrısı hiç kurulamaz.
  FlutterWebrtcRtcEngine({LocalMediaSource<rtc.MediaStream>? mediaSource})
      : _mediaSource = mediaSource ?? sharedMediaSource();

  /// Mesh çağrısının tüm motorlarına verilecek PAYLAŞILAN yerel medya kaynağı.
  /// Çağrı başına bir kez üretilir; son motor bırakınca kamera/mikrofon gerçekten kapanır.
  static LocalMediaSource<rtc.MediaStream> sharedMediaSource() =>
      LocalMediaSource<rtc.MediaStream>(open: _openUserMedia, close: _closeStream);

  static Future<rtc.MediaStream> _openUserMedia({required bool video}) =>
      rtc.navigator.mediaDevices.getUserMedia(<String, dynamic>{
        'audio': true,
        'video': video ? <String, dynamic>{'facingMode': 'user'} : false,
      });

  static Future<void> _closeStream(rtc.MediaStream stream) async {
    // EPHEMERAL: track'ler GERÇEKTEN durdurulur — kamera ışığı açık kalmaz.
    for (final track in stream.getTracks()) {
      await track.stop();
    }
    await stream.dispose();
  }

  final LocalMediaSource<rtc.MediaStream> _mediaSource;

  rtc.RTCPeerConnection? _pc;
  rtc.MediaStream? _localStream;
  rtc.MediaStream? _remoteStream;
  final _remoteRenderer = rtc.RTCVideoRenderer();

  /// Yerel önizleme renderer'ı TEMBEL kurulur. Mesh'te peer başına bir motor vardır ama
  /// yerel önizleme ekranda YALNIZ BİR KEZ gösterilir; her motor için texture ayırmak
  /// orta segment cihazda boşuna kare pompalamak demektir.
  rtc.RTCVideoRenderer? _localRenderer;
  Future<rtc.RTCVideoRenderer>? _localRendererHazir;

  bool _muted = false;
  bool _remoteRendererReady = false;
  bool _mediaAcquired = false;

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
    await _remoteRenderer.initialize();
    _remoteRendererReady = true;

    // Yerel medya PAYLAŞILAN kaynaktan alınır (mesh'te kamera bir kez açılır).
    final localStream = await _mediaSource.acquire(video: enableVideo);
    _mediaAcquired = true;
    _localStream = localStream;
    // Önizleme bizden ÖNCE istenmiş olabilir — akış geldi, şimdi bağla.
    _yerelAkisiRendereraBagla();

    final config = <String, dynamic>{
      'iceServers': iceServers.map((s) => s.toConfigMap()).toList(),
      // CONTRACT-TURN gizlilik: relay zorunlu → peer IP sızmaz.
      'iceTransportPolicy':
          iceTransportPolicy == RtcIceTransportPolicy.relay ? 'relay' : 'all',
      'sdpSemantics': 'unified-plan',
    };
    final pc = await rtc.createPeerConnection(config);
    _pc = pc;

    for (final track in localStream.getTracks()) {
      await pc.addTrack(track, localStream);
    }
    // Paylaşılan track'e sonradan bağlanan motor, o an yürürlükte olan sustur durumunu
    // devralır (aksi halde yeni katılan peer bizi susturulmuşken duyardı).
    if (_muted) await setMuted(true);

    pc.onIceCandidate = (rtc.RTCIceCandidate c) {
      final cand = c.candidate;
      if (cand == null || cand.isEmpty) return;
      // candidate ASLA loglanmaz.
      onLocalCandidate?.call(RtcIceCandidate(
        cand,
        sdpMid: c.sdpMid,
        sdpMLineIndex: c.sdpMLineIndex,
      ));
    };

    pc.onTrack = (rtc.RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
        _remoteRenderer.srcObject = _remoteStream;
        onRemoteStream?.call();
      }
    };

    pc.onConnectionState = (rtc.RTCPeerConnectionState state) {
      SafeLog.event('rtc_connection_state', {'state': state.name});
      onStateChange?.call(_mapState(state));
    };
  }

  RtcPeerState _mapState(rtc.RTCPeerConnectionState state) {
    switch (state) {
      case rtc.RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        return RtcPeerState.connected;
      case rtc.RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        return RtcPeerState.failed;
      case rtc.RTCPeerConnectionState.RTCPeerConnectionStateClosed:
      case rtc.RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        return RtcPeerState.closed;
      case rtc.RTCPeerConnectionState.RTCPeerConnectionStateNew:
      case rtc.RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        return RtcPeerState.connecting;
    }
  }

  @override
  Future<RtcSdp> createOffer() async {
    final pc = _requirePc();
    final desc = await pc.createOffer(<String, dynamic>{});
    await pc.setLocalDescription(desc);
    return RtcSdp(desc.type ?? 'offer', desc.sdp ?? '');
  }

  @override
  Future<RtcSdp> createAnswer() async {
    final pc = _requirePc();
    final desc = await pc.createAnswer(<String, dynamic>{});
    await pc.setLocalDescription(desc);
    return RtcSdp(desc.type ?? 'answer', desc.sdp ?? '');
  }

  @override
  Future<void> setRemoteDescription(RtcSdp description) async {
    final pc = _requirePc();
    await pc.setRemoteDescription(
      rtc.RTCSessionDescription(description.sdp, description.type),
    );
  }

  @override
  Future<void> addRemoteCandidate(RtcIceCandidate candidate) async {
    final pc = _requirePc();
    await pc.addCandidate(rtc.RTCIceCandidate(
      candidate.candidate,
      candidate.sdpMid,
      candidate.sdpMLineIndex,
    ));
  }

  @override
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    for (final track in _localStream?.getAudioTracks() ?? const []) {
      track.enabled = !muted;
    }
  }

  @override
  Future<void> setVideoEnabled(bool enabled) async {
    // Track PAYLAŞILIR: burada yapılan değişiklik tüm peer bağlantılarına yansır.
    // stop() DEĞİL enabled=false — durdurulan track geri açılamaz, yeniden görüşme
    // gerekirdi; devre dışı track siyah kare gönderir, ses etkilenmez.
    for (final track in _localStream?.getVideoTracks() ?? const []) {
      track.enabled = enabled;
    }
  }

  @override
  Future<void> setSpeakerphoneOn(bool on) async {
    // Ses YÖNLENDİRMESİ — mikrofonla ilgisi yok. Cihaz genelinde geçerlidir,
    // bu yüzden mesh'te peer başına değil çağrı başına BİR kez uygulanır.
    await rtc.Helper.setSpeakerphoneOn(on);
  }

  @override
  Future<void> switchCamera() async {
    final videoTracks = _localStream?.getVideoTracks() ?? const [];
    if (videoTracks.isEmpty) return;
    await rtc.Helper.switchCamera(videoTracks.first);
  }

  /// Yerel renderer'ı ilk isteyen için kurar; sonrakiler AYNI renderer'ı alır.
  Future<rtc.RTCVideoRenderer> _ensureLocalRenderer() {
    final mevcut = _localRendererHazir;
    if (mevcut != null) return mevcut;
    final future = () async {
      final renderer = rtc.RTCVideoRenderer();
      await renderer.initialize();
      _localRenderer = renderer;
      // Akış hazırsa hemen bağla; değilse [_yerelAkisiRenderera Bagla] sonra bağlar.
      renderer.srcObject = _localStream;
      return renderer;
    }();
    _localRendererHazir = future;
    return future;
  }

  /// Yerel akışı (varsa) kurulu renderer'a bağlar.
  ///
  /// NEDEN AYRI ADIM: UI, önizlemeyi oturum kurulur kurulmaz ister — bu an
  /// [initialize] daha kamerayı AÇMADAN önce gelebilir. Kaynak yalnız renderer
  /// yaratılırken atanırsa o anda `null` olur, önbelleğe alınan renderer bir daha
  /// güncellenmez ve kullanıcı kendini HİÇ göremez (üretimde bu yaşandı).
  void _yerelAkisiRendereraBagla() {
    final renderer = _localRenderer;
    if (renderer == null) return; // henüz istenmedi; kurulduğunda kendisi bağlanır
    renderer.srcObject = _localStream;
  }

  @override
  Widget localVideoView() => FutureBuilder<rtc.RTCVideoRenderer>(
        future: _ensureLocalRenderer(),
        builder: (context, snapshot) {
          final renderer = snapshot.data;
          if (renderer == null) return const SizedBox.shrink();
          return rtc.RTCVideoView(
            renderer,
            mirror: true,
            objectFit: rtc.RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
          );
        },
      );

  @override
  Widget remoteVideoView() => rtc.RTCVideoView(
        _remoteRenderer,
        objectFit: rtc.RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
      );

  rtc.RTCPeerConnection _requirePc() {
    final pc = _pc;
    if (pc == null) {
      throw StateError('RtcEngine.initialize() önce çağrılmalı');
    }
    return pc;
  }

  @override
  Future<void> dispose() async {
    // EPHEMERAL temizlik. DİKKAT: yerel track'ler BURADA DURDURULMAZ — paylaşılan
    // kaynağa aittirler; durdurulsalardı bir peer'ın kapanması diğer peer'ların
    // mikrofonunu/kamerasını da öldürürdü. Kaynak, son motor bırakınca (refcount 0)
    // track'leri kendisi durdurur.
    _localStream = null;
    if (_mediaAcquired) {
      _mediaAcquired = false;
      await _mediaSource.release();
    }

    await _remoteStream?.dispose();
    _remoteStream = null;

    // Renderer'lar ancak KURULDULARSA kapatılır (yerel önizleme tembeldir).
    final localRendererFuture = _localRendererHazir;
    _localRendererHazir = null;
    if (localRendererFuture != null) {
      final renderer = _localRenderer ?? await localRendererFuture;
      renderer.srcObject = null;
      await renderer.dispose();
      _localRenderer = null;
    }
    if (_remoteRendererReady) {
      _remoteRenderer.srcObject = null;
      await _remoteRenderer.dispose();
      _remoteRendererReady = false;
    }

    await _pc?.close();
    _pc = null;
  }
}
