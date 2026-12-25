import 'dart:async';
import '../crypto/client_crypto_bridge.dart';

/// Gateway WS sözleşmesi (server → client olayları). Üretimde gerçek WS; test'te MockTokenGateSocket.
sealed class ServerEvent {
  const ServerEvent();
}

class AuthOk extends ServerEvent {
  final String memberId;
  final String role;
  const AuthOk(this.memberId, this.role);
}

class Approved extends ServerEvent {
  final String roomId;
  final int epoch;
  const Approved(this.roomId, this.epoch);
}

class PeerKeyBundle extends ServerEvent {
  final String memberId;
  final String identityPub;
  final String ephPub;
  // CONTRACT-C3: imzalı ephemeral — identitySignPub (Ed25519) + ephPubSig (detached).
  final String identitySignPub;
  final String ephPubSig;
  const PeerKeyBundle(
    this.memberId,
    this.identityPub,
    this.ephPub, {
    required this.identitySignPub,
    required this.ephPubSig,
  });
}

class MsgIn extends ServerEvent {
  final CryptoEnvelope env; // OPAK; yalnız client açar
  const MsgIn(this.env);
}

class DeliveryFailed extends ServerEvent {
  final String reason; // peer_offline / rate_limited / not_member / invalid_event
  /// 2.5 — başarısız olan giden mesajın istemci kimliği (eski sunucu/akışlarda null).
  final String? cid;
  const DeliveryFailed(this.reason, {this.cid});
}

/// 2.5 — sunucunun teslim onayı: [cid]'li zarf, bu an çevrimiçi [delivered] alıcıya
/// relay edildi. "Okundu" DEĞİLDİR. 0 = kimse çevrimiçi değildi (mesaj saklanmaz).
class MsgAck extends ServerEvent {
  final String cid;
  final int delivered;
  const MsgAck(this.cid, this.delivered);
}

class SecurityEventIn extends ServerEvent {
  final String from;
  final String kind;
  const SecurityEventIn(this.from, this.kind);
}

class RoomClosed extends ServerEvent {
  final String reason; // ended / expired / wiped
  const RoomClosed(this.reason);
}

class AuthErr extends ServerEvent {
  final String reason;
  const AuthErr(this.reason);
}

class MediaOffer extends ServerEvent {
  final String from;
  final String mediaId;
  final String storageRef;
  final CryptoEnvelope env; // media key + metadata E2EE; OPAK
  const MediaOffer(this.from, this.mediaId, this.storageRef, this.env);
}

class MediaOpened extends ServerEvent {
  final String from;
  final String mediaId;
  const MediaOpened(this.from, this.mediaId);
}

class MediaExpired extends ServerEvent {
  final String mediaId;
  const MediaExpired(this.mediaId);
}

/// Faz 6.18 — bir üye odadan ayrıldı (grup). Kalan üyeler sender-key epoch'unu
/// döndürür → çıkan üye sonraki mesajları okuyamaz (post-compromise security).
class PeerLeft extends ServerEvent {
  final String memberId;
  const PeerLeft(this.memberId);
}

class MediaDeleted extends ServerEvent {
  final String mediaId;
  const MediaDeleted(this.mediaId);
}

class Pong extends ServerEvent {
  const Pong();
}

// ─────────────────────────────────────────────────────────────────────────────
// CONTRACT-SIGNALING (V2 — 1:1 sesli/görüntülü çağrı). WebRTC sinyalizasyonu
// (SDP/ICE) gateway tarafından tıpkı `msg` gibi OPAK relay edilir: gateway sdp/
// candidate'ı ASLA incelemez/loglamaz/persist etmez. Medya E2EE'dir (DTLS-SRTP);
// sunucu/TURN plaintext medyayı GÖREMEZ (invariant #1/#7). Çağrılar EPHEMERAL:
// hiçbir SDP/ICE/medya saklanmaz. GROUP çağrı BURADA YOK (gelecek: SFrame/SFU).
// ─────────────────────────────────────────────────────────────────────────────

/// 1:1 çağrı medya türü.
enum CallMediaKind { audio, video }

/// Peer'dan gelen çağrı daveti (yalnız medya türü; içerik yok).
class PeerCallInvite extends ServerEvent {
  final String from;
  final CallMediaKind media;
  const PeerCallInvite(this.from, this.media);
}

/// Peer'dan gelen WebRTC teklifi. `sdp` OPAK sinyalizasyondur; ASLA loglanmaz.
/// CONTRACT-SDP-AUTH: [sdpSig], `sdp` üzerindeki Ed25519 detached imzadır. Alıcı bunu
/// doğrulamadan teklifi İŞLEMEZ (bkz. CallController._onSignal, fail-closed).
class PeerCallOffer extends ServerEvent {
  final String from;
  final String sdp;
  final String sdpSig;
  const PeerCallOffer(this.from, this.sdp, this.sdpSig);
}

/// Peer'dan gelen WebRTC yanıtı. `sdp` OPAK; ASLA loglanmaz.
/// CONTRACT-SDP-AUTH: bkz. [PeerCallOffer.sdpSig].
class PeerCallAnswer extends ServerEvent {
  final String from;
  final String sdp;
  final String sdpSig;
  const PeerCallAnswer(this.from, this.sdp, this.sdpSig);
}

/// Peer'dan gelen ICE adayı. `candidate` peer host/IP bilgisi taşıyabilir → ASLA loglanmaz.
class PeerIceCandidate extends ServerEvent {
  final String from;
  final String candidate;
  const PeerIceCandidate(this.from, this.candidate);
}

/// Peer çağrıyı sonlandırdı. reason: hangup|declined|busy|failed|unsupported.
class PeerCallEnd extends ServerEvent {
  final String from;
  final String reason;
  const PeerCallEnd(this.from, this.reason);
}

abstract class TokenGateSocket {
  Stream<ServerEvent> get events;
  // CONTRACT-C3: key_bundle artık identitySignPub + ephPubSig taşır (imzalı ephemeral).
  void sendKeyBundle({
    required String roomId,
    required String identityPub,
    required String ephPub,
    required String identitySignPub,
    required String ephPubSig,
  });
  /// Faz 6.17 — GRUP: `to` verilirse relay yalnız o üyeye yönlendirir (pairwise zarf
  /// zaten yalnız onun tarafından açılabilir). 1:1'de null bırakılır (yayın).
  ///
  /// 2.5 — [cid] verilirse zarfın YANINDA (dışında) taşınır; sunucu msg_ack / delivery_failed
  /// ile bu kimliği geri döner. Rastgeledir, içerik taşımaz.
  void sendMsg(CryptoEnvelope env, {String? to, String? cid});
  void sendSecurityEvent({required String roomId, required String kind});
  // Faz 6.13 — view-once medya GÖNDERME. env = media key + metadata (E2EE, OPAK);
  // storageRef şifreli blob'un depolama ref'i (içerik değil). Gateway OPAK relay eder.
  void sendMediaOffer({
    required String roomId,
    required String mediaId,
    required String storageRef,
    required CryptoEnvelope env,
    String? cid,
  });
  // Alıcı, medyayı açınca gönderene bildirir (yalnız mediaId; içerik yok).
  void sendMediaOpened({required String roomId, required String mediaId});
  // CONTRACT-SIGNALING: WebRTC sinyalizasyonu — gateway OPAK relay eder (msg gibi).
  // sdp/candidate ASLA loglanmaz/persist edilmez (ephemeral E2EE medya).
  /// CONTRACT-TARGETED-SIGNALING: [to] verilirse sinyal YALNIZ o üyeye gider (mesh grup
  /// çağrısı). Verilmezse odadaki herkese yayınlanır (1:1 geriye uyum).
  void sendCallInvite({required String roomId, required CallMediaKind media, String? to});
  // CONTRACT-SDP-AUTH: [sdpSig] ZORUNLUDUR — imzasız SDP gönderilemez.
  void sendCallOffer({required String roomId, required String sdp, required String sdpSig, String? to});
  void sendCallAnswer({required String roomId, required String sdp, required String sdpSig, String? to});
  void sendIceCandidate({required String roomId, required String candidate, String? to});
  void sendCallEnd({required String roomId, required String reason, String? to});
  Future<void> close();
}

/// İki client'ı birbirine bağlayan in-memory relay (gateway taklidi).
/// TokenPlain/private/shared TAŞIMAZ; yalnız public key bundle + OPAK envelope iletir.
class MockTokenGateSocket implements TokenGateSocket {
  final String memberId;
  final _controller = StreamController<ServerEvent>.broadcast();
  MockTokenGateSocket? _peer;
  final List<Object> sent = []; // gözlem için (içeriksiz akış metası)

  MockTokenGateSocket(this.memberId);

  static void connect(MockTokenGateSocket a, MockTokenGateSocket b) {
    a._peer = b;
    b._peer = a;
  }

  @override
  Stream<ServerEvent> get events => _controller.stream;

  @override
  void sendKeyBundle({
    required String roomId,
    required String identityPub,
    required String ephPub,
    required String identitySignPub,
    required String ephPubSig,
  }) {
    sent.add('key_bundle');
    _peer?._controller.add(PeerKeyBundle(
      memberId,
      identityPub,
      ephPub,
      identitySignPub: identitySignPub,
      ephPubSig: ephPubSig,
    ));
  }

  @override
  void sendMsg(CryptoEnvelope env, {String? to, String? cid}) {
    sent.add('msg');
    _peer?._controller.add(MsgIn(env)); // env opak relay (mock: tek peer)
    // 2.5 — gerçek gateway gibi: cid'li gönderime teslim onayı (peer yoksa 0).
    if (cid != null) _controller.add(MsgAck(cid, _peer == null ? 0 : 1));
  }

  @override
  void sendSecurityEvent({required String roomId, required String kind}) {
    sent.add('security_event');
    _peer?._controller.add(SecurityEventIn(memberId, kind));
  }

  @override
  void sendMediaOffer({
    required String roomId,
    required String mediaId,
    required String storageRef,
    required CryptoEnvelope env,
    String? cid,
  }) {
    sent.add('media_offer');
    _peer?._controller.add(MediaOffer(memberId, mediaId, storageRef, env));
    if (cid != null) _controller.add(MsgAck(cid, _peer == null ? 0 : 1));
  }

  @override
  void sendMediaOpened({required String roomId, required String mediaId}) {
    sent.add('media_opened');
    _peer?._controller.add(MediaOpened(memberId, mediaId));
  }

  // CONTRACT-SIGNALING: çağrı sinyalleri peer'a OPAK relay edilir (sdp/candidate saklanmaz).
  @override
  void sendCallInvite({required String roomId, required CallMediaKind media, String? to}) {
    sent.add('call_invite');
    _peer?._controller.add(PeerCallInvite(memberId, media));
  }

  @override
  void sendCallOffer({required String roomId, required String sdp, required String sdpSig, String? to}) {
    sent.add('call_offer');
    _peer?._controller.add(PeerCallOffer(memberId, sdp, sdpSig));
  }

  @override
  void sendCallAnswer({required String roomId, required String sdp, required String sdpSig, String? to}) {
    sent.add('call_answer');
    _peer?._controller.add(PeerCallAnswer(memberId, sdp, sdpSig));
  }

  @override
  void sendIceCandidate({required String roomId, required String candidate, String? to}) {
    sent.add('ice_candidate');
    _peer?._controller.add(PeerIceCandidate(memberId, candidate));
  }

  @override
  void sendCallEnd({required String roomId, required String reason, String? to}) {
    sent.add('call_end');
    _peer?._controller.add(PeerCallEnd(memberId, reason));
  }

  void pushApproved(String roomId, int epoch) => _controller.add(Approved(roomId, epoch));
  void pushRoomClosed(String reason) => _controller.add(RoomClosed(reason));

  @override
  Future<void> close() async {
    await _controller.close();
  }
}
