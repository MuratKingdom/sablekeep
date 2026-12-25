import '../l10n/app_localizations.dart';

/// İçeriksiz hata kodunu kullanıcı-dostu mesaja çevirir (secret sızdırmaz).
String friendlyError(AppLocalizations l, String code) {
  switch (code) {
    // DECISION_2026-08-16_NO_TIME_LIMITS — token'da SÜRE ALANI YOKTUR. "Süresi doldu"
    // demek kullanıcıyı imkânsız bir sebebe yönlendirir (beklerse düzelir sanır).
    // Gerçek sebepler: kullanılmış (tek kullanımlık davet), owner tarafından iptal
    // edilmiş, ya da oda kapanmış. `expired_token` dalı sunucuda hiç üretilmediği
    // için KALDIRILDI (cihaz testi bulgusu, 2026-09-01).
    case 'invalid_token':
    case 'forbidden':
      return l.errorInvalidToken;
    case 'unauthorized':
    case 'invalid_session':
    case 'auth_failed':
      return l.errorAuthFailed;
    case 'rate_limited':
      return l.errorRateLimited;
    case 'server_error':
    case 'timeout': // transport zaman aşımı (ApiException(0, 'timeout'))
      return l.errorServer;
    // Ağ katmanı hatası (çevrimdışı / DNS / TLS) — HttpRestTransport ApiException(0, 'network').
    case 'network':
      return l.errorNetwork;
    case 'connection_lost':
      return l.errorConnectionLost;
    case 'peer_offline':
      return l.errorPeerOffline;
    case 'key_exchange_failed':
      return l.errorKeyExchangeFailed;
    case 'room_closed':
      return l.errorRoomClosed;
    // G1 — sunucunun whitelist'li kodları (ApiException.serverCode).
    case 'token_invalid':
    case 'candidate_expired':
      return l.errorInvalidToken;
    case 'auth_missing_token':
    case 'auth_wrong_scope':
    case 'auth_room_mismatch':
    case 'auth_invalid_session':
      return l.errorAuthFailed;
    case 'waiting_list_full':
      return l.errorWaitingListFull;
    case 'room_full':
      return l.errorRoomFull;
    case 'room_not_found':
      return l.errorRoomNotFound;
    case 'media_quota_exceeded':
      return l.errorMediaQuota;
    // Play UGC — owner üyeyi çıkaramadı (owner çıkarılamaz / üye yok / yetki yok).
    case 'remove_failed':
    case 'owner_cannot_be_removed':
    case 'cannot_remove_self':
    case 'member_not_found':
    case 'owner_or_mod_required':
      return l.errorRemoveMemberFailed;
    default:
      return l.errorGeneric;
  }
}
