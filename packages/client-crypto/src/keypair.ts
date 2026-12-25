import sodium from './sodium.js';
import { CryptoError } from './errors.js';

// X25519 anahtar çiftleri (libsodium crypto_kx). PRIVATE KEY cihazdan/clienttan ASLA çıkmaz.
// publicKey = base64 (wire-safe, ws-events string alanlarıyla uyumlu); privateKey = ham bytes (yalnız bellek).

let _ready = false;

/** libsodium WASM hazır olana dek bekler. Diğer fonksiyonlardan ÖNCE çağrılmalı. */
export async function ready(): Promise<void> {
  await sodium.ready;
  _ready = true;
}

function assertReady(): void {
  if (!_ready) throw new CryptoError('libsodium not ready — call ready() first');
}

export interface KeyPair {
  publicKey: string; // base64
  privateKey: Uint8Array; // CLIENT-ONLY, asla serialize/transmit edilmez
}

export function b64(bytes: Uint8Array): string {
  return sodium.to_base64(bytes, sodium.base64_variants.ORIGINAL);
}

export function fromB64(s: string): Uint8Array {
  return sodium.from_base64(s, sodium.base64_variants.ORIGINAL);
}

/** Kimlik (uzun-ömürlü) X25519 çifti — kx rol belirleme + eski uyum. publicKey paylaşılır, privateKey client'ta kalır. */
export function generateIdentityKeyPair(): KeyPair {
  assertReady();
  const kp = sodium.crypto_kx_keypair();
  return { publicKey: b64(kp.publicKey), privateKey: kp.privateKey };
}

/**
 * Kimlik (uzun-ömürlü) Ed25519 İMZA çifti (CONTRACT-C3).
 * publicKey = identitySignPub (paylaşılır, safety number kökü), privateKey = identitySignSec (CLIENT-ONLY).
 * Bu anahtar, oturum ephemeral kx anahtarını İMZALAR → relay ephemeral'ı değiştirirse (MITM)
 * imza doğrulaması düşer, oturum FAIL-CLOSED olur. libsodium crypto_sign (Ed25519).
 */
export function generateIdentitySigningKeyPair(): KeyPair {
  assertReady();
  const kp = sodium.crypto_sign_keypair();
  return { publicKey: b64(kp.publicKey), privateKey: kp.privateKey };
}

/** Oturum (ephemeral) X25519 çifti — forward secrecy. Her oturumda yeni üretilir. */
export function generateEphemeralKeyPair(): KeyPair {
  assertReady();
  const kp = sodium.crypto_kx_keypair();
  return { publicKey: b64(kp.publicKey), privateKey: kp.privateKey };
}

// Public key bundle — WS key_bundle/peer_key_bundle event'iyle taşınan PUBLIC veriler.
// SADECE public key'ler + detached imza; private/shared secret İÇERMEZ.
export interface PublicKeyBundle {
  identityPub: string; // base64 X25519 (kx rol belirleme)
  identitySignPub: string; // base64 Ed25519 public signing key — kimlik doğrulama kökü (CONTRACT-C3)
  ephPub: string; // base64 X25519 ephemeral
  ephPubSig: string; // base64 detached Ed25519 imza = crypto_sign_detached(rawBytes(ephPub), identitySignSec)
}

// Kendi bundle'ını imzalamak için gereken parametreler (private imza anahtarı CLIENT-ONLY).
export interface SignedBundleParams {
  identityPub: string; // base64 X25519
  identitySignPub: string; // base64 Ed25519 public
  identitySignSec: Uint8Array; // Ed25519 private — CLIENT-ONLY, asla serialize/transmit edilmez
  ephPub: string; // base64 X25519 ephemeral
}

/**
 * İmzalı public key bundle üretir (CONTRACT-C3).
 * ephPub'ın HAM decode edilmiş baytları Ed25519 identity signing key ile imzalanır
 * (base64 STRING değil, rawBytes(ephPub)). Böylece peer, derive öncesi ephemeral'ı
 * uzun-ömürlü kimliğe bağlar; relay ephemeral substitution FAIL-CLOSED olur.
 */
export function buildSignedKeyBundle(params: SignedBundleParams): PublicKeyBundle {
  assertReady();
  const sig = sodium.crypto_sign_detached(fromB64(params.ephPub), params.identitySignSec);
  return {
    identityPub: params.identityPub,
    identitySignPub: params.identitySignPub,
    ephPub: params.ephPub,
    ephPubSig: b64(sig),
  };
}
