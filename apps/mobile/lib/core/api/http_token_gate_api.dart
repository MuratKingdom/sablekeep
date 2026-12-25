import '../safe_log.dart';
import 'token_gate_api.dart';

/// HTTP taşıma soyutlaması. Üretimde `package:http`/`dart:io` ile bağlanır;
/// testte fake transport. Transport HATTA secret loglamaz; yalnız status + path.
class RestResponse {
  final int statusCode;
  final Map<String, dynamic> body;
  const RestResponse(this.statusCode, this.body);
  bool get ok => statusCode >= 200 && statusCode < 300;
}

abstract class RestTransport {
  Future<RestResponse> post(
    String path, {
    Map<String, String> headers = const {},
    Map<String, dynamic> body = const {},
  });
  Future<RestResponse> get(
    String path, {
    Map<String, String> headers = const {},
  });
}

class ApiException implements Exception {
  final int statusCode;
  final String code; // içeriksiz, statüye göre eşlenmiş hata kodu (davranış buna bağlı)
  /// G1 — sunucunun makine-okunur kodu (ör. 'room_closed'); YALNIZ [knownServerErrorCodes]
  /// içindeyse dolu. UI hatayı kullanıcının dilinde göstermek için bunu tercih eder.
  final String? serverCode;
  ApiException(this.statusCode, this.code, {this.serverCode});
  @override
  String toString() => 'ApiException($statusCode, $code${serverCode == null ? '' : ', $serverCode'})';
}

/// Sunucudaki `ApiErrorCode` listesi (packages/shared/src/api-errors.ts). Liste dışı değer
/// KABUL EDİLMEZ: gövde sunucu kontrolündedir ve keyfi metin UI'ye taşınmamalı.
const Set<String> knownServerErrorCodes = {
  'auth_missing_token', 'auth_wrong_scope', 'auth_room_mismatch', 'auth_invalid_session',
  'room_not_found', 'room_closed', 'room_full', 'illegal_transition', 'not_a_member',
  'owner_or_mod_required', 'owner_cannot_be_removed', 'cannot_remove_self', 'member_not_found',
  'token_invalid', 'candidate_expired', 'candidate_id_required', 'not_your_candidacy',
  'waiting_list_full', 'media_not_found', 'media_cross_room', 'media_expired',
  'media_already_viewed', 'media_invalid_size', 'media_content_type', 'media_quota_exceeded',
  'turn_not_configured', 'rate_limited',
};

String? _serverCode(Map<String, dynamic> body) {
  final c = body['code'];
  return c is String && knownServerErrorCodes.contains(c) ? c : null;
}

/// HTTP statü → içeriksiz hata kodu (response body'sine BAKMADAN; secret sızdırmaz).
String mapHttpError(int status) {
  switch (status) {
    case 400:
      return 'bad_request';
    case 401:
      return 'unauthorized';
    case 403:
      return 'forbidden';
    case 404:
      return 'not_found';
    case 429:
      return 'rate_limited';
    default:
      return status >= 500 ? 'server_error' : 'error';
  }
}

/// Gerçek REST client scaffold — `TokenGateApi` sözleşmesini HTTP üzerinden uygular.
///
/// GÜVENLİK KURALLARI:
///  - TokenPlain YALNIZ `POST /rooms/join` gövdesine gider; başka hiçbir yere/Gateway'e GİTMEZ.
///  - JWT yalnız `Authorization: Bearer` header'ında taşınır; ASLA loglanmaz.
///  - Response gövdesindeki hiçbir secret (jwt/token/qr) loglanmaz.
class HttpTokenGateApi implements TokenGateApi {
  final RestTransport _t;
  const HttpTokenGateApi(this._t);

  Map<String, String> _auth(String jwt) => {'Authorization': 'Bearer $jwt'};

  RestResponse _ensure(RestResponse r, String op) {
    if (!r.ok) {
      final code = mapHttpError(r.statusCode);
      final serverCode = _serverCode(r.body);
      // Yalnız op + status + eşlenmiş/whitelist kod loglanır; response body ASLA loglanmaz.
      SafeLog.event('api_error',
          {'op': op, 'status': r.statusCode, 'code': code, 'serverCode': serverCode ?? '-'});
      throw ApiException(r.statusCode, code, serverCode: serverCode);
    }
    return r;
  }

  /// ISO tarih → epoch ms (yok/bozuksa null — eski backend geriye uyumu).
  @override
  Future<CreateRoomResult> createRoom({
    required String mode,
    required String ownerPublicKey,
    required int maxMembers,
  }) async {
    final r = _ensure(
      await _t.post('/rooms', body: {
        'mode': mode,
        'ownerPublicKey': ownerPublicKey,
        'maxMembers': maxMembers,
      }),
      'create_room',
    );
    final b = r.body;
    SafeLog.event('room_created', {'roomId': b['roomId']});
    return CreateRoomResult(
      roomId: b['roomId'] as String,
      token: b['token'] as String,
      qr: b['qr'] as String,
      ownerJwt: b['ownerJwt'] as String,
      ownerMemberId: b['ownerMemberId'] as String,
      maxMembers: b['maxMembers'] as int?,
    );
  }

  /// Odadan ayrıl. Son üye çıkarsa sunucu odayı kapatır → `roomClosed` true döner.
  @override
  Future<bool> leave({required String roomId, required String memberJwt}) async {
    final r = _ensure(
      await _t.post('/rooms/$roomId/leave', headers: _auth(memberJwt), body: const {}),
      'leave_room',
    );
    final closed = r.body['roomClosed'] == true;
    SafeLog.event('room_left', {'roomId': roomId, 'roomClosed': closed});
    return closed;
  }

  @override
  Future<JoinResult> join({required String token, required String publicKey}) async {
    // TokenPlain SADECE burada. Gateway'e veya başka endpoint'e gitmez.
    final r = _ensure(
      // ALAN ADI: API'nin JoinWaitingDto'su `tokenPlain` bekler. Daha önce burada
      // `token` gönderiliyordu; LOCAL PILOT sunucusu onu okuduğu için hata cihaz
      // testlerinde GÖRÜNMEDİ, ilk gerçek API çağrısında 400 verdi.
      await _t.post('/rooms/join', body: {'tokenPlain': token, 'publicKey': publicKey}),
      'join',
    );
    final b = r.body;
    SafeLog.event('join_requested', {'roomId': b['roomId'], 'status': b['status']});
    return JoinResult(
      candidateId: b['candidateId'] as String,
      roomId: b['roomId'] as String,
      waitingJwt: b['waitingJwt'] as String,
      status: b['status'] as String,
    );
  }

  @override
  Future<List<WaitingCandidate>> listWaiting({
    required String roomId,
    required String memberJwt,
  }) async {
    final r = _ensure(
      await _t.get('/rooms/$roomId/waiting', headers: _auth(memberJwt)),
      'list_waiting',
    );
    final list = (r.body['candidates'] as List?) ?? const [];
    return list
        .cast<Map<String, dynamic>>()
        .map((c) => WaitingCandidate(c['candidateId'] as String, c['publicKey'] as String))
        .toList(growable: false);
  }

  @override
  Future<ApproveResult> approve({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    final r = _ensure(
      await _t.post(
        '/rooms/$roomId/approve',
        headers: _auth(memberJwt),
        body: {'candidateId': candidateId},
      ),
      'approve',
    );
    final b = r.body;
    SafeLog.event('approved', {'roomId': b['roomId'], 'role': b['role']});
    return ApproveResult(
      memberId: b['memberId'] as String,
      roomId: b['roomId'] as String,
      role: b['role'] as String,
      memberJwt: b['memberJwt'] as String,
      roomState: b['roomState'] as String,
    );
  }

  @override
  Future<void> reject({
    required String roomId,
    required String candidateId,
    required String memberJwt,
  }) async {
    _ensure(
      await _t.post(
        '/rooms/$roomId/reject',
        headers: _auth(memberJwt),
        body: {'candidateId': candidateId},
      ),
      'reject',
    );
    // İçeriksiz: hangi adayın reddedildiği loglanmaz.
    SafeLog.event('candidate_rejected', {'roomId': roomId});
  }

  @override
  Future<void> removeMember({
    required String roomId,
    required String memberId,
    required String memberJwt,
  }) async {
    _ensure(
      await _t.post(
        '/rooms/$roomId/members/$memberId/remove',
        headers: _auth(memberJwt),
      ),
      'remove_member',
    );
    // İçeriksiz: hangi üyenin çıkarıldığı loglanmaz.
    SafeLog.event('member_removed', {'roomId': roomId});
  }

  @override
  Future<WaitingOutcome> pollWaitingStatus({
    required String roomId,
    required String candidateId,
    required String waitingJwt,
  }) async {
    // waitingJwt yalnız Authorization header'ında; candidateId query'de. Body/JWT loglanmaz.
    final r = _ensure(
      await _t.get(
        '/rooms/$roomId/waiting-status?candidateId=$candidateId',
        headers: _auth(waitingJwt),
      ),
      'waiting_status',
    );
    final b = r.body;
    // ÜÇ hâl: rejected → poll durur; waiting → sürer; approved → üyelik teslim.
    // Bilinmeyen bir status gelirse BEKLEMEYE düşülür (fail-closed: uydurma üyelik yok).
    switch (b['status']) {
      case 'rejected':
        SafeLog.event('waiting_rejected', {'roomId': roomId});
        return const WaitingRejected();
      case 'approved':
        SafeLog.event('waiting_approved', {'roomId': roomId, 'roomState': b['roomState']});
        return WaitingApproved(ApprovedMembership(
          memberId: b['memberId'] as String,
          memberJwt: b['memberJwt'] as String,
          role: b['role'] as String,
          roomState: b['roomState'] as String,
        ));
      default:
        return const WaitingPending();
    }
  }

  @override
  Future<void> endRoom({required String roomId, required String ownerJwt}) async {
    // GEÇERLİ kapatma mekanizması: owner JWT ile REST. API `ending`'e geçer + wipe job
    // kuyruğa alır + `tg:room-closed` yayınlar → gateway room_closed broadcast eder.
    _ensure(
      await _t.post('/rooms/$roomId/end', headers: _auth(ownerJwt)),
      'end_room',
    );
    SafeLog.event('room_end_requested', {'roomId': roomId});
  }

  @override
  Future<TurnCredentials?> getTurnCredentials({
    required String roomId,
    required String memberJwt,
  }) async {
    final r = await _t.get(
      '/rooms/$roomId/turn-credentials',
      headers: _auth(memberJwt),
    );
    // CONTRACT-TURN: TURN yapılandırılmamış → 501-style { error:'turn_not_configured' }.
    // İstemci çağrıyı zarifçe devre dışı bırakır (null). Secret sızmaz; body loglanmaz.
    if (r.statusCode == 501) {
      SafeLog.event('turn_not_configured', {'roomId': roomId});
      return null;
    }
    _ensure(r, 'turn_credentials');
    final b = r.body;
    final rawServers = (b['iceServers'] as List?) ?? const [];
    final servers = rawServers.cast<Map<String, dynamic>>().map((s) {
      return TurnIceServer(
        urls: ((s['urls'] as List?) ?? const []).cast<String>(),
        username: s['username'] as String?,
        credential: s['credential'] as String?,
      );
    }).toList(growable: false);
    // GÜVENLİK: username/credential SECRET → loglanmaz. Yalnız içeriksiz sayım.
    SafeLog.event('turn_credentials', {'roomId': roomId, 'servers': servers.length});
    return TurnCredentials(
      iceServers: servers,
      ttlSec: (b['ttlSec'] as int?) ?? 300,
      iceTransportPolicy: (b['iceTransportPolicy'] as String?) ?? 'relay',
    );
  }

  /// view-once medya kaydı oluşturur (şifreli blob storage ref'i döner).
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
    final r = _ensure(
      await _t.post(
        '/media',
        headers: _auth(memberJwt),
        // roomId GÖVDEDE GÖNDERİLMEZ: API onu member JWT claim'inden alır (gövdeye
        // güvenmek zaten yanlış olurdu). Ayrıca API global ValidationPipe'ı
        // `forbidNonWhitelisted: true` ile çalışır → CreateMediaDto'da olmayan her alan
        // 400 'property roomId should not exist' verir. Bu alan yüzünden view-once medya
        // gönderimi gerçek API'de hiç çalışmıyordu (pilot fazla alanı yok saydığı için görülmedi).
        body: {
          'sizeBytes': sizeBytes,
          'contentType': contentType,
          'ttlSec': ttlSec,
          'viewOnce': viewOnce,
          // Grup view-once: alıcıların HEPSİ açınca silinsin (1:1'de 1 = eski davranış).
          'expectedOpens': expectedOpens,
        },
      ),
      'create_media',
    );
    final b = r.body;
    SafeLog.event('media_created', {'mediaId': b['mediaId']});
    return MediaCreateResult(
      mediaId: b['mediaId'] as String,
      // API storageRef döndürmüyorsa mediaId opak ref olarak kullanılır
      // (WS media_offer.storageRef alanı için; içerik bilgisi taşımaz).
      storageRef: (b['storageRef'] as String?) ?? (b['mediaId'] as String),
      uploadUrl: b['uploadUrl'] as String,
    );
  }

  /// view-once medyayı açar (tek-kez; server tarafında 'opened' işaretlenir).
  @override
  Future<MediaOpenResult> openMedia({
    required String mediaId,
    required String memberJwt,
  }) async {
    final r = _ensure(
      await _t.post('/media/$mediaId/open', headers: _auth(memberJwt)),
      'open_media',
    );
    final b = r.body;
    SafeLog.event('media_opened', {'mediaId': mediaId});
    return MediaOpenResult(
      mediaId: mediaId,
      downloadUrl: b['downloadUrl'] as String,
      expiresInSec: (b['expiresInSec'] as int?) ?? 60,
    );
  }
}
