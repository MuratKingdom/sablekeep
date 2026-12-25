import sodium from './sodium.js';
import { CryptoEnvelope, ENVELOPE_VERSION, CIPHER_ALG } from '@tokengate/shared';
import type { Session } from './session.js';
import { b64, fromB64 } from './keypair.js';
import { DecryptError } from './errors.js';

// Plaintext <-> CryptoEnvelope dönüşümü (CLIENT-ONLY).
// AEAD associated data (ad) — CONTRACT-ENVELOPE-AAD: v|alg|roomId|epoch|senderId|ts.
// → v/alg/senderId/roomId/epoch/ts ile oynanırsa decrypt BAŞARISIZ (tamper-evident).
// v/alg AD'ye bağlanır + open'da min-version/alg zorlanır → downgrade koruması.

export interface SealParams {
  roomId: string;
  senderId: string;
  epoch: number;
  ts: number; // metadata (gizlenemez); deterministik test için caller verir
  ephPub?: string; // gönderenin oturum ephemeral public key'i (opsiyonel taşıma)
  fixedNonce?: Uint8Array; // YALNIZ interop test vektörü; üretimde verilmez (CSPRNG)
}

// CONTRACT-ENVELOPE-AAD: v ve alg AD'nin İLK iki alanıdır → sürüm/şifre downgrade'i AEAD ile bağlanır.
function adBytes(
  v: number,
  alg: string,
  roomId: string,
  epoch: number,
  senderId: string,
  ts: number,
): Uint8Array {
  return sodium.from_string(`${v}|${alg}|${roomId}|${epoch}|${senderId}|${ts}`);
}

/** Plaintext'i şifreleyip sunucunun TAŞIYACAĞI opak envelope üretir. */
export function sealEnvelope(session: Session, params: SealParams, plaintext: string): CryptoEnvelope {
  const ad = adBytes(ENVELOPE_VERSION, CIPHER_ALG, params.roomId, params.epoch, params.senderId, params.ts);
  const { nonce, ct } = session.encrypt(sodium.from_string(plaintext), ad, params.fixedNonce);
  return {
    v: ENVELOPE_VERSION,
    roomId: params.roomId,
    senderId: params.senderId,
    epoch: params.epoch,
    alg: CIPHER_ALG,
    ephPub: params.ephPub,
    nonce: b64(nonce),
    ct: b64(ct),
    ad: b64(ad),
    ts: params.ts,
  };
}

/**
 * Envelope'u çözer ve plaintext string döner.
 * ad ALICIDA envelope metadatasından YENİDEN HESAPLANIR (taşınan ad blob'una güvenilmez);
 * uyuşmazsa AEAD doğrulaması düşer → DecryptError.
 *
 * CONTRACT-ENVELOPE-AAD downgrade koruması: sürüm/alg decrypt'ten ÖNCE zorlanır.
 *  - env.v < ENVELOPE_VERSION → eski sürüm reddi (min-version enforce).
 *  - env.alg !== CIPHER_ALG   → desteklenmeyen/zorla düşürülmüş şifre reddi.
 */
export function openEnvelope(session: Session, env: CryptoEnvelope): string {
  if (env.v < ENVELOPE_VERSION) {
    throw new DecryptError('envelope version too old');
  }
  if (env.alg !== CIPHER_ALG) {
    throw new DecryptError('unsupported cipher alg');
  }
  const ad = adBytes(env.v, env.alg, env.roomId, env.epoch, env.senderId, env.ts);
  const plaintext = session.decrypt(fromB64(env.ct), fromB64(env.nonce), ad, env.epoch);
  return sodium.to_string(plaintext);
}
