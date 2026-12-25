import 'dart:async';
import 'dart:convert';
import '../crypto/client_crypto_bridge.dart';
import '../safe_log.dart';
import 'token_gate_socket.dart';

/// WS taşıma soyutlaması. Üretimde `web_socket_channel` ile bağlanır; testte fake transport.
/// `incoming` ham metin frame akışı; `send` ham metin frame yollar.
abstract class WsTransport {
  Stream<String> get incoming;
  void send(String frame);
  Future<void> close();
}

/// Gerçek Gateway WS client scaffold — `TokenGateSocket` sözleşmesini WS üzerinden uygular.
///
/// GÜVENLİK KURALLARI:
///  - İLK frame auth{jwt, roomId} olmadan başka event gönderilmez (auth-first gate).
///  - JWT yalnız auth frame'inde taşınır; ASLA loglanmaz.
///  - `msg` plaintext değil CryptoEnvelope (opak ct) taşır; ct ASLA loglanmaz.
///  - Zero-Trace: reconnect offline queue YOK. Peer offline ise mesaj persist EDİLMEZ (drop).
class RealTokenGateSocket implements TokenGateSocket {
  final WsTransport _t;
  final _out = StreamController<ServerEvent>.broadcast();
  late final StreamSubscription<String> _sub;

  bool _authSent = false;
  bool _authed = false;
  bool _authFailed = false;
  bool _closed = false;

  RealTokenGateSocket(this._t) {
    _sub = _t.incoming.listen(_onFrame, onError: (_) => _markClosed(), onDone: _markClosed);
  }

  @override
  Stream<ServerEvent> get events => _out.stream;

  bool get isConnected => !_closed;
  bool get isAuthenticated => _authed;

  void _markClosed() {
    if (_closed) return;
    _closed = true;
    if (!_out.isClosed) _out.close();
  }

  /// Zero-Trace: kapalı bağlantıda frame KUYRUĞA ALINMAZ, düşer (offline queue yok).
  void _send(String frame) {
    if (_closed) return;
    _t.send(frame);
  }

  /// İlk frame. Bundan önce hiçbir event gönderilemez.
  void authenticate({required String jwt, required String roomId}) {
    if (_closed) {
      throw StateError('socket kapalı; reconnect için YENİ socket kullanılır (offline queue yok)');
    }
    // jwt loglanmaz; yalnız olay türü + roomId.
    SafeLog.event('ws_auth_send', {'roomId': roomId});
    _send(jsonEncode({'t': 'auth', 'jwt': jwt, 'roomId': roomId}));
    _authSent = true;
  }

  void _requireAuth(String op) {
    if (_authFailed || _closed) {
      throw StateError('socket auth/bağlantı hatası: "$op" gönderilemez');
    }
    if (!_authSent) {
      throw StateError('auth-first: "$op" auth frame gönderilmeden çağrılamaz');
    }
  }

  @override
  void sendKeyBundle({
    required String roomId,
    required String identityPub,
    required String ephPub,
    required String identitySignPub,
    required String ephPubSig,
  }) {
    _requireAuth('key_bundle');
    SafeLog.event('ws_key_bundle_send', {'roomId': roomId});
    // CONTRACT-C3: imzalı ephemeral — identitySignPub + ephPubSig de gönderilir.
    _send(jsonEncode({
      't': 'key_bundle',
      'roomId': roomId,
      'identityPub': identityPub,
      'identitySignPub': identitySignPub,
      'ephPub': ephPub,
      'ephPubSig': ephPubSig,
    }));
  }

  @override
  void sendMsg(CryptoEnvelope env, {String? to, String? cid}) {
    _requireAuth('msg');
    // env opak; ct/ad loglanmaz. Yalnız içeriksiz meta. `to` = routing metadata (grup).
    // cid de LOGLANMAZ (rastgele ama korelasyon kimliği; log izine gerek yok).
    SafeLog.event('ws_msg_send', {'roomId': env.roomId, 'epoch': env.epoch});
    _send(jsonEncode({
      't': 'msg',
      'env': env.toJson(),
      if (to != null) 'to': to,
      if (cid != null) 'cid': cid,
    }));
  }

  @override
  void sendSecurityEvent({required String roomId, required String kind}) {
    _requireAuth('security_event');
    SafeLog.event('ws_security_event_send', {'roomId': roomId, 'kind': kind});
    _send(jsonEncode({'t': 'security_event', 'roomId': roomId, 'kind': kind}));
  }

  @override
  void sendMediaOffer({
    required String roomId,
    required String mediaId,
    required String storageRef,
    required CryptoEnvelope env,
    String? cid,
  }) {
    _requireAuth('media_offer');
    // env OPAK (media key E2EE içinde); ct/key ASLA loglanmaz. Yalnız içeriksiz meta.
    SafeLog.event('ws_media_offer_send', {'roomId': roomId, 'mediaId': mediaId});
    _send(jsonEncode({
      't': 'media_offer',
      'roomId': roomId,
      'mediaId': mediaId,
      'storageRef': storageRef,
      'env': env.toJson(),
      if (cid != null) 'cid': cid,
    }));
  }

  @override
  void sendMediaOpened({required String roomId, required String mediaId}) {
    _requireAuth('media_opened');
    SafeLog.event('ws_media_opened_send', {'roomId': roomId, 'mediaId': mediaId});
    _send(jsonEncode({'t': 'media_opened', 'roomId': roomId, 'mediaId': mediaId}));
  }

  // ── CONTRACT-SIGNALING: WebRTC sinyalizasyonu (gateway OPAK relay eder) ──
  // GÜVENLİK: sdp/candidate MEDYA sinyalizasyonudur; ASLA loglanmaz (yalnız içeriksiz
  // meta: roomId + event türü + media/reason). Zero-Trace: kapalı bağlantıda düşer.
  @override
  void sendCallInvite({required String roomId, required CallMediaKind media, String? to}) {
    _requireAuth('call_invite');
    SafeLog.event('ws_call_invite_send', {'roomId': roomId, 'media': media.name});
    _send(jsonEncode(
        {'t': 'call_invite', 'roomId': roomId, 'media': media.name, if (to != null) 'to': to}));
  }

  @override
  void sendCallOffer({required String roomId, required String sdp, required String sdpSig, String? to}) {
    _requireAuth('call_offer');
    // sdp ve sdpSig ASLA loglanmaz.
    SafeLog.event('ws_call_offer_send', {'roomId': roomId});
    _send(jsonEncode({'t': 'call_offer', 'roomId': roomId, 'sdp': sdp, 'sdpSig': sdpSig, if (to != null) 'to': to}));
  }

  @override
  void sendCallAnswer({required String roomId, required String sdp, required String sdpSig, String? to}) {
    _requireAuth('call_answer');
    // sdp ve sdpSig ASLA loglanmaz.
    SafeLog.event('ws_call_answer_send', {'roomId': roomId});
    _send(jsonEncode({'t': 'call_answer', 'roomId': roomId, 'sdp': sdp, 'sdpSig': sdpSig, if (to != null) 'to': to}));
  }

  @override
  void sendIceCandidate({required String roomId, required String candidate, String? to}) {
    _requireAuth('ice_candidate');
    // candidate ASLA loglanmaz (peer host/IP sızıntısı önlenir).
    SafeLog.event('ws_ice_candidate_send', {'roomId': roomId});
    _send(jsonEncode({'t': 'ice_candidate', 'roomId': roomId, 'candidate': candidate, if (to != null) 'to': to}));
  }

  @override
  void sendCallEnd({required String roomId, required String reason, String? to}) {
    _requireAuth('call_end');
    SafeLog.event('ws_call_end_send', {'roomId': roomId, 'reason': reason});
    _send(jsonEncode({'t': 'call_end', 'roomId': roomId, 'reason': reason, if (to != null) 'to': to}));
  }

  void ping() {
    _requireAuth('ping');
    _send(jsonEncode({'t': 'ping'}));
  }

  void _onFrame(String raw) {
    final Map<String, dynamic> j;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      j = decoded;
    } on FormatException {
      return; // geçersiz frame drop; içerik loglanmaz
    }
    final event = _parse(j);
    if (event == null) return;
    if (event is AuthOk) _authed = true;
    if (!_out.isClosed) _out.add(event);
    // auth_err → error/closed state: event yayınlandıktan sonra bağlantı kapanır.
    if (event is AuthErr) {
      _authFailed = true;
      unawaited(close());
    }
    // room_closed sunucu tarafı kapanıştır; transport zaten ardından done verir.
  }

  ServerEvent? _parse(Map<String, dynamic> j) {
    switch (j['t']) {
      case 'auth_ok':
        return AuthOk(j['memberId'] as String, j['role'] as String);
      case 'auth_err':
        return AuthErr(j['reason'] as String? ?? 'auth_err');
      case 'approved':
        return Approved(j['roomId'] as String, j['epoch'] as int);
      case 'peer_key_bundle':
        // CONTRACT-C3: identitySignPub + ephPubSig da taşınır (gateway şema ile zorunlu kılar).
        // Eksik gelirse '' → derive imza doğrulaması fail-closed reddeder (kimliksiz peer).
        return PeerKeyBundle(
          j['memberId'] as String,
          j['identityPub'] as String,
          j['ephPub'] as String,
          identitySignPub: j['identitySignPub'] as String? ?? '',
          ephPubSig: j['ephPubSig'] as String? ?? '',
        );
      case 'msg':
        return MsgIn(CryptoEnvelope.fromJson(j['env'] as Map<String, dynamic>));
      case 'delivery_failed':
        return DeliveryFailed(j['reason'] as String? ?? 'unknown', cid: j['cid'] as String?);
      case 'msg_ack':
        final cid = j['cid'];
        final delivered = j['delivered'];
        if (cid is! String || delivered is! int) return null; // bozuk ack drop
        return MsgAck(cid, delivered);
      case 'security_event':
        return SecurityEventIn(j['from'] as String, j['kind'] as String);
      case 'media_offer':
        return MediaOffer(
          j['from'] as String,
          j['mediaId'] as String,
          j['storageRef'] as String,
          CryptoEnvelope.fromJson(j['env'] as Map<String, dynamic>),
        );
      case 'media_opened':
        return MediaOpened(j['from'] as String, j['mediaId'] as String);
      case 'media_expired':
        return MediaExpired(j['mediaId'] as String);
      case 'media_deleted':
        return MediaDeleted(j['mediaId'] as String);
      case 'peer_left':
        return PeerLeft(j['memberId'] as String);
      case 'room_closed':
        return RoomClosed(j['reason'] as String);
      case 'pong':
        return const Pong();
      // CONTRACT-SIGNALING: peer_call_* OPAK relay — sdp/candidate parse edilir ama
      // ASLA loglanmaz (yukarıda içeriksiz meta bile yayınlanmaz).
      case 'peer_call_invite':
        return PeerCallInvite(
          j['from'] as String,
          (j['media'] as String?) == 'video' ? CallMediaKind.video : CallMediaKind.audio,
        );
      // CONTRACT-SDP-AUTH: imza alanı EKSİKSE boş string'e düşülür — istisna atmak
      // yerine akış devam eder ve doğrulama BAŞARISIZ olur (fail-closed). Böylece
      // imzayı düşüren bir gateway çağrıyı çökertmez, sessizce reddettirir.
      case 'peer_call_offer':
        return PeerCallOffer(
            j['from'] as String, j['sdp'] as String, (j['sdpSig'] as String?) ?? '');
      case 'peer_call_answer':
        return PeerCallAnswer(
            j['from'] as String, j['sdp'] as String, (j['sdpSig'] as String?) ?? '');
      case 'peer_ice_candidate':
        return PeerIceCandidate(j['from'] as String, j['candidate'] as String);
      case 'peer_call_end':
        return PeerCallEnd(j['from'] as String, j['reason'] as String);
      default:
        return null; // bilinmeyen event drop
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    await _sub.cancel();
    await _t.close();
    if (!_out.isClosed) await _out.close();
  }
}
