// MEDIA_STORAGE_SPEC.md karşılığı — view-once medya ORTAK sözleşmesi (api + gateway + client).
// MUTLAK: medya İÇERİĞİ server'da düz halde YOK. Server yalnız encrypted blob + içeriksiz metadata görür.

// View-once medya yaşam döngüsü.
export enum MediaState {
  created = 'created',     // upload session açıldı, blob henüz yok
  uploaded = 'uploaded',   // encrypted blob storage'da
  delivered = 'delivered', // media_offer peer'a iletildi
  opened = 'opened',       // alıcı bir kez açtı (view-once tetik)
  consumed = 'consumed',   // görüntüleme bitti → storage erişimi kapanır
  expired = 'expired',     // TTL doldu
  deleted = 'deleted',     // blob + metadata silindi
}

// İzinli geçişler. View-once: opened sonrası tekrar delivered/opened'a DÖNÜLEMEZ.
const ALLOWED: Record<MediaState, MediaState[]> = {
  [MediaState.created]: [MediaState.uploaded, MediaState.expired, MediaState.deleted],
  [MediaState.uploaded]: [MediaState.delivered, MediaState.expired, MediaState.deleted],
  [MediaState.delivered]: [MediaState.opened, MediaState.expired, MediaState.deleted],
  [MediaState.opened]: [MediaState.consumed, MediaState.expired, MediaState.deleted],
  [MediaState.consumed]: [MediaState.deleted],
  [MediaState.expired]: [MediaState.deleted],
  [MediaState.deleted]: [],
};

export function canMediaTransition(from: MediaState, to: MediaState): boolean {
  return ALLOWED[from]?.includes(to) ?? false;
}

// İçeriksiz medya metadata (E2EE envelope içinde peer'a gider; server yalnız depolama metadatası tutar).
export interface MediaMetadata {
  mediaId: string;
  mimeType: string;
  sizeBytes: number;
  viewOnce: boolean;
  ttlSec: number;
}
