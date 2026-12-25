import 'dart:async';
import 'dart:convert' show utf8;
import 'package:flutter/foundation.dart';

import '../api/blob_transport.dart';
import '../api/http_token_gate_api.dart' show ApiException;
import '../api/token_gate_api.dart';
import '../crypto/client_crypto_bridge.dart';
import '../crypto/group_replay_guard.dart';
import '../crypto/group_sender_key.dart';
import '../crypto/media_envelope.dart';
import '../crypto/media_seal.dart';
import '../moderation/block_list_store.dart';
import '../safe_log.dart';
import '../security/capture_guard.dart';
import '../trust/trust_store.dart';
import '../ws/real_token_gate_socket.dart';
import '../ws/token_gate_socket.dart';
import 'delivery_status.dart';
import 'message_codec.dart';

export 'delivery_status.dart' show MessageDelivery, DeliveryFailure;

/// Oturum akışının gözlemlenebilir fazları (UI buna bağlanır).
enum SessionPhase {
  idle,
  joining, // REST /rooms/join devam ediyor
  waiting, // token doğrulandı; owner onayı bekleniyor
  connecting, // WS auth-first
  exchangingKeys, // key_bundle gönderildi; peer bekleniyor
  active, // E2EE oturum hazır
  closed, // room_closed + wipe summary
  error,
}

/// Açık çıkışın ([SessionController.requestLeave]) sonucu. Yerel çıkış HER ZAMAN olur;
/// bu değer yalnız sunucunun durumdan HABERDAR olup olmadığını söyler (dürüst geri bildirim).
enum LeaveOutcome {
  /// Sunucu çıkışı kaydetti (ya da oda sunucuda zaten yoktu); oda başkaları için sürüyor.
  left,

  /// Sunucu çıkışı kaydetti ve oda bu çıkışla kapandı (owner ya da son üye).
  roomClosed,

  /// Henüz üye değildik (onay bekleyen misafir) — bildirilecek üyelik yok.
  notMember,

  /// Sunucuya ulaşılamadı / yanıt alınamadı. Sunucu çıkışı ancak bağlantımızın
  /// düştüğünü fark edince öğrenir.
  notConfirmed,
}

/// UI'ya verilecek mesaj — plaintext yalnız E2EE açıldıktan SONRA bellekte tutulur.
@immutable
class ChatMessage {
  final String senderId;
  final String text;
  final bool mine;
  final int ts;

  /// Faz 6.15 — süreli mesaj: bu an geçince mesaj YEREL bellekten silinir
  /// (alıcı saatiyle hesaplanır; cihazlar arası saat kayması sayaç adaletini bozmaz).
  final int? expiresAtMs;

  /// 2.5 — yalnız GİDEN mesajda: istemci mesaj kimliği (sunucu ack korelasyonu).
  final String? cid;

  /// 2.5 — yalnız GİDEN mesajda teslim durumu; gelen mesajlarda null.
  final MessageDelivery? delivery;

  /// [MessageDelivery.sent] iken mesajın iletildiği çevrimiçi alıcı sayısı.
  final int deliveredCount;

  /// [MessageDelivery.failed] iken içeriksiz neden.
  final DeliveryFailure? failure;

  const ChatMessage({
    required this.senderId,
    required this.text,
    required this.mine,
    required this.ts,
    this.expiresAtMs,
    this.cid,
    this.delivery,
    this.deliveredCount = 0,
    this.failure,
  });

  /// Teslim durumu değişmiş YENİ kopya (diğer alanlar — süre dahil — korunur).
  ChatMessage withDelivery(MessageDelivery d, {int deliveredCount = 0, DeliveryFailure? failure}) =>
      ChatMessage(
        senderId: senderId,
        text: text,
        mine: mine,
        ts: ts,
        expiresAtMs: expiresAtMs,
        cid: cid,
        delivery: d,
        deliveredCount: deliveredCount,
        failure: failure,
      );
}

/// View-once medya teklifi (UI'da "1 kez aç" kartı). Server ct'yi açamaz.
/// `mediaKeyB64`/`mimeType` E2EE medya zarfından çözülür (yalnız CLIENT bellekte).
@immutable
class IncomingMedia {
  final String mediaId;
  final String storageRef;
  final String from;
  final String? mediaKeyB64; // ASLA loglanmaz/serialize edilmez
  final String? mimeType;
  final int sizeBytes;
  final bool viewOnce;

  /// Teklifin ALINDIĞI an (alıcı saati, ms). Sohbet akışında medyayı mesajlarla
  /// KRONOLOJİK sıralamak için gerekir.
  ///
  /// ZORUNLU tutuluyor (varsayılanı yok): varsayılan verilseydi, yeni bir üretim
  /// yolu ts'i geçirmeyi unuttuğunda medya sessizce yanlış yere düşerdi. Derleyicinin
  /// hatırlatması, kullanıcının bozuk sıra görmesinden iyidir.
  ///
  /// Gönderenin saati KULLANILMAZ: cihazlar arası saat kayması sıralamayı bozar ve
  /// karşı taraf ts'i uydurup medyayı listenin başına/sonuna çivileyebilirdi.
  final int ts;

  const IncomingMedia(
    this.mediaId,
    this.storageRef,
    this.from, {
    required this.ts,
    this.mediaKeyB64,
    this.mimeType,
    this.sizeBytes = 0,
    this.viewOnce = true,
  });
}

/// Gönderilen view-once medyanın gözlemlenebilir durumu (UI kartı).
enum OutgoingMediaStatus { sending, sent, opened, failed }

@immutable
class OutgoingMedia {
  final String mediaId;
  final OutgoingMediaStatus status;
  final int ts;

  /// 2.5 — media_offer'ın istemci kimliği; `sent` ancak sunucu ack'i delivered>0 derse.
  final String? cid;
  const OutgoingMedia(this.mediaId, this.status, this.ts, {this.cid});
  OutgoingMedia withStatus(OutgoingMediaStatus s) => OutgoingMedia(mediaId, s, ts, cid: cid);
}

/// Saat enjeksiyonu — test'te deterministik; üretimde gerçek zaman.
typedef NowMs = int Function();
int _systemNow() => DateTime.now().millisecondsSinceEpoch;

/// MVP oturum orkestratörü. Faz 6.6 transport + 6.3 crypto + 6.4 view-once +
/// 6.5 safety/trust çekirdeklerini TEK gözlemlenebilir akışta birleştirir.
///
/// GÜVENLİK / Zero-Trace:
///  - WS auth-first: ilk frame auth; öncesinde event yok.
///  - Sunucuya yalnız PUBLIC key bundle + OPAK envelope gider.
///  - Offline queue YOK: kapalı bağlantıda mesaj düşer (RealTokenGateSocket garantisi).
///  - Plaintext/jwt/token/ct ASLA loglanmaz (SafeLog yalnız içeriksiz meta).
class SessionController extends ChangeNotifier {
  final TokenGateApi api;
  final SelfKeys self;
  final String role; // 'owner' | 'participant'
  final RealTokenGateSocket Function() socketFactory;

  /// Bekleme kaynağı — testte zamanı beklemeden ilerletmek için enjekte edilir.
  final Future<void> Function(Duration) sleeper;

  /// Yeniden bağlanma bekleme merdiveni. Bitince dürüstçe hata gösterilir;
  /// sonsuza dek denemek pili tüketir ve kullanıcıyı belirsizlikte bırakır.
  static const List<Duration> _reconnectBeklemeleri = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 15),
    Duration(seconds: 30),
  ];

  int _reconnectDeneme = 0;

  /// Kapanış KASITLI mı (leave/dispose/oda kapandı)? Öyleyse yeniden bağlanılmaz.
  bool _kapatmaIstendi = false;
  final TrustStore trustStore;
  final CaptureGuard captureGuard;
  final NowMs _now;

  /// Şifreli blob taşıyıcı (presigned PUT/GET). Medya gönder/al için gerekir;
  /// verilmezse medya işlemleri kibarca reddedilir (false/null).
  final BlobTransport? blobTransport;

  /// Play UGC — YEREL engelleme listesi (identityPub kümesi). Verilmezse engelleme
  /// yalnız bu oturumun belleğinde yaşar (demo/test).
  final BlockListStore? blockList;

  /// Çıkış/kapatma isteklerinin üst süresi. Kullanıcı ekrandan çıkmak için bunu bekler;
  /// transport'un 15 sn'lik zaman aşımı burada fazla uzundur. Süre dolarsa yerel çıkış
  /// yine yapılır, sonuç dürüstçe "sunucu onaylamadı" olur.
  final Duration leaveTimeout;

  /// 2.5 — giden mesaj için sunucu teslim onayının (msg_ack) bekleneceği üst süre.
  /// Dolarsa mesaj dürüstçe "iletilmedi" olur (kullanıcı yeniden deneyebilir).
  final Duration ackTimeout;

  /// 2.4 — uygulama düzeyi heartbeat: bu aralıkla `ping` gönderilir. Art arda
  /// [heartbeatMissLimit] aralık boyunca sunucudan HİÇBİR frame gelmezse bağlantı
  /// yarı-açık sayılır, kapatılır ve yeniden bağlanma merdiveni başlar.
  final Duration heartbeatInterval;
  final int heartbeatMissLimit;

  SessionController({
    required this.api,
    required this.self,
    required this.role,
    required this.socketFactory,
    this.blobTransport,
    this.blockList,
    Future<void> Function(Duration)? sleeper,
    TrustStore? trustStore,
    CaptureGuard? captureGuard,
    NowMs now = _systemNow,
    Duration pollInterval = const Duration(seconds: 2),
    this.leaveTimeout = const Duration(seconds: 6),
    this.ackTimeout = const Duration(seconds: 10),
    this.heartbeatInterval = const Duration(seconds: 20),
    this.heartbeatMissLimit = 2,
  })  : trustStore = trustStore ?? TrustStore(),
        captureGuard = captureGuard ?? CaptureGuard(),
        sleeper = sleeper ?? Future<void>.delayed,
        _now = now,
        _pollInterval = pollInterval;

  SessionPhase _phase = SessionPhase.idle;
  String? _errorCode;
  String _roomId = '';
  int _epoch = 1;
  String _selfMemberId = '';

  RealTokenGateSocket? _socket;
  StreamSubscription<ServerEvent>? _sub;

  // ── Faz 6.17 — GRUP (pairwise E2EE, GROUP_ROOM_SPEC V1.5): peer-başına durum ──
  // 1:1 oda bu yapının tek-girdili özel hâlidir (tüm eski davranışlar korunur).
  final Map<String, E2eeSession> _sessions = {}; // memberId → pairwise session
  final Map<String, String> _safetyNumbers = {}; // memberId → 60 haneli SN
  final Map<String, TrustStatus> _peerTrust = {}; // memberId → trust
  final Map<String, _PeerBundle> _pendingPeers = {}; // changed iken bekleyen kimlikler
  final Set<String> _policySentTo = {}; // owner politikayı her peer'a BİR KEZ yollar

  // ── Play UGC — engelleme (yerel) ──
  /// memberId → peer'ın X25519 identityPub'ı (engelleme anahtarı). Peer ayrılınca
  /// SİLİNMEZ: ayrılmış birini de engelleyebilmek gerekir (memberId oda-içi tekildir).
  final Map<String, String> _peerIdentity = {};
  final Set<String> _blocked = {};
  bool _blockListLoaded = false;

  String _jwt = ''; // connect() JWT'si (requestClose için); ASLA loglanmaz.
  SecureMediaViewerController? _activeViewer; // aktif view-once viewer (capture olayları için)

  final List<ChatMessage> _messages = [];
  final List<IncomingMedia> _pendingMedia = [];
  final List<OutgoingMedia> _outgoingMedia = [];

  // ── 2.5 — teslim durumu ──
  /// cid → ack zaman aşımı sayacı (yalnız `sending` öğeler için).
  final Map<String, Timer> _ackTimers = {};
  String? _sendRejectReason;

  /// Son [sendText]/[retryMessage] REDDİNİN içeriksiz nedeni ('not_connected' |
  /// 'trust_changed'); UI composer'daki metni silmeden bunu gösterir.
  String? get sendRejectReason => _sendRejectReason;

  // ── 2.4 — heartbeat ──
  Timer? _heartbeatTimer;
  bool _inboundSinceTick = true;
  int _heartbeatMisses = 0;

  // ── Süreli mesajlar (opsiyonel; oda süresiyle İLGİSİ YOK) ──
  /// Oda mesaj politikası (sn). Owner oda kurarken seçer; guest policy mesajıyla devralır.
  /// null → süresiz. Politika E2EE policy mesajıyla iletilir (server görmez).
  int? messageTtlSec;

  // ── Faz 6.18 — SENDER-KEYS grup E2EE (≤100 kişi) ──
  /// Oda üye limiti. >2 → GRUP (sender-keys). Owner createRoom'dan; guest policy'den.
  /// Sender-keys grup mesajlarında O(1) maliyet sağlar (pairwise N² yerine).
  int _maxMembers = 2;
  // ignore: unnecessary_getters_setters
  set maxMembers(int v) => _maxMembers = v;
  /// Davet metni kapasiteye göre kurulduğu için UI bunu okur. Alan doğrudan
  /// açılmıyor: yazma yolu tek noktada kalsın (policy/createRoom dışından set edilmesin).
  // ignore: unnecessary_getters_setters
  int get maxMembers => _maxMembers;
  bool get isGroupRoom => _maxMembers > 2;

  SenderKeyState? _mySenderKey; // kendi sender key'imiz (epoch'lu)
  // Sender key üretimini ATOMİK kılan memo. `_mySenderKey ??= await generate()` bir YARIŞ
  // içeriyordu: çok-peer'e eşzamanlı dağıtımda (3+ üye) iki çağrı da null görüp AYRI anahtar
  // üretebiliyor, farklı peer'lar farklı anahtar alıp grup decrypt PATLIYORDU. Future'ı
  // senkron `??=` ile paylaştırınca tüm eşzamanlı çağrılar AYNI tek anahtarı alır.
  Future<SenderKeyState>? _mySenderKeyFut;
  final Map<String, SenderKeyState> _peerSenderKeys = {}; // memberId → sender key
  final Set<String> _senderKeySentTo = {}; // sender key'i ilettiğimiz peer'lar
  // AUDIT_2026-10-05 H3: grup zarfı replay koruması (pairwise'daki görülen-nonce'un karşılığı).
  final GroupReplayGuard _groupReplay = GroupReplayGuard();

  /// Grup zarfını göndereni adına doğrulayacak imza anahtarı. Peer bilinmiyorsa ya da kimliği
  /// değişmiş ve henüz onaylanmamışsa null → zarf düşer (çağrı yoluyla aynı fail-closed kural).
  String? _groupSignerPub(String senderId) {
    final peer = trustStore.get(senderId);
    if (peer == null || peer.status == TrustStatus.changed) return null;
    return peer.identityPub; // CONTRACT-C3: Ed25519 identitySignPub
  }

  /// İmzası doğrulanmış grup zarfını tek kez kabul eder; replay ise false.
  bool _acceptGroupOnce(CryptoEnvelope env) {
    if (_groupReplay.accept(env.senderId, env.epoch, env.nonce, env.ts)) return true;
    SafeLog.event('group_replay_dropped', {'roomId': _roomId, 'epoch': env.epoch});
    return false;
  }

  /// Kendi sender key'imizi tam BİR KEZ üretir (eşzamanlı çağrılar aynı Future'ı paylaşır).
  /// `??=` Future'a await'siz (senkron) atanır → check-await-assign yarışı ortadan kalkar.
  Future<SenderKeyState> _ensureMySenderKey() {
    return _mySenderKeyFut ??= SenderKeyState.generate(1).then((sk) {
      _mySenderKey = sk;
      return sk;
    });
  }

  Timer? _pruneTimer; // süreli mesajları yerelden silen 1 sn'lik tik

  // ── Onay orkestrasyonu (canlı/LOCAL PILOT). Demo'da kullanılmaz. ──
  Timer? _ownerApproveTimer; // OWNER: bekleyen adayları poll'la + onayla
  Timer? _guestPollTimer; // GUEST: waiting-status poll'la → onaylanınca connect
  final Set<String> _decidedCandidates = {}; // onay/ret verilmiş adaylar — tekrar sorulmaz
  String? _ownerJwt; // OWNER: lobi kararları için; yalnız REST header'ında, loglanmaz
  List<WaitingCandidate> _pendingCandidates = const [];

  /// OWNER: lobide karar bekleyen adaylar. Owner onaylayana kadar kimse odaya GİRMEZ.
  List<WaitingCandidate> get pendingCandidates => List.unmodifiable(_pendingCandidates);
  final Duration _pollInterval; // poll aralığı (test'te kısa verilebilir)

  // ── Gözlemlenebilir durum ──
  SessionPhase get phase => _phase;
  String? get errorCode => _errorCode;
  String get roomId => _roomId;

  // ── Faz 6.16 — çağrı katmanı bağlama noktaları (aynı auth'lu soket paylaşılır) ──
  /// Çağrı sinyalizasyonu için aktif soket (CallSignaling sarar). Bağlı değilse null.
  TokenGateSocket? get callSocket => _socket;

  /// Kendi memberId'miz (auth_ok'tan). Çağrı sinyallerinde 'from' eşlemesi için.
  String get selfMemberId => _selfMemberId;

  /// Member JWT — YALNIZ TURN kimlik bilgisi REST çağrısı için (in-process; loglanmaz).
  String get memberJwt => _jwt;
  bool get peerConnected => _sessions.isNotEmpty;

  /// Bağlı peer sayısı (grupta >1 olabilir; medya/çağrı yalnız 1 peer'da açık).
  int get peerCount => _sessions.length;

  /// Bağlı peer memberId'leri (grup sohbetinde gönderen etiketi için).
  List<String> get peerIds => List.unmodifiable(_sessions.keys);

  /// 1:1 geriye-uyum: tek peer'ın güvenlik numarası; grupta İLK peer'ınki
  /// (peer-başına tam liste için [safetyNumbers]).
  String? get safetyNumber =>
      _safetyNumbers.isEmpty ? null : _safetyNumbers.values.first;

  /// Peer-başına güvenlik numaraları (grup doğrulama listesi).
  Map<String, String> get safetyNumbers => Map.unmodifiable(_safetyNumbers);

  /// TOPLU trust (fail-closed birleşim): herhangi bir peer 'changed' → changed
  /// (gönderim TÜM odaya bloklanır); hepsi verified → verified; aksi unverified.
  TrustStatus get trust {
    if (_peerTrust.values.any((t) => t == TrustStatus.changed)) {
      return TrustStatus.changed;
    }
    if (_peerTrust.isNotEmpty &&
        _peerTrust.values.every((t) => t == TrustStatus.verified)) {
      return TrustStatus.verified;
    }
    return TrustStatus.unverified;
  }
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<IncomingMedia> get pendingMedia => List.unmodifiable(_pendingMedia);
  List<OutgoingMedia> get outgoingMedia => List.unmodifiable(_outgoingMedia);

  void _set(SessionPhase p, {String? error}) {
    _phase = p;
    _errorCode = error;
    notifyListeners();
  }

  /// GUEST: token ile katılım. TokenPlain YALNIZ buradan `/rooms/join`'e gider.
  /// Başarılı olursa `waiting` (owner onayı beklenir) — `waitingJwt` döner.
  Future<JoinResult?> joinWithToken(String token) async {
    _set(SessionPhase.joining);
    try {
      final r = await api.join(token: token, publicKey: self.identityPub);
      _roomId = r.roomId;
      _set(SessionPhase.waiting);
      return r;
    } on ApiException catch (e) {
      // İçeriksiz kod; token/JWT yansıtılmaz. Sunucunun whitelist'li kodu varsa o
      // (oda kapalı / bekleme listesi dolu … ayrımı), yoksa statü eşlemesi (G1).
      _set(SessionPhase.error, error: e.serverCode ?? e.code);
      return null;
    } on TimeoutException {
      _set(SessionPhase.error, error: 'timeout');
      return null;
    } on Object catch (e) {
      // Beklenmeyen hata (bozuk gövde vb.) — faz joining'de TAKILI KALMAZ. Yalnız tür loglanır.
      SafeLog.event('join_unexpected_error', {'type': e.runtimeType.toString()});
      _set(SessionPhase.error, error: 'unknown');
      return null;
    }
  }

  /// OWNER: WS'e bağlanır ve lobiyi İZLER — onay/ret kararı KULLANICINDIR.
  ///
  /// GÜVENLİK GEREKÇESİ: Davet token'ı bilerek tek başına yeterli değildir
  /// ("Token sadece WAITING ROOM bileti; chat erişimi vermez (approval ayrı)").
  /// Önceden burada OTOMATİK onay vardı — bu, iki kapıyı tek kapıya indiriyordu:
  /// sızmış bir davet (iletilen link, QR ekran görüntüsü) hiçbir insan kontrolü olmadan
  /// E2EE odaya düşüyordu. Üstelik lobi ekranı owner'a "siz onayladığınızda" diyordu,
  /// yani UI gerçeği yansıtmıyordu. Artık adaylar [pendingCandidates] ile UI'ya düşer;
  /// owner [approveCandidate] / [rejectCandidate] çağırır.
  Future<void> connectAsOwnerAndWatchLobby({
    required String ownerJwt,
    required String roomId,
  }) async {
    try {
      await connect(jwt: ownerJwt, roomId: roomId);
    } on Object catch (e) {
      // Soket kurulamadı (çevrimdışı / TLS). connecting'de takılı kalınmaz; lobi izlenmez.
      SafeLog.event('owner_connect_failed', {'type': e.runtimeType.toString()});
      _set(SessionPhase.error, error: 'network');
      return;
    }
    _ownerJwt = ownerJwt;
    _ownerApproveTimer?.cancel();
    _ownerApproveTimer = Timer.periodic(_pollInterval, (_) async {
      if (_phase == SessionPhase.closed || _phase == SessionPhase.error) {
        _ownerApproveTimer?.cancel();
        return;
      }
      try {
        final listed = await api.listWaiting(roomId: roomId, memberJwt: ownerJwt);
        // Engellenen kimlikler owner'a HİÇ gösterilmez; sessizce reddedilir.
        final candidates = _autoRejectBlocked(listed, roomId, ownerJwt);
        // Karar verilmiş adaylar listede kalmasın (sunucu silene dek tekrar görünebilir).
        final fresh = candidates
            .where((c) => !_decidedCandidates.contains(c.candidateId))
            .toList(growable: false);
        if (!_sameCandidates(fresh, _pendingCandidates)) {
          _pendingCandidates = fresh;
          notifyListeners();
        }
      } on ApiException catch (e) {
        SafeLog.event('owner_lobby_poll_error', {'code': e.code});
      } on Object catch (e) {
        // geçici (zaman aşımı / bozuk yanıt); bir sonraki tick'te tekrar denenir.
        SafeLog.event('owner_lobby_poll_error', {'type': e.runtimeType.toString()});
      }
    });
  }

  /// Lobide engellenmiş kimlikle (publicKey = misafirin identityPub'ı) bekleyen adayları
  /// BİR KEZ reddeder ve listeden çıkarır. Karar, reject sonucundan bağımsız işaretlenir:
  /// aday bir sonraki poll'da da owner'a gösterilmemeli.
  List<WaitingCandidate> _autoRejectBlocked(
      List<WaitingCandidate> candidates, String roomId, String ownerJwt) {
    if (_blocked.isEmpty) return candidates;
    final kept = <WaitingCandidate>[];
    for (final c in candidates) {
      if (!_blocked.contains(c.publicKey)) {
        kept.add(c);
        continue;
      }
      if (_decidedCandidates.add(c.candidateId)) {
        SafeLog.event('blocked_candidate_auto_rejected', {'roomId': roomId});
        unawaited(api
            .reject(roomId: roomId, candidateId: c.candidateId, memberJwt: ownerJwt)
            .catchError((Object e) {
          SafeLog.event('blocked_candidate_reject_error', {'roomId': roomId});
        }));
      }
    }
    return kept;
  }

  static bool _sameCandidates(List<WaitingCandidate> a, List<WaitingCandidate> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].candidateId != b[i].candidateId) return false;
    }
    return true;
  }

  /// OWNER: adayı onaylar → gerçek üye olur, misafir kendi poll'unda üyeliğini alır.
  Future<bool> approveCandidate(String candidateId) async {
    final jwt = _ownerJwt;
    if (jwt == null || _roomId.isEmpty) return false;
    try {
      await api.approve(roomId: _roomId, candidateId: candidateId, memberJwt: jwt);
      _decidedCandidates.add(candidateId);
      _pendingCandidates =
          _pendingCandidates.where((c) => c.candidateId != candidateId).toList(growable: false);
      SafeLog.event('owner_approved_candidate', {'roomId': _roomId});
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      SafeLog.event('owner_approve_error', {'code': e.code});
      _setActionError(e.serverCode ?? e.code);
      return false;
    } on Object catch (e) {
      SafeLog.event('owner_approve_error', {'type': e.runtimeType.toString()});
      _setActionError(e is TimeoutException ? 'timeout' : 'unknown');
      return false;
    }
  }

  /// OWNER: adayı REDDEDER. Sunucu davet token'ını da iptal eder → aynı davetle dönemez.
  Future<bool> rejectCandidate(String candidateId) async {
    final jwt = _ownerJwt;
    if (jwt == null || _roomId.isEmpty) return false;
    try {
      await api.reject(roomId: _roomId, candidateId: candidateId, memberJwt: jwt);
      _decidedCandidates.add(candidateId);
      _pendingCandidates =
          _pendingCandidates.where((c) => c.candidateId != candidateId).toList(growable: false);
      SafeLog.event('owner_rejected_candidate', {'roomId': _roomId});
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      SafeLog.event('owner_reject_error', {'code': e.code});
      _setActionError(e.serverCode ?? e.code);
      return false;
    } on Object catch (e) {
      SafeLog.event('owner_reject_error', {'type': e.runtimeType.toString()});
      _setActionError(e is TimeoutException ? 'timeout' : 'unknown');
      return false;
    }
  }

  /// Bir eylemin (onay/ret/kapatma) içeriksiz hata kodunu yazar; FAZI DEĞİŞTİRMEZ
  /// (oturum sürer, yalnız o eylem başarısız oldu — UI kısa bir uyarı gösterir).
  void _setActionError(String code) {
    _errorCode = code;
    notifyListeners();
  }

  /// GUEST (canlı/LOCAL PILOT): token ile katılır, onay için waiting-status poll'lar,
  /// onaylanınca kendi memberJwt'siyle WS'e bağlanır. TokenPlain yalnız join gövdesine gider.
  Future<void> joinAndAwaitApproval(String token) async {
    final joined = await joinWithToken(token); // hiçbir hata fırlatmaz (bkz. joinWithToken)
    if (joined == null) return; // hata → phase zaten error
    _guestPollTimer?.cancel();
    _guestPollTimer = Timer.periodic(_pollInterval, (_) async {
      if (_phase == SessionPhase.closed ||
          _phase == SessionPhase.error ||
          _socket != null) {
        _guestPollTimer?.cancel();
        return;
      }
      try {
        final outcome = await api.pollWaitingStatus(
          roomId: joined.roomId,
          candidateId: joined.candidateId,
          waitingJwt: joined.waitingJwt,
        );
        switch (outcome) {
          case WaitingPending():
            break; // owner henüz karar vermedi
          case WaitingRejected():
            // Owner reddetti. Sessizce beklemeye devam etmek YALAN olurdu.
            _guestPollTimer?.cancel();
            _set(SessionPhase.error, error: 'rejected_by_owner');
          case WaitingApproved(:final membership):
            _guestPollTimer?.cancel();
            try {
              await connect(jwt: membership.memberJwt, roomId: joined.roomId);
            } on Object catch (e) {
              SafeLog.event('guest_connect_failed', {'type': e.runtimeType.toString()});
              _set(SessionPhase.error, error: 'network');
            }
        }
      } on ApiException catch (e) {
        SafeLog.event('guest_poll_error', {'code': e.code});
      } on Object catch (e) {
        // geçici (zaman aşımı / bozuk yanıt); bir sonraki tick'te tekrar denenir.
        SafeLog.event('guest_poll_error', {'type': e.runtimeType.toString()});
      }
    });
  }

  /// Onay sonrası (veya owner için doğrudan) WS'e bağlanır: auth-first → key_bundle.
  /// `jwt` member/owner JWT'sidir; yalnız auth frame'inde taşınır, loglanmaz.
  Future<void> connect({required String jwt, required String roomId}) async {
    _roomId = roomId;
    _jwt = jwt;
    _kapatmaIstendi = false;
    _reconnectDeneme = 0;
    await _loadBlockList(); // ilk event'ten ÖNCE: engellenen kimlik hiç görünmesin
    await _baglantiKur();
  }

  /// Kalıcı engelleme listesini BİR KEZ yükler. Depo hatası NON-FATAL: oturum kurulur,
  /// engelleme bu oturumda bellekte çalışır (trust restore ile aynı ilke).
  Future<void> _loadBlockList() async {
    final store = blockList;
    if (_blockListLoaded || store == null) return;
    _blockListLoaded = true;
    try {
      _blocked.addAll(await store.load());
    } on Exception {
      SafeLog.event('block_list_load_failed', {'roomId': _roomId});
    }
  }

  /// Soketi (yeniden) kurar. connect() ve otomatik yeniden bağlanma ortak kullanır.
  Future<void> _baglantiKur() async {
    _set(SessionPhase.connecting);
    await _sub?.cancel();
    final socket = socketFactory();
    _socket = socket;
    _sub = socket.events.listen(_onEvent, onDone: _onSocketDone);
    // Native capture olaylarını bağla (Faz 6.9 ölü-kod düzeltmesi):
    //  - screenshot → içeriksiz security_event relay'i
    //  - capture/background → aktif view-once viewer'ı karart (black overlay)
    captureGuard.registerHandlers(
      onScreenshot: _onLocalScreenshot,
      onCaptureEvent: () => _activeViewer?.onCaptureEvent(),
      onBackground: () => _activeViewer?.onBackground(),
    );
    socket.authenticate(jwt: _jwt, roomId: _roomId);
  }

  /// Yerel screenshot tespiti → İÇERİKSİZ security_event relay'i (yalnız 'kind'; ct/plaintext YOK).
  void _onLocalScreenshot() {
    SafeLog.event('local_screenshot_detected', {'roomId': _roomId});
    try {
      _socket?.sendSecurityEvent(roomId: _roomId, kind: 'screenshot');
    } on StateError {
      // auth öncesi / kapalı bağlantı → relay YOK (Zero-Trace: kuyruk yok).
    }
  }

  /// Bağlantı koptu. ESKİDEN: doğrudan `error: connection_lost` → oturum ÖLÜRDÜ.
  ///
  /// Ekranı kilitlemek, başka uygulamaya geçmek ya da şebekenin bir saniye kesilmesi
  /// yetiyordu; kullanıcı odadan çıkıp yeniden girmeden hiçbir mesaj/çağrı almıyordu
  /// (cihaz testinde "süreklilik yok" olarak görüldü). Artık geri çekilmeli yeniden
  /// bağlanma denenir. Zero-Trace bozulmaz: offline KUYRUK YOKTUR — kopukken gelen
  /// mesajlar KAYBOLUR, yeniden bağlanma yalnız akışı geri açar.
  void _onSocketDone() {
    _stopHeartbeat();
    // Onay bekleyen giden mesajların ack'i artık GELEMEZ (sunucu ack'i eski bağlantıya
    // yazar). Belirsiz "gönderiliyor"da bırakmak yerine dürüstçe iletilmedi de.
    _failAllPending(DeliveryFailure.connection);
    if (_kapatmaIstendi) return; // leave/dispose → sessizce bitir
    if (_phase == SessionPhase.closed) return; // oda kapandı, yeniden bağlanma anlamsız
    unawaited(_yenidenBaglan());
  }

  // ── 2.4 — heartbeat / yarı-açık bağlantı tespiti ──────────────────────────────
  //
  // Yarı-açık bağlantı: TCP karşı uçta ölmüş (NAT tablosu düştü, şebeke değişti) ama
  // yerel soket bunu bilmiyor — `onDone` hiç gelmez, gönderilenler boşluğa gider ve
  // yeniden bağlanma ASLA başlamaz. dart:io'nun protokol ping'i (WsChannelTransport)
  // ilk savunmadır; bu ikinci, taşıyıcıdan bağımsız savunmadır ve fake'lerle test edilebilir.
  //
  // Kural: her [heartbeatInterval]'de bir `ping`. Bir aralık boyunca sunucudan HİÇBİR frame
  // (pong dahil) gelmediyse bir "kaçırma" sayılır; [heartbeatMissLimit] art arda kaçırmada
  // soket kapatılır ve mevcut yeniden bağlanma merdiveni başlatılır. Zaman kaynağı yok —
  // yalnız tik sayımı (test saatine/sistem saatine bağımlı değil).

  void _startHeartbeat() {
    _stopHeartbeat();
    final socket = _socket;
    if (socket == null) return;
    _inboundSinceTick = true;
    _heartbeatMisses = 0;
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) => _heartbeatTick(socket));
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void _heartbeatTick(RealTokenGateSocket socket) {
    if (!identical(_socket, socket) || _kapatmaIstendi) {
      _stopHeartbeat(); // bayat soketin tik'i — yeni bağlantının işine karışmaz
      return;
    }
    if (_inboundSinceTick) {
      _heartbeatMisses = 0;
    } else {
      _heartbeatMisses++;
    }
    if (_heartbeatMisses >= heartbeatMissLimit) {
      unawaited(_onHalfOpen(socket));
      return;
    }
    _inboundSinceTick = false;
    try {
      socket.ping();
    } on StateError {
      // Soket kapalı/auth bozuk → onDone zaten yeniden bağlanmayı yönetir.
    }
  }

  /// Yarı-açık bağlantı tespit edildi: eski soketi bırak, merdiveni başlat.
  /// onDone'a güvenilmez (yarı-açıkta hiç gelmeyebilir; close() el sıkışmayı bekleyip
  /// asılı kalabilir) → abonelik ÖNCE iptal edilir ki geç gelen onDone ikinci kez
  /// yeniden bağlanma başlatmasın.
  Future<void> _onHalfOpen(RealTokenGateSocket socket) async {
    _stopHeartbeat();
    SafeLog.event('ws_half_open_detected', {'roomId': _roomId});
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    unawaited(socket.close().catchError((Object _) {}));
    _failAllPending(DeliveryFailure.connection);
    if (_kapatmaIstendi || _phase == SessionPhase.closed) return;
    unawaited(_yenidenBaglan());
  }

  /// Artan bekleme ile yeniden bağlanma. Sınır aşılırsa dürüstçe hata gösterilir.
  Future<void> _yenidenBaglan() async {
    if (_kapatmaIstendi || _phase == SessionPhase.closed) return;

    if (_reconnectDeneme >= _reconnectBeklemeleri.length) {
      // Yeniden bağlanamadık — kullanıcı boşuna beklemesin.
      _set(SessionPhase.error, error: 'connection_lost');
      return;
    }
    final bekleme = _reconnectBeklemeleri[_reconnectDeneme];
    _reconnectDeneme++;
    _set(SessionPhase.connecting);
    SafeLog.event('reconnect_scheduled',
        {'roomId': _roomId, 'attempt': _reconnectDeneme});

    await sleeper(bekleme);
    if (_kapatmaIstendi || _phase == SessionPhase.closed) return;

    try {
      await _baglantiKur();
    } on Object {
      // Kurulum anında patladı → sıradaki denemeye geç.
      unawaited(_yenidenBaglan());
    }
  }

  Future<void> _onEvent(ServerEvent e) async {
    _inboundSinceTick = true; // 2.4: herhangi bir frame = bağlantı canlı
    switch (e) {
      case AuthOk(:final memberId):
        _selfMemberId = memberId;
        // Bağlantı geri geldi: bir sonraki kopuşta beklemeler baştan başlasın.
        _reconnectDeneme = 0;
        _startHeartbeat();
        await _sendKeyBundle();
      case AuthErr(:final reason):
        _set(SessionPhase.error, error: reason);
      case Approved(:final epoch):
        _epoch = epoch;
      case PeerKeyBundle(
          :final memberId,
          :final identityPub,
          :final identitySignPub,
          :final ephPub,
          :final ephPubSig
        ):
        await _onPeerKeyBundle(memberId, identityPub, identitySignPub, ephPub, ephPubSig);
      case MsgIn(:final env):
        await _onMsg(env);
      case DeliveryFailed(:final reason, :final cid):
        SafeLog.event('delivery_failed', {'reason': reason}); // cid loglanmaz
        if (cid != null) {
          // 2.5: belirli bir giden mesaj/medya başarısız — baloncuğu işaretle.
          _markFailed(cid, deliveryFailureFromReason(reason));
        } else {
          _errorCode = reason; // eski (korelasyonsuz) yol: peer_offline / rate_limited
          notifyListeners();
        }
      case MsgAck(:final cid, :final delivered):
        if (delivered > 0) {
          _markSent(cid, delivered);
        } else {
          _markFailed(cid, DeliveryFailure.offline);
        }
      case SecurityEventIn(:final from, :final kind):
        _onSecurityEvent(from, kind);
      case MediaOffer(:final from, :final mediaId, :final storageRef, :final env):
        await _onMediaOffer(from, mediaId, storageRef, env);
      case MediaExpired(:final mediaId):
        _pendingMedia.removeWhere((m) => m.mediaId == mediaId);
        notifyListeners();
      case PeerLeft(:final memberId):
        await _onPeerLeft(memberId);
      case MediaDeleted(:final mediaId):
        _pendingMedia.removeWhere((m) => m.mediaId == mediaId);
        notifyListeners();
      case RoomClosed(:final reason):
        _stopHeartbeat();
        _set(SessionPhase.closed, error: reason);
        // Inbound room_closed → bağlantıyı KAPAT (disconnect); mesajlaşma süremez.
        final s = _socket;
        if (s != null) unawaited(s.close());
      case PeerCallInvite() ||
            PeerCallOffer() ||
            PeerCallAnswer() ||
            PeerIceCandidate() ||
            PeerCallEnd():
        break; // CONTRACT-SIGNALING: çağrı sinyallerini CallController ele alır, SessionController değil.
      case MediaOpened(:final mediaId):
        // Alıcı medyayı açtı → gönderen kartı 'opened' olur (içeriksiz bildirim).
        final i = _outgoingMedia.indexWhere((m) => m.mediaId == mediaId);
        if (i >= 0) {
          _outgoingMedia[i] = _outgoingMedia[i].withStatus(OutgoingMediaStatus.opened);
          notifyListeners();
        }
      case Pong():
        break; // içeriksiz; UI etkisi yok
    }
  }

  Future<void> _sendKeyBundle() async {
    _set(SessionPhase.exchangingKeys);
    // CONTRACT-C3: ephPub'ı kendi Ed25519 identity signing key'imizle imzala (detached).
    final ephPubSig = await self.sign.signEphPub(self.eph.publicKey);
    _socket?.sendKeyBundle(
      roomId: _roomId,
      identityPub: self.identityPub,
      ephPub: self.eph.publicKey,
      identitySignPub: self.identitySignPub,
      ephPubSig: ephPubSig,
    );
  }

  Future<void> _onPeerKeyBundle(
    String memberId,
    String identityPub,
    String identitySignPub,
    String ephPub,
    String ephPubSig,
  ) async {
    // Aynı peer'ın bundle'ı tekrar gelirse (reconnect/replay) ve session zaten varsa
    // trust-change kontrolü yine yapılır; değişmediyse mevcut session korunur.
    final change = await trustStore.observe(memberId, identitySignPub, _now());
    _peerTrust[memberId] = change.status;

    if (change.changed) {
      // H7: Mid-session kimlik değişimi → session'ı SESSİZCE DEĞİŞTİRME. Eski session
      // korunur; toplu trust 'changed' olduğundan gönderim TÜM odaya bloklanır.
      // Yeniden doğrulama AÇIK aksiyon ister (acceptChangedIdentity).
      _pendingPeers[memberId] =
          _PeerBundle(memberId, identityPub, identitySignPub, ephPub, ephPubSig);
      SafeLog.event('peer_identity_changed', {'roomId': _roomId});
      notifyListeners();
      return;
    }

    _peerIdentity[memberId] = identityPub; // engelleme anahtarı (kimlik değişmedi)

    if (_sessions.containsKey(memberId)) {
      notifyListeners();
      return; // kimlik aynı, session mevcut — yeniden türetme yok
    }

    try {
      _sessions[memberId] = await E2eeSession.derive(
        self,
        PublicKeyBundle(identityPub, ephPub,
            identitySignPub: identitySignPub, ephPubSig: ephPubSig),
      );
      // Safety number Ed25519 identitySignPub üzerinden (out-of-band bu anahtarı doğrular).
      _safetyNumbers[memberId] =
          await createSafetyNumber(self.identitySignPub, identitySignPub, _roomId);
      _set(SessionPhase.active);
      // Faz 6.15: owner oda politikasını bu peer'a iletir (peer-başına bir kez).
      unawaited(_sendPolicyIfOwner(memberId));
      // Faz 6.18: GRUP → kendi sender key'imizi bu yeni peer'a pairwise kanaldan ilet.
      if (isGroupRoom) unawaited(_distributeSenderKey(memberId));
    } on CryptoError catch (_) {
      _set(SessionPhase.error, error: 'key_exchange_failed');
    }
  }

  /// Kendi sender key'imizi (yoksa üretip) verilen peer'a pairwise kanaldan iletir.
  /// Sender key SECRET → yalnız pairwise-E2EE zarf içinde taşınır; ASLA yayınlanmaz/loglanmaz.
  Future<void> _distributeSenderKey(String memberId) async {
    if (!isGroupRoom) return;
    if (_senderKeySentTo.contains(memberId)) return;
    final session = _sessions[memberId];
    final socket = _socket;
    if (session == null || socket == null) return;
    final sk = await _ensureMySenderKey();
    _senderKeySentTo.add(memberId);
    final env = await session.seal(
      SealParams(
        roomId: _roomId,
        senderId: _selfMemberId,
        epoch: _epoch,
        ts: _now(),
        ephPub: self.eph.publicKey,
      ),
      encodeSenderKeyMessage(sk.epoch, sk.keyB64),
    );
    socket.sendMsg(env, to: memberId);
    SafeLog.event('sender_key_distributed', {'roomId': _roomId, 'epoch': sk.epoch});
  }

  Future<void> _onMsg(CryptoEnvelope env) async {
    // Faz 6.18: GRUP mesajı (sender-keys) alg ile ayırt edilir; GÖNDERENİN sender key'iyle açılır.
    if (env.alg == groupCipherAlg) {
      final sk = _peerSenderKeys[env.senderId];
      if (sk == null) return; // sender key henüz dağıtılmadı → drop (Zero-Trace)
      final signerPub = _groupSignerPub(env.senderId);
      if (signerPub == null) return; // gönderen doğrulanamaz → drop
      try {
        final wire = await openGroup(sk, env, signerPub: signerPub);
        if (!_acceptGroupOnce(env)) return;
        // Grup mesajları tel formatı v2 taşır (süreli mesaj desteği); çöz.
        if (decodeMessage(wire) case TextPayload(:final body, :final ttlSec)) {
          _addIncomingText(env.senderId, body, env.ts, ttlSec: ttlSec);
        }
      } on DecryptError catch (_) {
        SafeLog.event('group_decrypt_failed', {'roomId': _roomId, 'epoch': env.epoch});
      }
      return;
    }

    // Pairwise: zarfı yalnız GÖNDERENLE olan session açabilir (kontrol + 1:1 mesaj).
    final session = _sessions[env.senderId];
    if (session == null) return; // henüz hazır değil / bilinmeyen gönderen → drop (Zero-Trace)
    try {
      final plaintext = await session.open(env);
      switch (decodeMessage(plaintext)) {
        case TextPayload(:final body, :final ttlSec):
          _addIncomingText(env.senderId, body, env.ts, ttlSec: ttlSec);
        case PolicyPayload(:final msgTtlSec, :final maxMembers):
          // Guest, owner'ın oda politikasını devralır (grup modu dahil).
          if (role != 'owner') {
            messageTtlSec = msgTtlSec;
            if (maxMembers != null && maxMembers > _maxMembers) {
              _maxMembers = maxMembers; // grup modu aktifleşir
              // Grup olduğunu öğrendik → kendi sender key'imizi tüm mevcut peer'lara dağıt.
              for (final pid in _sessions.keys) {
                unawaited(_distributeSenderKey(pid));
              }
            }
            SafeLog.event('policy_adopted',
                {'roomId': _roomId, 'msgTtl': msgTtlSec ?? 0, 'max': maxMembers ?? 0});
            notifyListeners();
          }
        case SenderKeyPayload(:final epoch, :final keyB64):
          // Peer'ın sender key'i geldi → sakla (grup mesajlarını bununla açacağız).
          // En yüksek epoch kazanır (rotasyon sonrası eski anahtar gölgelenmez).
          final existing = _peerSenderKeys[env.senderId];
          if (existing == null || epoch >= existing.epoch) {
            _peerSenderKeys[env.senderId] =
                SenderKeyState.fromBytes(epoch, SenderKeyState.keyFromB64(keyB64));
            SafeLog.event('sender_key_received', {'roomId': _roomId, 'epoch': epoch});
          }
      }
    } on DecryptError catch (_) {
      SafeLog.event('decrypt_failed', {'roomId': _roomId, 'epoch': env.epoch});
    }
  }

  /// Faz 6.18 — bir üye ayrıldı: onun pairwise/sender-key durumunu sil VE grup ise
  /// KENDİ sender key'imizi yeni epoch'a döndürüp kalan üyelere yeniden dağıt.
  /// Böylece ayrılan üye (eski sender key'i saklasa bile) sonraki mesajları OKUYAMAZ.
  Future<void> _onPeerLeft(String memberId) async {
    _sessions.remove(memberId);
    _safetyNumbers.remove(memberId);
    _peerTrust.remove(memberId);
    _peerSenderKeys.remove(memberId);
    _groupReplay.forget(memberId);
    _pendingPeers.remove(memberId);
    _senderKeySentTo.remove(memberId);
    _policySentTo.remove(memberId);

    if (isGroupRoom && _mySenderKey != null) {
      // Epoch rotasyonu: taze sender key üret, mevcut tüm peer'lara yeniden dağıt.
      final nextEpoch = _mySenderKey!.epoch + 1;
      final rotated = await SenderKeyState.generate(nextEpoch);
      _mySenderKey = rotated;
      // Memo'yu da rotasyona eşle → sonraki dağıtım/seal AYNI yeni anahtarı kullanır.
      _mySenderKeyFut = Future.value(rotated);
      _senderKeySentTo.clear();
      for (final pid in _sessions.keys) {
        unawaited(_distributeSenderKey(pid));
      }
      SafeLog.event('sender_key_rotated', {'roomId': _roomId, 'epoch': nextEpoch});
    }
    notifyListeners();
  }

  /// TEST kancası: gerçek `peer_left` olayını taklit eder (fake transport
  /// disconnect'i sunucu-tarafı yayın üretmediği için).
  @visibleForTesting
  Future<void> debugSimulatePeerLeft(String memberId) => _onPeerLeft(memberId);

  /// TEST kancası: bir peer için SAKLANAN sender key durumu (PCS lock-out
  /// doğrulaması için — çıkarılan üyenin ELİNDE kalan eski key ile açamadığını kanıtlar).
  @visibleForTesting
  SenderKeyState? debugPeerSenderKey(String memberId) => _peerSenderKeys[memberId];

  /// Gelen düz metni mesaj listesine ekler (grup + pairwise ortak yol).
  void _addIncomingText(String senderId, String body, int ts, {int? ttlSec}) {
    if (isBlocked(senderId)) return; // engellenen kişinin metni hiç eklenmez
    _messages.add(ChatMessage(
      senderId: senderId,
      text: body,
      mine: false,
      ts: ts,
      // Süre ALICI saatiyle başlar (cihazlar arası saat kayması sayacı bozamaz).
      expiresAtMs: ttlSec != null ? _now() + ttlSec * 1000 : null,
    ));
    if (ttlSec != null) _ensurePruneTimer();
    notifyListeners();
  }

  /// Owner, oda politikasını (mesaj süresi + kapasite) HER YENİ peer'a E2EE iletir
  /// (pairwise session'ı ile; peer-başına bir kez).
  Future<void> _sendPolicyIfOwner(String memberId) async {
    if (role != 'owner' || _policySentTo.contains(memberId)) return;
    // Grup odasında policy DAİMA gönderilir (guest grup modunu buradan öğrenir);
    // 1:1'de yalnız süreli mesaj politikası varsa.
    if (!isGroupRoom && messageTtlSec == null) return;
    final session = _sessions[memberId];
    final socket = _socket;
    if (session == null || socket == null) return;
    _policySentTo.add(memberId);
    final env = await session.seal(
      SealParams(
        roomId: _roomId,
        senderId: _selfMemberId,
        epoch: _epoch,
        ts: _now(),
        ephPub: self.eph.publicKey,
      ),
      encodePolicyMessage(
          msgTtlSec: messageTtlSec,
          maxMembers: isGroupRoom ? _maxMembers : null),
    );
    socket.sendMsg(env, to: memberId);
    SafeLog.event('policy_sent', {'roomId': _roomId, 'msgTtl': messageTtlSec ?? 0});
  }

  /// Süreli mesaj temizleyicisi: saniyede bir süresi geçenleri YERELDEN siler.
  void _ensurePruneTimer() {
    if (_pruneTimer != null) return;
    _pruneTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = _now();
      final before = _messages.length;
      _messages.removeWhere((m) => m.expiresAtMs != null && m.expiresAtMs! <= now);
      if (_messages.length != before) notifyListeners();
    });
  }

  void _onSecurityEvent(String from, String kind) {
    if (kind == 'peer_identity_changed') _peerTrust[from] = TrustStatus.changed;
    SafeLog.event('peer_security_event', {'kind': kind});
    notifyListeners();
  }

  Future<void> _onMediaOffer(
      String from, String mediaId, String storageRef, CryptoEnvelope env) async {
    // Engellenen kişinin medya teklifi açılmadan düşer (anahtar zarfı bile çözülmez).
    if (isBlocked(from)) return;
    try {
      // Zarf GRUP mu pairwise mi — mesajlarda olduğu gibi `alg` ayırt eder.
      final MediaEnvelopePayload payload;
      if (env.alg == groupCipherAlg) {
        // GRUP: gönderenin sender key'i gerekir; henüz dağıtılmadıysa drop (Zero-Trace).
        // Relay'in verdiği `from` ile zarfın imzalı senderId'si aynı olmalı.
        if (env.senderId != from) return;
        final sk = _peerSenderKeys[from];
        if (sk == null) return;
        final signerPub = _groupSignerPub(from);
        if (signerPub == null) return; // gönderen doğrulanamaz → drop
        payload = await openGroupMediaEnvelope(sk, env, signerPub: signerPub);
        if (!_acceptGroupOnce(env)) return;
      } else {
        // Pairwise: medya zarfını yalnız GÖNDERENLE olan session açabilir.
        final session = _sessions[from];
        if (session == null) return; // oturum hazır değil → drop (Zero-Trace)
        payload = await openMediaEnvelope(session, env);
      }
      // Anti-substitution: zarftaki mediaId event'teki ile eşleşmeli (relay medyayı
      // başka bir blob'a yönlendiremez — key/mediaId bağı E2EE içinde).
      if (payload.mediaId != mediaId) {
        SafeLog.event('media_offer_id_mismatch', {'roomId': _roomId});
        return;
      }
      _pendingMedia.add(IncomingMedia(
        mediaId,
        storageRef,
        from,
        ts: _now(), // ALICI saati — sıralama gönderenin saatine emanet edilmez
        mediaKeyB64: payload.mediaKey,
        mimeType: payload.mimeType,
        sizeBytes: payload.sizeBytes,
        viewOnce: payload.viewOnce,
      ));
      notifyListeners();
    } on DecryptError catch (_) {
      // Zarf açılamadı/şema-dışı → teklif reddedilir (fail-closed; içerik loglanmaz).
      SafeLog.event('media_envelope_rejected', {'roomId': _roomId});
    }
  }

  /// View-once GÖRÜNTÜ gönderir (Faz 6.13). Akış (MEDIA_STORAGE_SPEC §1):
  ///   EXIF strip + şifrele (sealMedia, fail-closed) → upload session (REST)
  ///   → şifreli blob presigned PUT → media key E2EE zarfla → media_offer (WS, OPAK).
  /// Sunucu HİÇBİR adımda düz medyayı/anahtarı görmez. trust=changed → REDDEDİLİR.
  Future<bool> sendViewOnceImage(
    Uint8List bytes,
    String mimeType, {
    int ttlSec = 300,
  }) async {
    if (trust == TrustStatus.changed) {
      SafeLog.event('media_send_blocked_trust_changed', {'roomId': _roomId});
      return false;
    }
    // Faz 6.24: GRUP MEDYA açık. Blob zaten simetrik mediaKey ile şifreli; grupta
    // çoğaltılması gereken tek şey ANAHTAR ZARFI ve o da sender-key ile bir kez
    // mühürlenip yayınlanır (peer başına zarf çoğaltma YOK).
    if (_sessions.isEmpty) return false;
    final socket = _socket;
    final blobs = blobTransport;
    if (socket == null || blobs == null || _phase != SessionPhase.active) {
      return false;
    }

    // 1) Upload session (metadata-only; boyut şifreli blob boyutu değil kaba üst sınır —
    //    önce seal edilmeli ki gerçek blob boyutu bilinsin; bu yüzden seal önce yapılır).
    //    mediaId, AEAD ad'ı olarak medyayı kimliğe bağlar → önce createMedia gerekir;
    //    fakat sizeBytes için blob boyutu gerekir. Çözüm: strip+seal iki adım —
    //    ad'sız değil, mediaId alındıktan SONRA seal (tek seal, ad=mediaId).
    final int approxSize = bytes.length + 64; // nonce+mac payı; policy üst sınırı için yeterli
    final OutgoingMedia marker;
    try {
      final created = await api.createMedia(
        roomId: _roomId,
        memberJwt: _jwt,
        sizeBytes: approxSize,
        contentType: 'application/octet-stream', // server'ı kör tutar
        ttlSec: ttlSec,
        viewOnce: true,
        // GRUP VIEW-ONCE: medya, alıcıların HEPSİ açınca silinir. Beklenen sayı
        // gönderim anında dondurulur — sonradan katılan biri beklenenlere eklenseydi
        // medya hiç kapanmazdı. Açmayan kalırsa TTL dolunca silinir.
        expectedOpens: _sessions.length,
      );

      marker = OutgoingMedia(created.mediaId, OutgoingMediaStatus.sending, _now(),
          cid: newClientMessageId());
      _outgoingMedia.add(marker);
      notifyListeners();

      // 2) EXIF strip + şifrele. ad=mediaId → blob başka medya kimliğiyle AÇILAMAZ.
      final sealed = await sealMedia(bytes, mimeType, ad: utf8.encode(created.mediaId));

      // 3) Şifreli blob'u presigned PUT ile depoya yaz (server içerik görmez).
      await blobs.putBytes(created.uploadUrl, sealed.blob);

      // 4) Media key + metadata'yı E2EE zarfla → media_offer (OPAK relay).
      final payload = MediaEnvelopePayload(
        mediaKey: sealed.mediaKeyB64,
        mediaId: created.mediaId,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        viewOnce: true,
        ttlSec: ttlSec,
      );
      final params = SealParams(
        roomId: _roomId,
        senderId: _selfMemberId,
        epoch: _epoch,
        ts: _now(),
        ephPub: self.eph.publicKey,
      );
      // Grupta sender-key ile TEK zarf → odaya yayın. 1:1'de pairwise (eski yol aynen).
      final env = isGroupRoom
          ? await createGroupMediaEnvelope(await _ensureMySenderKey(), params, payload,
              signer: self.sign)
          : await createMediaEnvelope(_sessions.values.first, params, payload);

      // 2.5: kart `sending` kalır; sunucunun msg_ack'i (cid) delivered>0 derse `sent`,
      // 0 / peer_offline / zaman aşımı / kopma → `failed`. (Medya için yeniden deneme YOK:
      // blob tek-kullanımlık yüklendi; kullanıcı görüntüyü yeniden gönderir.)
      final cid = marker.cid!;
      _armAckTimer(cid);
      try {
        socket.sendMediaOffer(
          roomId: _roomId,
          mediaId: created.mediaId,
          storageRef: created.storageRef,
          env: env,
          cid: cid,
        );
      } on StateError {
        _markFailed(cid, DeliveryFailure.connection);
        return false;
      }
      SafeLog.event('media_sent', {'roomId': _roomId, 'mediaId': created.mediaId});
      return true;
    } on ApiException catch (e) {
      _errorCode = e.code;
      _markLastOutgoingFailed();
      return false;
    } on BlobTransportError catch (e) {
      _errorCode = e.code;
      _markLastOutgoingFailed();
      return false;
    } on MediaError catch (_) {
      // Desteklenmeyen tip / strip hatası — fail-closed, upload YAPILMADI.
      SafeLog.event('media_seal_rejected', {'roomId': _roomId});
      _errorCode = 'unsupported_media';
      _markLastOutgoingFailed();
      return false;
    } on TimeoutException {
      _errorCode = 'server_error';
      _markLastOutgoingFailed();
      return false;
    }
  }

  void _markLastOutgoingFailed() {
    if (_outgoingMedia.isNotEmpty) {
      final last = _outgoingMedia.last;
      if (last.status == OutgoingMediaStatus.sending) {
        _outgoingMedia[_outgoingMedia.length - 1] =
            last.withStatus(OutgoingMediaStatus.failed);
      }
    }
    notifyListeners();
  }

  /// Gelen view-once medyayı açar: REST open (tek-kez claim) → şifreli blob GET →
  /// unseal (ad=mediaId) → düz baytlar YALNIZ çağırana (bellek) döner; diske yazılmaz.
  /// Başarıda peer'a içeriksiz `media_opened` gider ve teklif listeden düşer.
  /// Hata → null (errorCode set edilir); ikinci açılış server'da reddedilir.
  Future<Uint8List?> openIncomingMedia(IncomingMedia media) async {
    final blobs = blobTransport;
    final key = media.mediaKeyB64;
    if (blobs == null || key == null) return null;
    try {
      final opened = await api.openMedia(mediaId: media.mediaId, memberJwt: _jwt);
      final blob = await blobs.getBytes(opened.downloadUrl);
      final plain = await unsealMedia(blob, key, ad: utf8.encode(media.mediaId));
      _pendingMedia.removeWhere((m) => m.mediaId == media.mediaId);
      try {
        _socket?.sendMediaOpened(roomId: _roomId, mediaId: media.mediaId);
      } on StateError {
        // bağlantı kapalı → bildirim düşer (Zero-Trace: kuyruk yok)
      }
      SafeLog.event('media_opened_local', {'roomId': _roomId, 'mediaId': media.mediaId});
      notifyListeners();
      return plain;
    } on ApiException catch (e) {
      // 403 → view-once zaten açılmış / süresi dolmuş (içeriksiz kod).
      _errorCode = e.code == 'forbidden' ? 'media_consumed' : e.code;
      _pendingMedia.removeWhere((m) => m.mediaId == media.mediaId);
      notifyListeners();
      return null;
    } on BlobTransportError catch (e) {
      _errorCode = e.code;
      notifyListeners();
      return null;
    } on MediaError catch (_) {
      // Yanlış anahtar / bozuk blob → içerik yok (fail-closed).
      SafeLog.event('media_unseal_failed', {'roomId': _roomId, 'mediaId': media.mediaId});
      _errorCode = 'media_decrypt_failed';
      _pendingMedia.removeWhere((m) => m.mediaId == media.mediaId);
      notifyListeners();
      return null;
    } on TimeoutException {
      _errorCode = 'server_error';
      notifyListeners();
      return null;
    }
  }

  /// E2EE metin gönderir. GRUP: sender-key ile BİR KEZ mühürlenip odaya yayınlanır;
  /// 1:1: peer'ın pairwise session'ıyla.
  ///
  /// 2.5 — DÖNÜŞ SÖZLEŞMESİ:
  ///  - `false`: gönderim KABUL EDİLMEDİ (oturum/soket yok, faz aktif değil ya da kimlik
  ///    değişti). Mesaj listeye EKLENMEZ; [sendRejectReason] nedenini verir. UI composer'daki
  ///    metni SİLMEMELİDİR.
  ///  - `true`: mesaj giden listesine `sending` olarak girdi (metin artık baloncukta yaşar).
  ///    Sonra: msg_ack delivered>0 → `sent`; delivered 0 / peer_offline / [ackTimeout] /
  ///    bağlantı kopması → `failed` (dokun → [retryMessage]). Soket gönderim anında kapalı
  ///    çıkarsa mesaj HEMEN `failed(connection)` olur.
  Future<bool> sendText(String plaintext) async {
    if (!_canSend()) return false;
    final ts = _now();
    final ttl = messageTtlSec; // Faz 6.15: oda politikası süreli mesaj istiyorsa tel'e yazılır
    final cid = newClientMessageId();
    // Gönderimden ÖNCE listeye girer: ack (asenkron) geldiğinde bulunacak bir baloncuk olsun.
    _messages.add(ChatMessage(
      senderId: _selfMemberId,
      text: plaintext,
      mine: true,
      ts: ts,
      expiresAtMs: ttl != null ? ts + ttl * 1000 : null,
      cid: cid,
      delivery: MessageDelivery.sending,
    ));
    if (ttl != null) _ensurePruneTimer();
    notifyListeners();
    await _transmitText(cid, plaintext, ts);
    return true;
  }

  /// 2.5 — başarısız giden mesajı YENİDEN gönderir: düz metin bellekteki baloncuktan alınır,
  /// TAZE nonce + güncel zaman damgasıyla yeniden mühürlenir.
  ///
  /// KARAR: AYNI cid korunur. Baloncuk kimliği değişmez (UI yerinde güncellenir) ve ilk
  /// denemenin geç gelen bir ack'i ("aslında iletilmişti") yine DOĞRU baloncuğu `sent` yapar.
  /// Bedeli: zaman aşımından sonra yeniden denenen ve aslında ilk seferde iletilmiş bir
  /// mesaj karşı tarafta iki kez görünebilir — sunucu saklamadığı için tekilleştirme yoktur.
  ///
  /// Dönüş: yeniden gönderim başladıysa true; mesaj yok / başarısız değil / bağlantı yoksa false.
  Future<bool> retryMessage(String cid) async {
    _sendRejectReason = null;
    final i = _messages.indexWhere((m) => m.mine && m.cid == cid);
    if (i < 0 || _messages[i].delivery != MessageDelivery.failed) return false;
    if (!_canSend()) return false;
    final m = _messages[i];
    _messages[i] = m.withDelivery(MessageDelivery.sending);
    notifyListeners();
    SafeLog.event('msg_retry', {'roomId': _roomId});
    await _transmitText(cid, m.text, _now());
    return true;
  }

  /// Gönderim ön koşulları; değilse içeriksiz red nedenini yazar.
  bool _canSend() {
    if (trust == TrustStatus.changed) {
      // H7: HERHANGİ bir peer'ın kimliği değiştiyse gönderim TÜM odaya REDDEDİLİR —
      // hiçbir frame yayınlanmaz. Yeniden doğrulama gerekir.
      SafeLog.event('send_blocked_trust_changed', {'roomId': _roomId});
      _sendRejectReason = 'trust_changed';
      return false;
    }
    if (_sessions.isEmpty || _socket == null || _phase != SessionPhase.active) {
      _sendRejectReason = 'not_connected';
      return false;
    }
    _sendRejectReason = null;
    return true;
  }

  /// Metni mühürleyip [cid] ile gönderir ve ack sayacını kurar. Soket kapalıysa
  /// (dart:io sink kapandıktan sonra StateError) mesaj anında failed(connection).
  Future<void> _transmitText(String cid, String plaintext, int ts) async {
    final socket = _socket;
    if (socket == null || !socket.isConnected) {
      _markFailed(cid, DeliveryFailure.connection);
      return;
    }
    _armAckTimer(cid);
    final wire = encodeTextMessage(plaintext, ttlSec: messageTtlSec);
    final params = SealParams(
      roomId: _roomId,
      senderId: _selfMemberId,
      epoch: _epoch,
      ts: ts,
      ephPub: self.eph.publicKey,
    );
    try {
      if (isGroupRoom) {
        // Faz 6.18: SENDER-KEYS — BİR KEZ şifrele, odaya YAYINLA (O(1)). 100 kişide bile
        // tek şifreleme + tek gönderim. Sender key her peer'a pairwise dağıtıldı.
        final mySk = await _ensureMySenderKey();
        final env = await sealGroup(mySk, params, wire, signer: self.sign);
        socket.sendMsg(env, cid: cid); // `to` YOK → relay odaya yayınlar
      } else {
        // 1:1 (pairwise): tek peer'a kendi session'ıyla mühürle.
        for (final entry in _sessions.entries.toList()) {
          final env = await entry.value.seal(params, wire);
          socket.sendMsg(env, to: entry.key, cid: cid);
        }
      }
    } on StateError {
      // Soket gönderim anında kapalı / auth bozuk → kuyruk YOK, dürüstçe iletilmedi.
      _markFailed(cid, DeliveryFailure.connection);
    }
  }

  void _armAckTimer(String cid) {
    _ackTimers.remove(cid)?.cancel();
    _ackTimers[cid] = Timer(ackTimeout, () {
      _ackTimers.remove(cid);
      _markFailed(cid, DeliveryFailure.timeout);
    });
  }

  /// `sending` olan giden mesajı/medyayı `sent` yapar. Zaten sonuçlanmış öğeye dokunmaz
  /// (geç gelen ack, zaman aşımıyla düşmüş baloncuğu kendiliğinden "iletildi" YAPMAZ —
  /// kullanıcı yeniden denediyse yeni deneme zaten `sending`'dir ve onu kapatır).
  void _markSent(String cid, int delivered) {
    _ackTimers.remove(cid)?.cancel();
    final i = _messages.indexWhere((m) => m.mine && m.cid == cid);
    if (i >= 0 && _messages[i].delivery == MessageDelivery.sending) {
      _messages[i] = _messages[i].withDelivery(MessageDelivery.sent, deliveredCount: delivered);
      notifyListeners();
      return;
    }
    final j = _outgoingMedia.indexWhere((m) => m.cid == cid);
    if (j >= 0 && _outgoingMedia[j].status == OutgoingMediaStatus.sending) {
      _outgoingMedia[j] = _outgoingMedia[j].withStatus(OutgoingMediaStatus.sent);
      notifyListeners();
    }
  }

  void _markFailed(String cid, DeliveryFailure failure) {
    _ackTimers.remove(cid)?.cancel();
    final i = _messages.indexWhere((m) => m.mine && m.cid == cid);
    if (i >= 0 && _messages[i].delivery == MessageDelivery.sending) {
      _messages[i] = _messages[i].withDelivery(MessageDelivery.failed, failure: failure);
      SafeLog.event('msg_not_delivered', {'roomId': _roomId, 'reason': failure.name});
      notifyListeners();
      return;
    }
    final j = _outgoingMedia.indexWhere((m) => m.cid == cid);
    if (j >= 0 && _outgoingMedia[j].status == OutgoingMediaStatus.sending) {
      _outgoingMedia[j] = _outgoingMedia[j].withStatus(OutgoingMediaStatus.failed);
      SafeLog.event('media_not_delivered', {'roomId': _roomId, 'reason': failure.name});
      notifyListeners();
    }
  }

  /// Bağlantı gitti: ack bekleyen her şey iletilmedi sayılır (ack eski bağlantıya düşer).
  void _failAllPending(DeliveryFailure failure) {
    for (final cid in _ackTimers.keys.toList()) {
      _markFailed(cid, failure);
    }
  }

  /// View-once viewer oluşturur (FLAG_SECURE'u açar). UI bunu kullanır;
  /// ilk açılış PASS, ikinci FAIL kuralı `SecureMediaViewerController`'da.
  Future<SecureMediaViewerController> openViewer({required int expiresAtMs}) async {
    await captureGuard.enableSecure();
    final viewer = SecureMediaViewerController(expiresAtMs);
    _activeViewer = viewer; // native capture/background olayları buna yönlendirilir
    return viewer;
  }

  /// Hassas ekran kapanınca FLAG_SECURE kaldırılır.
  Future<void> leaveSecureScreen() async {
    _activeViewer = null;
    await captureGuard.disableSecure();
  }

  /// Viewer'ı ayır ama FLAG_SECURE'a DOKUNMA — altta hâlâ [SecureScreen] (chat)
  /// varken kullanılır; bayrak yönetimi SecureScreen refcount'una kalır.
  void detachViewer() {
    _activeViewer = null;
  }

  /// Trust'ı doğrulanmış işaretler (safety number eşleşmesi sonrası kullanıcı onayı).
  /// H7: trust==changed iken NO-OP — gösterilen safety number hâlâ ESKİ kimliğe aittir;
  /// değişen kimlik yalnız `acceptChangedIdentity()` ile (yeni SN yeniden karşılaştırılarak)
  /// kabul edilebilir. Aksi halde eski numarayla yeni/sahte kimlik doğrulanırdı.
  void markVerified() {
    if (trust == TrustStatus.changed) {
      SafeLog.event('mark_verified_blocked_trust_changed', {'roomId': _roomId});
      return;
    }
    if (_sessions.isEmpty) return;
    // Grup: kullanıcı gösterilen TÜM peer numaralarını karşılaştırıp onaylar
    // (peer-başına ayrı doğrulama akışı V2 iyileştirmesi).
    for (final pid in _sessions.keys) {
      trustStore.markVerified(pid, _now());
      _peerTrust[pid] = TrustStatus.verified;
    }
    notifyListeners();
  }

  /// Kullanıcı YENİ güvenlik numarasını out-of-band doğruladıktan SONRA değişen kimliği
  /// AÇIKÇA kabul eder: yeni session türetilir, trust 'unverified'a düşer (yeni SN yeniden
  /// karşılaştırılmalı). SESSİZ kabul YOK — H7 garantisi.
  Future<bool> acceptChangedIdentity() async {
    if (_pendingPeers.isEmpty) return false;
    try {
      // Bekleyen TÜM değişmiş kimlikler açıkça kabul edilir (yeni SN'ler yeniden
      // karşılaştırılmalı — trust unverified'a düşer).
      for (final p in _pendingPeers.values) {
        _sessions[p.memberId] = await E2eeSession.derive(
          self,
          PublicKeyBundle(p.identityPub, p.ephPub,
              identitySignPub: p.identitySignPub, ephPubSig: p.ephPubSig),
        );
        _safetyNumbers[p.memberId] =
            await createSafetyNumber(self.identitySignPub, p.identitySignPub, _roomId);
        _peerTrust[p.memberId] = TrustStatus.unverified;
        _peerIdentity[p.memberId] = p.identityPub; // kabul edilen YENİ kimlik
      }
      _pendingPeers.clear();
      _set(SessionPhase.active);
      return true;
    } on CryptoError catch (_) {
      _set(SessionPhase.error, error: 'key_exchange_failed');
      return false;
    }
  }

  // ── Play UGC — engelle / üyeyi çıkar ──

  /// Bu üyenin kimliği bu cihazda engellenmiş mi?
  bool isBlocked(String memberId) {
    final id = _peerIdentity[memberId];
    return id != null && _blocked.contains(id);
  }

  /// Şu an odada BAĞLI olup engellenmiş kişi sayısı. Dürüstlük: bunlar gönderdiklerimizi
  /// hâlâ görebilir (engelleme yalnız BİZİM tarafımızda süzer) — UI bunu söyler.
  int get blockedPeerCount => _sessions.keys.where(isBlocked).length;

  /// Üyeyi YEREL olarak engeller: kimliği kalıcı listeye yazılır, mevcut mesajları ve
  /// bekleyen medyası görünür listeden düşer, yenileri hiç eklenmez; owner'ın sonraki
  /// lobilerinde otomatik reddedilir. Karşı tarafın cihazındaki hiçbir şeye DOKUNMAZ.
  /// Kimliği bilinmeyen üye için false.
  Future<bool> blockMember(String memberId) async {
    final identity = _peerIdentity[memberId];
    if (identity == null) return false;
    _blocked.add(identity);
    try {
      await blockList?.add(identity);
    } on Exception {
      // Kalıcı yazılamadı: engelleme bu oturumda yine geçerli (içerik loglanmaz).
      SafeLog.event('block_list_write_failed', {'roomId': _roomId});
    }
    // Aynı kimliğin (yeniden bağlanıp yeni memberId almış olabilir) TÜM izleri gizlenir.
    final ids = {
      for (final e in _peerIdentity.entries)
        if (e.value == identity) e.key,
    };
    _messages.removeWhere((m) => !m.mine && ids.contains(m.senderId));
    _pendingMedia.removeWhere((m) => ids.contains(m.from));
    SafeLog.event('member_blocked_local', {'roomId': _roomId});
    notifyListeners();
    return true;
  }

  /// OWNER: üyeyi odadan çıkarır (REST). Başarıda gateway `peer_left` yayınlar ve grup
  /// sender-key'i [_onPeerLeft] içinde döner. Owner değilse ya da oda yoksa no-op (false).
  /// Hata → false + içeriksiz [errorCode] (UI friendlyError ile gösterir).
  Future<bool> removeMember(String memberId) async {
    if (role != 'owner' || _roomId.isEmpty || _jwt.isEmpty) return false;
    try {
      await api.removeMember(roomId: _roomId, memberId: memberId, memberJwt: _jwt);
      SafeLog.event('member_remove_requested', {'roomId': _roomId});
      return true;
    } on ApiException catch (e) {
      _errorCode = e.serverCode ?? e.code;
      notifyListeners();
      return false;
    } on TimeoutException {
      _errorCode = 'server_error';
      notifyListeners();
      return false;
    }
  }

  /// Owner odayı GEÇERLİ mekanizmayla kapatır (REST endRoom). API `ending`'e geçer,
  /// wipe job kuyruğa alınır ve gateway `room_closed` broadcast eder (CONTRACT-ROOMCLOSE).
  /// Geçersiz WS event kind'ı YOK.
  Future<bool> requestClose() async {
    if (role != 'owner') return false; // yalnız owner kapatabilir
    try {
      await api.endRoom(roomId: _roomId, ownerJwt: _jwt).timeout(leaveTimeout);
      SafeLog.event('room_close_requested', {'roomId': _roomId});
      return true;
    } on ApiException catch (e) {
      _setActionError(e.serverCode ?? e.code); // içeriksiz kod; jwt/roomId secret değil
      return false;
    } on Object catch (e) {
      // Zaman aşımı / beklenmeyen hata — ASLA fırlatmaz; çağıran yerelde çıkabilir.
      SafeLog.event('room_close_failed', {'type': e.runtimeType.toString()});
      _setActionError(e is TimeoutException ? 'timeout' : 'unknown');
      return false;
    }
  }

  /// Üye odadan AÇIK olarak ayrılır (REST leave). Son üye çıkarsa sunucu odayı
  /// kapatır → wipe kuyruğa girer → gateway `room_closed` broadcast eder.
  /// DECISION_2026-08-16_NO_TIME_LIMITS.md §3 — oda süresi olmadığı için temizliğin
  /// ANA tetikleyicisi budur; owner dışındaki üyeler de çağırabilir.
  /// Dönüş: oda bu çıkışla kapandıysa true.
  ///
  /// ASLA fırlatmaz ve [leaveTimeout]'tan uzun sürmez: yerel çıkış her koşulda
  /// yapılabilmelidir. Sonuç yalnız sunucunun haberdar olup olmadığını söyler
  /// ([LeaveOutcome]). Kasıtlı olarak notifyListeners ÇAĞIRMAZ — çağıran hemen
  /// ardından ekranı kapatır ve denetleyici dispose edilir.
  Future<LeaveOutcome> requestLeave() async {
    _kapatmaIstendi = true; // açık çıkış → kopuşu yeniden bağlanma sanma
    _guestPollTimer?.cancel();
    _ownerApproveTimer?.cancel();
    if (_jwt.isEmpty || _roomId.isEmpty) {
      // Onay bekleyen misafir: henüz üye değil, bildirilecek üyelik yok. Bekleme
      // kaydı sunucuda kendi süresi (WAITING_TTL) dolunca düşer.
      SafeLog.event('waiting_abandoned', {'roomId': _roomId});
      return LeaveOutcome.notMember;
    }
    try {
      final closed =
          await api.leave(roomId: _roomId, memberJwt: _jwt).timeout(leaveTimeout);
      SafeLog.event('room_leave_requested', {'roomId': _roomId, 'closed': closed});
      return closed ? LeaveOutcome.roomClosed : LeaveOutcome.left;
    } on ApiException catch (e) {
      _errorCode = e.serverCode ?? e.code; // içeriksiz kod; jwt/roomId secret değil
      SafeLog.event('room_leave_failed', {'code': _errorCode});
      // Sunucu yanıt verdi ve odayı/üyeliği tanımıyor → yapılacak bir şey kalmadı.
      if (e.statusCode == 404 ||
          const {'room_not_found', 'room_closed', 'not_a_member'}.contains(e.serverCode)) {
        return LeaveOutcome.left;
      }
      return LeaveOutcome.notConfirmed;
    } on Object catch (e) {
      _errorCode = e is TimeoutException ? 'timeout' : 'unknown';
      SafeLog.event('room_leave_failed', {'type': e.runtimeType.toString()});
      return LeaveOutcome.notConfirmed;
    }
  }

  @override
  Future<void> dispose() async {
    _kapatmaIstendi = true; // yeniden bağlanma denemesi başlatma
    _ownerApproveTimer?.cancel();
    _guestPollTimer?.cancel();
    _pruneTimer?.cancel();
    _stopHeartbeat();
    for (final t in _ackTimers.values) {
      t.cancel();
    }
    _ackTimers.clear();
    captureGuard.clearHandlers();
    await _sub?.cancel();
    await _socket?.close();
    super.dispose();
  }
}

/// trust==changed iken bekleyen (henüz KABUL EDİLMEMİŞ) peer key bundle'ı.
class _PeerBundle {
  final String memberId;
  final String identityPub;
  final String identitySignPub;
  final String ephPub;
  final String ephPubSig;
  const _PeerBundle(
    this.memberId,
    this.identityPub,
    this.identitySignPub,
    this.ephPub,
    this.ephPubSig,
  );
}
