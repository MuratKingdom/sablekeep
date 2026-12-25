// @tokengate/client-crypto — CLIENT-SIDE E2EE (libsodium X25519 + XChaCha20-Poly1305 AEAD).
//
// MUTLAK KURALLAR:
//  - Bu paket SERVER/gateway runtime'ında mesaj DECRYPT için import EDİLMEZ.
//  - private key & shared secret CLIENT'tan çıkmaz; server yalnız public key bundle + opak ciphertext görür.
//  - Custom crypto YOK — yalnız libsodium primitive'leri.
export {
  ready,
  generateIdentityKeyPair,
  generateIdentitySigningKeyPair,
  generateEphemeralKeyPair,
  buildSignedKeyBundle,
  b64,
  fromB64,
} from './keypair.js';
export type { KeyPair, PublicKeyBundle, SignedBundleParams } from './keypair.js';
export { Session } from './session.js';
export type { SelfKeys } from './session.js';
export { sealEnvelope, openEnvelope } from './envelope.js';
export type { SealParams } from './envelope.js';
export { CryptoError, DecryptError } from './errors.js';

// Faz 3.5 — identity doğrulama (MITM'e karşı).
export { fingerprintIdentity, numericFingerprint, SAFETY_DOMAIN } from './fingerprint.js';
export { createSafetyNumber } from './safety-number.js';
export {
  createVerifyQrPayload,
  verifyPeerQrPayload,
  VERIFY_PAYLOAD_VERSION,
} from './verify-payload.js';
export type { VerifyQrPayload } from './verify-payload.js';
export {
  InMemoryTrustStore,
  observePeerIdentity,
  markVerified,
} from './trust-store.js';
export type { TrustStore, TrustStatus, PeerTrust, KeyChangeResult } from './trust-store.js';

// Faz 4 — view-once medya.
export {
  generateMediaKey,
  encryptMedia,
  decryptMedia,
  createMediaEnvelope,
  openMediaEnvelope,
} from './media.js';
export type { MediaEnvelopePayload, MediaEnvelopeParams } from './media.js';
export { stripExif, sanitizeMediaMetadata } from './exif.js';
export { SecureMediaViewer } from './secure-viewer.js';
export type { ViewerState } from './secure-viewer.js';
