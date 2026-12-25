import sodium from './sodium.js';
import { b64, fromB64 } from './keypair.js';
import { Session } from './session.js';
import { sealEnvelope, openEnvelope } from './envelope.js';
import { CryptoError, DecryptError } from './errors.js';
import type { CryptoEnvelope, MediaMetadata } from '@tokengate/shared';

// View-once medya CLIENT-SIDE şifreleme. Medya, oturum anahtarından AYRI rastgele bir
// "media key" ile XChaCha20-Poly1305 (AEAD) ile şifrelenir. Media key, peer'a E2EE MESSAGE
// ENVELOPE içinde (Session ile) gider — server media key'i PLAINTEXT görmez.
// blob = nonce(24) || ciphertext. Server yalnız bu opak blob'u depolar.

const KEYBYTES = 32; // crypto_aead_xchacha20poly1305_ietf_KEYBYTES
const NPUBBYTES = 24; // crypto_aead_xchacha20poly1305_ietf_NPUBBYTES

/** Tek medya için rastgele 256-bit AEAD anahtarı (base64). CLIENT'ta üretilir, peer'a E2EE gider. */
export function generateMediaKey(): string {
  return b64(sodium.randombytes_buf(KEYBYTES));
}

/**
 * Medya baytlarını şifreler. ad (opsiyonel) mediaId gibi bir bağlamı AEAD'e bağlar.
 * Dönen blob = nonce || ct (server'ın depolayacağı OPAK veri).
 */
export function encryptMedia(plainBytes: Uint8Array, mediaKeyB64: string, ad?: Uint8Array): Uint8Array {
  const key = fromB64(mediaKeyB64);
  if (key.length !== KEYBYTES) throw new CryptoError('invalid media key length');
  const nonce = sodium.randombytes_buf(NPUBBYTES);
  const ct = sodium.crypto_aead_xchacha20poly1305_ietf_encrypt(plainBytes, ad ?? null, null, nonce, key);
  const blob = new Uint8Array(nonce.length + ct.length);
  blob.set(nonce);
  blob.set(ct, nonce.length);
  return blob;
}

/** Şifreli blob'u çözer. Yanlış anahtar / bozulmuş blob → DecryptError. */
export function decryptMedia(blob: Uint8Array, mediaKeyB64: string, ad?: Uint8Array): Uint8Array {
  const key = fromB64(mediaKeyB64);
  if (key.length !== KEYBYTES) throw new CryptoError('invalid media key length');
  if (blob.length <= NPUBBYTES) throw new DecryptError('blob too short');
  const nonce = blob.slice(0, NPUBBYTES);
  const ct = blob.slice(NPUBBYTES);
  try {
    return sodium.crypto_aead_xchacha20poly1305_ietf_decrypt(null, ct, ad ?? null, nonce, key);
  } catch {
    throw new DecryptError('media decryption failed');
  }
}

// Media key + metadata'yı peer'a taşıyan E2EE envelope (Session ile sealed).
export interface MediaEnvelopePayload {
  mediaKey: string;
  metadata: MediaMetadata;
}

export interface MediaEnvelopeParams {
  roomId: string;
  senderId: string;
  epoch: number;
  ts: number;
}

/** Media key + metadata'yı Session ile şifreleyip opak CryptoEnvelope üretir (server göremez). */
export function createMediaEnvelope(
  session: Session,
  params: MediaEnvelopeParams,
  payload: MediaEnvelopePayload,
): CryptoEnvelope {
  const plaintext = JSON.stringify({ mk: payload.mediaKey, meta: payload.metadata });
  return sealEnvelope(session, params, plaintext);
}

/**
 * MediaMetadata ŞEMA doğrulaması. `typeof null === 'object'` tuzağı + eksik/yanlış-tipli alanlar
 * REDDEDİLİR (view-once/TTL bypass'ını engeller). Yalnız bilinen, içeriksiz alanlar kabul edilir.
 */
function isValidMediaMetadata(m: unknown): m is MediaMetadata {
  if (typeof m !== 'object' || m === null) return false;
  const meta = m as Record<string, unknown>;
  return (
    typeof meta.mediaId === 'string' &&
    meta.mediaId.length > 0 &&
    typeof meta.mimeType === 'string' &&
    meta.mimeType.length > 0 &&
    typeof meta.sizeBytes === 'number' &&
    Number.isFinite(meta.sizeBytes) &&
    meta.sizeBytes >= 0 &&
    typeof meta.viewOnce === 'boolean' &&
    typeof meta.ttlSec === 'number' &&
    Number.isFinite(meta.ttlSec) &&
    meta.ttlSec >= 0
  );
}

/** Envelope'tan media key + metadata'yı çözer (CLIENT-ONLY). null/şema-dışı metadata REDDEDİLİR. */
export function openMediaEnvelope(session: Session, env: CryptoEnvelope): MediaEnvelopePayload {
  const json = openEnvelope(session, env);
  let obj: unknown;
  try {
    obj = JSON.parse(json);
  } catch {
    throw new DecryptError('malformed media envelope');
  }
  if (typeof obj !== 'object' || obj === null) {
    throw new DecryptError('malformed media envelope');
  }
  const rec = obj as Record<string, unknown>;
  if (typeof rec.mk !== 'string' || rec.mk.length === 0) {
    throw new DecryptError('malformed media envelope');
  }
  if (!isValidMediaMetadata(rec.meta)) {
    throw new DecryptError('media metadata schema violation');
  }
  return { mediaKey: rec.mk, metadata: rec.meta };
}
