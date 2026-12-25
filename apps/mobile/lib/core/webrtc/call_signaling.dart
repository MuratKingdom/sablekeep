import '../ws/token_gate_socket.dart';

/// CONTRACT-SIGNALING istemci katmanı: WebRTC sinyalizasyonunu (SDP/ICE) var olan
/// [TokenGateSocket] üzerinden gönderir ve gelen `peer_call_*` olaylarını
/// [CallSignal] olarak sunar. Gateway bunları OPAK relay eder (msg gibi);
/// sdp/candidate ASLA incelenmez/loglanmaz/persist edilmez.
///
/// Sohbet oturumuyla AYNI kimlik-doğrulanmış soketi paylaşır (tek WS/oda).

/// Peer'dan gelen ayrıştırılmış çağrı sinyali.
sealed class CallSignal {
  const CallSignal();
  String get from;
}

class CallInviteSignal extends CallSignal {
  @override
  final String from;
  final CallMediaKind media;
  const CallInviteSignal(this.from, this.media);
}

class CallOfferSignal extends CallSignal {
  @override
  final String from;
  final String sdp; // OPAK
  /// CONTRACT-SDP-AUTH: `sdp` üzerindeki Ed25519 detached imza (base64).
  /// Boş olabilir (gateway alanı düşürmüşse) — doğrulama o zaman BAŞARISIZ olur.
  final String sdpSig;
  const CallOfferSignal(this.from, this.sdp, this.sdpSig);
}

class CallAnswerSignal extends CallSignal {
  @override
  final String from;
  final String sdp; // OPAK
  /// CONTRACT-SDP-AUTH: bkz. [CallOfferSignal.sdpSig].
  final String sdpSig;
  const CallAnswerSignal(this.from, this.sdp, this.sdpSig);
}

class IceCandidateSignal extends CallSignal {
  @override
  final String from;
  final String candidate; // OPAK
  const IceCandidateSignal(this.from, this.candidate);
}

class CallEndSignal extends CallSignal {
  @override
  final String from;
  final String reason;
  const CallEndSignal(this.from, this.reason);
}

/// [TokenGateSocket]'i saran ince sinyalizasyon adaptörü.
class CallSignaling {
  final TokenGateSocket _socket;
  final String roomId;

  CallSignaling(this._socket, {required this.roomId});

  /// Yalnız çağrı olaylarını (peer_call_*) süzerek [CallSignal] akışı verir.
  /// Diğer ServerEvent'ler (auth_ok, msg, ...) yok sayılır (SessionController işler).
  Stream<CallSignal> get signals =>
      _socket.events.map(_toSignal).where((s) => s != null).cast<CallSignal>();

  static CallSignal? _toSignal(ServerEvent e) => switch (e) {
        PeerCallInvite(:final from, :final media) => CallInviteSignal(from, media),
        PeerCallOffer(:final from, :final sdp, :final sdpSig) =>
          CallOfferSignal(from, sdp, sdpSig),
        PeerCallAnswer(:final from, :final sdp, :final sdpSig) =>
          CallAnswerSignal(from, sdp, sdpSig),
        PeerIceCandidate(:final from, :final candidate) =>
          IceCandidateSignal(from, candidate),
        PeerCallEnd(:final from, :final reason) => CallEndSignal(from, reason),
        _ => null,
      };

  // CONTRACT-TARGETED-SIGNALING: mesh'te her sinyal TEK peer'a gider. [to] verilmezse
  // odadaki herkese yayınlanır — 1:1 geriye uyumu ve "çağrı var mı" duyurusu için.
  void sendInviteTo(String peerId, CallMediaKind media) =>
      _socket.sendCallInvite(roomId: roomId, media: media, to: peerId);
  void sendOfferTo(String peerId, String sdp, String sdpSig) =>
      _socket.sendCallOffer(roomId: roomId, sdp: sdp, sdpSig: sdpSig, to: peerId);
  void sendAnswerTo(String peerId, String sdp, String sdpSig) =>
      _socket.sendCallAnswer(roomId: roomId, sdp: sdp, sdpSig: sdpSig, to: peerId);
  void sendIceTo(String peerId, String candidate) =>
      _socket.sendIceCandidate(roomId: roomId, candidate: candidate, to: peerId);
  void sendEndTo(String peerId, String reason) =>
      _socket.sendCallEnd(roomId: roomId, reason: reason, to: peerId);

  void sendInvite(CallMediaKind media) =>
      _socket.sendCallInvite(roomId: roomId, media: media);
  void sendOffer(String sdp, String sdpSig) =>
      _socket.sendCallOffer(roomId: roomId, sdp: sdp, sdpSig: sdpSig);
  void sendAnswer(String sdp, String sdpSig) =>
      _socket.sendCallAnswer(roomId: roomId, sdp: sdp, sdpSig: sdpSig);
  void sendIce(String candidate) =>
      _socket.sendIceCandidate(roomId: roomId, candidate: candidate);
  void sendEnd(String reason) =>
      _socket.sendCallEnd(roomId: roomId, reason: reason);
}
