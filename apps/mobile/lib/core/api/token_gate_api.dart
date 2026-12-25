// API sözleşmesi (REST). Üretimde HTTP impl; test'te MockTokenGateApi.
// Server İÇERİK görmez; client yalnız public key + token + JWT taşır.
import 'http_token_gate_api.dart' show ApiException;
class CreateRoomResult {
  final String roomId;
  final String token; // owner'a BİR KEZ
  final String qr;
  final String ownerJwt;
  final String ownerMemberId;

  /// Odanın kişi kapasitesi (owner dahil). Süre alanları KALDIRILDI
  /// (DECISION_2026-08-16_NO_TIME_LIMITS.md) — oda son kişi çıkınca kapanır.
  final int? maxMembers;

  const CreateRoomResult({
    required this.roomId,
    required this.token,
    required this.qr,
    required this.ownerJwt,
    required this.ownerMemberId,
    this.maxMembers,
  });
}

class JoinResult {
  final String candidateId;
  final String roomId;
  final String waitingJwt;
  final String status; // 'waiting'
  const JoinResult({required this.candidateId, required this.roomId, required this.waitingJwt, required this.status});
}

class ApproveResult {
  final String memberId;
  final String roomId;
  final String role;
  final String memberJwt;
  final String roomState;
  const ApproveResult({
    required this.memberId,
    required this.roomId,
    required this.role,
    required this.memberJwt,
    required this.roomState,
  });
}

class WaitingCandidate {
  final String candidateId;
  final String publicKey;
  const WaitingCandidate(this.candidateId, this.publicKey);
}

/// Guest onaylandığında `GET /rooms/:id/waiting-status` yanıtı (approve → guest teslimi).
/// Owner `approve` çağrısının memberJwt'si owner'a döner; guest kendi memberJwt'sini BURADAN
/// (yalnız kendi waiting-JWT'siyle) alır.
class ApprovedMembership {
  final String memberId;
  final String memberJwt;
  final String role;
  final String roomState;
  const ApprovedMembership({
    required this.memberId,
    required this.memberJwt,
    required this.role,
    required this.roomState,
  });
}

/// Misafirin onay durumu — ÜÇ hâl. Daha önce `ApprovedMembership?` (iki hâl) idi ve
/// reddedilme "hâlâ bekliyor" ile aynı sayıldığı için misafir sonsuza dek poll'luyordu.
/// Sealed: yeni bir hâl eklenirse switch'ler derleme zamanında kırılır (sessiz düşme yok).
sealed class WaitingOutcome {
  const WaitingOutcome();
}

/// Owner henüz karar vermedi — poll sürer.
final class WaitingPending extends WaitingOutcome {
  const WaitingPending();
}

/// Owner REDDETTİ. Poll durur; davet token'ı sunucuda iptal edilmiştir.
final class WaitingRejected extends WaitingOutcome {
  const WaitingRejected();
}

/// Owner onayladı — misafir kendi üyeliğini aldı.
final class WaitingApproved extends WaitingOutcome {
  final ApprovedMembership membership;
  const WaitingApproved(this.membership);
}

/// CONTRACT-TURN: tek bir ICE (STUN/TURN) sunucusu + efemer kimlik bilgisi.
/// username/credential coturn `use-auth-secret` şemasıyla türetilmiştir (HMAC-SHA1);
/// KISA ÖMÜRLÜ (ttlSec). Bu değerler SECRET sayılır → ASLA loglanmaz.
class TurnIceServer {
  final List<String> urls;
  final String? username;
  final String? credential;
  const TurnIceServer({required this.urls, this.username, this.credential});
}

/// CONTRACT-TURN: `GET /rooms/:id/turn-credentials` yanıtı.
/// `iceTransportPolicy: 'relay'` → gizlilik: TURN relay zorlanır, peer IP'leri gizlenir.
/// TURN yapılandırılmamışsa API 501-style döner → istemci çağrıyı zarifçe devre dışı bırakır
/// (getTurnCredentials `null` döner).
class TurnCredentials {
  final List<TurnIceServer> iceServers;
  final int ttlSec;
  final String iceTransportPolicy; // 'relay'
  const TurnCredentials({
    required this.iceServers,
    required this.ttlSec,
    this.iceTransportPolicy = 'relay',
  });
}

/// `POST /media` yanıtı — upload session. Server İÇERİK görmez; storageRef OPAK.
class MediaCreateResult {
  final String mediaId;
  final String storageRef;
  final String uploadUrl;
  const MediaCreateResult({
    required this.mediaId,
    required this.storageRef,
    required this.uploadUrl,
  });
}

/// `POST /media/:id/open` yanıtı — view-once açılış (tek-kez; server 'opened' işaretler).
class MediaOpenResult {
  final String mediaId;
  final String downloadUrl;
  final int expiresInSec;
  const MediaOpenResult({
    required this.mediaId,
    required this.downloadUrl,
    required this.expiresInSec,
  });
}

abstract class TokenGateApi {
  /// Oda açar. SÜRE PARAMETRESİ YOK — tek kısıt [maxMembers] (elle girilir, üst sınır yok).
  Future<CreateRoomResult> createRoom({
    required String mode,
    required String ownerPublicKey,
    required int maxMembers,
  });

  /// Üye odadan ayrılır. Son üye çıkarsa oda kapanır (`roomClosed: true`).
  Future<bool> leave({required String roomId, required String memberJwt});
  Future<JoinResult> join({required String token, required String publicKey});
  Future<List<WaitingCandidate>> listWaiting({required String roomId, required String memberJwt});
  Future<ApproveResult> approve({required String roomId, required String candidateId, required String memberJwt});

  /// OWNER/MOD: bekleyen adayı REDDEDER. Sunucu davet token'ını da iptal eder —
  /// reddedilen kişi aynı tokenla geri gelemez.
  Future<void> reject({required String roomId, required String candidateId, required String memberJwt});

  /// OWNER/MOD: üyeyi odadan ÇIKARIR (`POST /rooms/:id/members/:memberId/remove`).
  /// Sunucu üyeyi denylist'e alır ve gateway `peer_left` yayınlar → kalanlar grup
  /// sender-key'ini döndürür. Çıkarılanın cihazındaki geçmiş mesajlar SİLİNEMEZ.
  Future<void> removeMember({required String roomId, required String memberId, required String memberJwt});

  /// GUEST: onay bekleme durumunu poll'lar (bekliyor / onaylandı / reddedildi).
  /// `waitingJwt` = join'den dönen waiting-scope JWT.
  Future<WaitingOutcome> pollWaitingStatus({
    required String roomId,
    required String candidateId,
    required String waitingJwt,
  });

  /// Owner odayı GEÇERLİ mekanizmayla kapatır (REST). API state'i `ending`'e alır,
  /// wipe job'ı kuyruğa alır ve `tg:room-closed` pub/sub ile gateway'e bildirir; gateway
  /// tüm bağlantılara `room_closed` yollayıp kapatır (CONTRACT-ROOMCLOSE). Client artık
  /// geçersiz bir WS event kind'ı göndermez.
  Future<void> endRoom({required String roomId, required String ownerJwt});

  /// CONTRACT-TURN: efemer TURN kimlik bilgilerini getirir (member scope; JWT roomId==:id).
  /// TURN yapılandırılmamışsa `null` döner → çağrı özelliği zarifçe devre dışı kalır.
  Future<TurnCredentials?> getTurnCredentials({
    required String roomId,
    required String memberJwt,
  });

  /// Faz 6.13 — view-once medya upload session'ı (metadata-only; server içerik görmez).
  Future<MediaCreateResult> createMedia({
    required String roomId,
    required String memberJwt,
    required int sizeBytes,
    required String contentType,
    int ttlSec,
    bool viewOnce,
    /// Gönderen HARİÇ alıcı sayısı. Grupta medya "herkes açınca" silinir;
    /// bu sayı gönderim anında dondurulur.
    int expectedOpens,
  });

  /// View-once açılış: kısa ömürlü indirme URL'i döner (viewOnce'ta ikinci çağrı FAIL).
  Future<MediaOpenResult> openMedia({
    required String mediaId,
    required String memberJwt,
  });
}

/// Test/preview için in-memory mock. Gerçek backend yok; akışı yansıtır.
class MockTokenGateApi implements TokenGateApi {
  /// Son createMedia çağrısında bildirilen alıcı sayısı (test gözlemi).
  int lastExpectedOpens = 1;

  final _waiting = <String, List<WaitingCandidate>>{};
  int _seq = 0;

  @override
  Future<bool> leave({required String roomId, required String memberJwt}) async => true;

  @override
  Future<CreateRoomResult> createRoom({
    required String mode,
    required String ownerPublicKey,
    required int maxMembers,
  }) async {
    final id = 'room-${_seq++}';
    return CreateRoomResult(
      roomId: id,
      token: 'tg_MOCKTOKEN$_seq',
      qr: 'sablekeep://join?t=tg_MOCKTOKEN$_seq',
      ownerJwt: 'mock.owner.jwt',
      ownerMemberId: 'owner-$id',
      maxMembers: maxMembers,
    );
  }

  @override
  Future<JoinResult> join({required String token, required String publicKey}) async {
    const roomId = 'room-0';
    final cand = WaitingCandidate('cand-${_seq++}', publicKey);
    _waiting.putIfAbsent(roomId, () => []).add(cand);
    return JoinResult(candidateId: cand.candidateId, roomId: roomId, waitingJwt: 'mock.waiting.jwt', status: 'waiting');
  }

  @override
  Future<List<WaitingCandidate>> listWaiting({required String roomId, required String memberJwt}) async =>
      _waiting[roomId] ?? const [];

  @override
  Future<ApproveResult> approve({required String roomId, required String candidateId, required String memberJwt}) async {
    _waiting[roomId]?.removeWhere((c) => c.candidateId == candidateId);
    return ApproveResult(
      memberId: 'member-$candidateId',
      roomId: roomId,
      role: 'participant',
      memberJwt: 'mock.member.jwt',
      roomState: 'active',
    );
  }

  @override
  Future<void> reject({required String roomId, required String candidateId, required String memberJwt}) async {
    _waiting[roomId]?.removeWhere((c) => c.candidateId == candidateId);
    _rejected.add(candidateId);
  }

  final Set<String> _rejected = {};

  /// Çıkarılan üyeler (test gözlemi). Demo: ağ yok; gerçek peer_left gateway'den gelir.
  final List<String> removedMembers = [];

  @override
  Future<void> removeMember({
    required String roomId,
    required String memberId,
    required String memberJwt,
  }) async {
    removedMembers.add(memberId);
  }

  @override
  Future<WaitingOutcome> pollWaitingStatus({
    required String roomId,
    required String candidateId,
    required String waitingJwt,
  }) async {
    if (_rejected.contains(candidateId)) return const WaitingRejected();
    // Demo: ağ yok. Gerçek WS de yok → guest connect edemez; bekliyor döner.
    return const WaitingPending();
  }

  @override
  Future<void> endRoom({required String roomId, required String ownerJwt}) async {
    // Demo: ağ yok. Gerçek gateway room_closed'ı pub/sub'dan yayınlar.
  }

  @override
  Future<TurnCredentials?> getTurnCredentials({
    required String roomId,
    required String memberJwt,
  }) async {
    // Demo modda TURN altyapısı yok → çağrı özelliği devre dışı (dürüst: null).
    return null;
  }

  // ── Faz 6.13 — view-once medya (in-memory mock; test/demo). ──
  final Map<String, bool> _mediaOpened = {}; // mediaId → view-once claim

  @override
  Future<MediaCreateResult> createMedia({
    required String roomId,
    required String memberJwt,
    required int sizeBytes,
    required String contentType,
    int ttlSec = 300,
    bool viewOnce = true,
    int expectedOpens = 1,
  }) async {
    lastExpectedOpens = expectedOpens;
    final id = 'media-${_seq++}';
    _mediaOpened[id] = false;
    return MediaCreateResult(
      mediaId: id,
      storageRef: 'mock-blob/$id',
      uploadUrl: 'mock://put/$id',
    );
  }

  @override
  Future<MediaOpenResult> openMedia({
    required String mediaId,
    required String memberJwt,
  }) async {
    // view-once: ikinci açılış server tarafında reddedilir (403 → forbidden).
    if (_mediaOpened[mediaId] == true) {
      throw ApiException(403, 'forbidden');
    }
    _mediaOpened[mediaId] = true;
    return MediaOpenResult(
      mediaId: mediaId,
      downloadUrl: 'mock://get/$mediaId',
      expiresInSec: 60,
    );
  }
}
