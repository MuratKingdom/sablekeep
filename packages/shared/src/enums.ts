// TokenGate — paylaşılan enum'lar (api, gateway, worker, web, admin ortak sözleşmesi).

// NOT: enum ANAHTARLARI = string DEĞERLERİ = Prisma şema identifier'ları (hepsi snake_case).
// Böylece @tokengate/shared enum'ları Prisma-üretilmiş enum'larla birebir takas edilebilir
// ve api/gateway kodu tek casing kullanır. (Faz 1 derleme bloğu buradaydı.)
export enum RoomMode {
  zero_trace = 'zero_trace', // persistence yok, memory relay, capture guard zorunlu
  secure = 'secure',         // ciphertext TTL'li saklanır, offline opsiyonel
}

// Oda yaşam döngüsü — ROOM_STATE_MACHINE.md ile birebir.
export enum RoomState {
  created = 'created',
  waiting = 'waiting',   // bekleme lobisi aktif
  active = 'active',
  paused = 'paused',     // zero-trace: peer offline
  ending = 'ending',     // wipe başladı
  wiped = 'wiped',
  expired = 'expired',
  revoked = 'revoked',
}

export enum MemberRole {
  owner = 'owner',
  moderator = 'moderator',
  participant = 'participant',
  viewer = 'viewer',
}

export enum TokenState {
  issued = 'issued',
  presented = 'presented', // waiting room'da
  consumed = 'consumed',
  expired = 'expired',
  revoked = 'revoked',
}

export enum SecurityEventType {
  screenshot = 'screenshot',
  screen_recording = 'screen_recording',
  screen_mirroring = 'screen_mirroring',
  capture_blocked = 'capture_blocked',
  capture_attempt_kick = 'capture_attempt_kick', // paranoid mode
  peer_identity_changed = 'peer_identity_changed', // Faz 3.5: peer güvenlik anahtarı değişti (MITM uyarısı)
  // Faz 4: view-once medya yaşam döngüsü olayları (içeriksiz).
  // NOT: screenshot ≙ screenshot_attempt, screen_mirroring ≙ mirroring_detected (mevcut üyelerle eşlenir).
  media_view_once_opened = 'media_view_once_opened',
  media_view_once_expired = 'media_view_once_expired',
}
