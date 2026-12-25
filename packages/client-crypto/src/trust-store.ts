import { fingerprintIdentity } from './fingerprint.js';

// CLIENT-SIDE trust store modeli (peer identity doğrulama durumu).
// MUTLAK: trust store plaintext MESAJ İÇERMEZ — yalnız peer identity fingerprint /
// verification status / last_seen metadata tutar. private key / shared secret de TUTULMAZ.
//
// Platform persistence (bu paket dışı):
//  - iOS: Keychain
//  - Android: Keystore / EncryptedSharedPreferences
//  - Web (MVP): IndexedDB/localStorage — XSS/şifrelenmemiş risk; güvenlik notu RISK_REGISTER'da.

export type TrustStatus = 'unverified' | 'verified' | 'changed';

export interface PeerTrust {
  peerId: string; // stabil peer tanımlayıcı (ör. memberId/identityId)
  identityPub: string; // son görülen PUBLIC identity key (base64)
  fingerprint: string; // fingerprintIdentity(identityPub)
  status: TrustStatus;
  lastSeen: number; // epoch ms (caller verir — deterministik test)
}

export interface TrustStore {
  get(peerId: string): PeerTrust | null;
  put(rec: PeerTrust): void;
  all(): PeerTrust[];
}

// Referans in-memory impl (web fallback / test). Plaintext mesaj TUTMAZ.
export class InMemoryTrustStore implements TrustStore {
  private map = new Map<string, PeerTrust>();
  get(peerId: string): PeerTrust | null {
    return this.map.get(peerId) ?? null;
  }
  put(rec: PeerTrust): void {
    this.map.set(rec.peerId, rec);
  }
  all(): PeerTrust[] {
    return [...this.map.values()];
  }
}

export interface KeyChangeResult {
  changed: boolean; // daha önce görülen identityPub DEĞİŞTİ mi?
  firstSeen: boolean; // bu peer ilk kez mi görülüyor?
  previousIdentityPub?: string;
  status: TrustStatus;
}

/**
 * Peer identity gözlemler ve trust store'u günceller; KEY CHANGE algılar.
 * - İlk görülme → 'unverified' kaydedilir.
 * - Aynı key → status korunur, lastSeen güncellenir.
 * - FARKLI key → 'changed' (ASLA otomatik trust etme); caller security_event{peer_identity_changed} üretmeli.
 */
export function observePeerIdentity(
  store: TrustStore,
  peerId: string,
  identityPub: string,
  now: number,
): KeyChangeResult {
  const fingerprint = fingerprintIdentity(identityPub);
  const existing = store.get(peerId);

  if (!existing) {
    store.put({ peerId, identityPub, fingerprint, status: 'unverified', lastSeen: now });
    return { changed: false, firstSeen: true, status: 'unverified' };
  }

  if (existing.identityPub !== identityPub) {
    // Güvenlik anahtarı değişti — sessiz geçilmez, otomatik trust YOK.
    store.put({ peerId, identityPub, fingerprint, status: 'changed', lastSeen: now });
    return {
      changed: true,
      firstSeen: false,
      previousIdentityPub: existing.identityPub,
      status: 'changed',
    };
  }

  // Aynı key — durumu koru, lastSeen güncelle.
  store.put({ ...existing, fingerprint, lastSeen: now });
  return { changed: false, firstSeen: false, status: existing.status };
}

/** Out-of-band doğrulama başarılı → peer 'verified'. (changed sonrası tekrar doğrulama gerekir.) */
export function markVerified(store: TrustStore, peerId: string, now: number): boolean {
  const rec = store.get(peerId);
  if (!rec) return false;
  store.put({ ...rec, status: 'verified', lastSeen: now });
  return true;
}
