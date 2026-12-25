// G1 — API hata kodları. İstemci (Flutter) hata metnini BU KODA göre kendi dilinde gösterir;
// sunucunun İngilizce `message`'ı yalnız teşhis içindir, kullanıcıya gösterilmez.
//
// Kural: kod içeriksizdir (oda/üye/token kimliği, sır, kullanıcı verisi TAŞIMAZ). İstemci
// gövdeden yalnız `code`'u okur ve yalnız bu listedeki değerleri kabul eder.

export const ApiErrorCode = {
  // Kimlik doğrulama
  authMissingToken: 'auth_missing_token',
  authWrongScope: 'auth_wrong_scope',
  authRoomMismatch: 'auth_room_mismatch',
  authInvalidSession: 'auth_invalid_session',
  // Oda
  roomNotFound: 'room_not_found',
  roomClosed: 'room_closed',
  roomFull: 'room_full',
  illegalTransition: 'illegal_transition',
  notAMember: 'not_a_member',
  ownerOrModRequired: 'owner_or_mod_required',
  ownerCannotBeRemoved: 'owner_cannot_be_removed',
  cannotRemoveSelf: 'cannot_remove_self',
  memberNotFound: 'member_not_found',
  // Davet / bekleme
  tokenInvalid: 'token_invalid',
  candidateExpired: 'candidate_expired',
  candidateIdRequired: 'candidate_id_required',
  notYourCandidacy: 'not_your_candidacy',
  waitingListFull: 'waiting_list_full',
  // Medya
  mediaNotFound: 'media_not_found',
  mediaCrossRoom: 'media_cross_room',
  mediaExpired: 'media_expired',
  mediaAlreadyViewed: 'media_already_viewed',
  mediaInvalidSize: 'media_invalid_size',
  mediaContentType: 'media_content_type',
  mediaQuotaExceeded: 'media_quota_exceeded',
  // Çağrı
  turnNotConfigured: 'turn_not_configured',
  // Genel
  rateLimited: 'rate_limited',
} as const;

export type ApiErrorCode = (typeof ApiErrorCode)[keyof typeof ApiErrorCode];

/** Kod → HTTP durumu. Durumlar mevcut davranışla aynıdır (geriye uyum). */
export const API_ERROR_STATUS: Record<ApiErrorCode, number> = {
  auth_missing_token: 401,
  auth_wrong_scope: 401,
  auth_room_mismatch: 401,
  auth_invalid_session: 401,
  room_not_found: 404,
  room_closed: 403,
  room_full: 400,
  illegal_transition: 400,
  not_a_member: 403,
  owner_or_mod_required: 403,
  owner_cannot_be_removed: 403,
  cannot_remove_self: 400,
  member_not_found: 404,
  token_invalid: 403,
  candidate_expired: 404,
  candidate_id_required: 400,
  not_your_candidacy: 403,
  waiting_list_full: 429,
  media_not_found: 404,
  media_cross_room: 403,
  media_expired: 403,
  media_already_viewed: 403,
  media_invalid_size: 400,
  media_content_type: 400,
  media_quota_exceeded: 429,
  turn_not_configured: 501,
  rate_limited: 429,
};
