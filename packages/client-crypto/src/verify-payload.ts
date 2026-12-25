import { fingerprintIdentity } from './fingerprint.js';

// QR / out-of-band doğrulama payload'ı. YALNIZ PUBLIC veri taşır.
// private key / shared secret / token / JWT KESİNLİKLE yer almaz.
export const VERIFY_PAYLOAD_VERSION = 1 as const;

export interface VerifyQrPayload {
  v: number; // payload sürümü (downgrade koruması)
  identityPub: string; // base64 PUBLIC identity key
  fpr: string; // fingerprintIdentity(identityPub) — public'ten türetilir
}

/** Kendi public identity'ni doğrulatmak için QR payload üretir (yalnız public alanlar). */
export function createVerifyQrPayload(
  selfIdentityPub: string,
  fingerprint: string,
  version: number = VERIFY_PAYLOAD_VERSION,
): VerifyQrPayload {
  return { v: version, identityPub: selfIdentityPub, fpr: fingerprint };
}

/**
 * Peer'in QR payload'ını doğrular.
 * - `v` DESTEKLENEN sürüm olmalı (bilinmeyen sürüm → false; downgrade/forward koruması).
 * - `identityPub`, BEKLENEN peer identity ile uyuşmalı (oturumda görülen public key).
 * - `fpr`, public key'den YENİDEN hesaplanan fingerprint ile uyuşmalı (tamper-evident).
 *
 * EXTRA ALAN STRATEJİSİ: bilinmeyen ek alanlar **yok sayılır** (verdict'i ETKİLEYEMEZ).
 * Güvenlik kararı YALNIZ {v, identityPub, fpr} üzerinden verilir; fpr public key'e bağlı
 * olduğundan ek alan zerk etmek kararı değiştiremez. Sürüm bumped olunca (v2) yeni alanlar tanınır.
 *
 * Tutarsız/eksik/oynanmış/sürümsüz → false. private/shared veri KULLANILMAZ.
 */
export function verifyPeerQrPayload(
  peerPayload: unknown,
  expectedPeerIdentityPub: string,
): boolean {
  if (typeof peerPayload !== 'object' || peerPayload === null) return false;
  const p = peerPayload as Partial<VerifyQrPayload>;
  if (p.v !== VERIFY_PAYLOAD_VERSION) return false; // sürüm kapısı
  if (typeof p.identityPub !== 'string' || typeof p.fpr !== 'string') return false;
  if (p.identityPub !== expectedPeerIdentityPub) return false;
  return p.fpr === fingerprintIdentity(p.identityPub);
}
