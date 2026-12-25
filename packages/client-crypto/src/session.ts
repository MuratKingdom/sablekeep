import sodium from './sodium.js';
import { fromB64, b64, type KeyPair, type PublicKeyBundle } from './keypair.js';
import { CryptoError, DecryptError } from './errors.js';

// Oturum sırrı türetimi: libsodium crypto_kx (X25519) — EPHEMERAL key'lerden yönlü rx/tx anahtarları.
// SHARED SECRET CLIENT'TAN ÇIKMAZ. Server yalnız public key bundle görür.
//
// Rol belirleme DETERMİNİSTİK: iki tarafın identityPub'ı karşılaştırılır (küçük olan 'client').
// Böylece A.tx == B.rx ve B.tx == A.rx (libsodium garantisi) — ekstra koordinasyon gerekmez.
//
// CONTRACT-C3 (MITM kapatma): derive, oturum anahtarlarını türetmeden ÖNCE peer'in ephemeral
// public key'ini uzun-ömürlü Ed25519 identitySignPub ile İMZA DOĞRULAR. Relay ephPub'ı değiştirirse
// imza tutmaz → fail-closed. Ayrıca all-zero/low-order shared secret reddedilir.

export interface SelfKeys {
  identityPub: string; // X25519 (kx rol belirleme)
  identitySignPub: string; // Ed25519 public — safety number kökü; kendi bundle'ında peer'a taşınır
  identitySignSec: Uint8Array; // Ed25519 private — CLIENT-ONLY (kendi ephPub'ını imzalamak için)
  eph: KeyPair; // ephemeral çift (privateKey CLIENT-ONLY)
}

// Replay penceresi üst sınırı. Görülen nonce'lar bu sayıda LRU ile tutulur → SINIRSIZ bellek büyümesi YOK.
const REPLAY_WINDOW = 4096;

// 32 sıfır byte — degenerate (all-zero/low-order) shared secret tespiti için sabit karşılaştırma hedefi.
const ZERO32 = new Uint8Array(32);

/** rx/tx anahtarının tümü sıfır mı? libsodium sabit-zamanlı memcmp ile karşılaştırılır. */
function isDegenerateKey(k: Uint8Array): boolean {
  if (k.length !== ZERO32.length) return true; // beklenmeyen uzunluk → güvenli tarafta reddet
  return sodium.memcmp(k, ZERO32);
}

export class Session {
  // Yön anahtarları — ham bytes, asla serialize edilmez.
  private constructor(
    private readonly rx: Uint8Array,
    private readonly tx: Uint8Array,
  ) {}

  // ── Replay guard (BOUNDED + epoch-tied) ──────────────────────────────────────
  // Görülen nonce'lar insertion-order Set'te tutulur (LRU: kapasite aşımında en eski atılır).
  // Kabul EPOCH'a bağlı: daha ESKİ epoch'tan gelen envelope reddedilir (stale-epoch replay);
  // daha YENİ epoch penceresi sıfırlar (yeni epoch = yeni anahtar dönemi).
  private readonly seenNonces = new Set<string>(); // insertion-ordered → bounded LRU
  private maxEpochSeen = Number.NEGATIVE_INFINITY;

  static derive(self: SelfKeys, peer: PublicKeyBundle): Session {
    if (self.identityPub === peer.identityPub) {
      throw new CryptoError('self and peer identity must differ');
    }

    // (CONTRACT-C3 · 1) Peer ephemeral'ı uzun-ömürlü Ed25519 identity signing key ile DOĞRULA.
    // rawBytes(ephPub) üzerindeki detached imza, peer.identitySignPub ile doğrulanmalı.
    // Relay ephPub'ı değiştirmişse imza tutmaz → MITM fail-closed.
    let sigOk = false;
    try {
      sigOk = sodium.crypto_sign_verify_detached(
        fromB64(peer.ephPubSig),
        fromB64(peer.ephPub),
        fromB64(peer.identitySignPub),
      );
    } catch {
      sigOk = false; // bozuk base64 / yanlış uzunluk → doğrulanamaz
    }
    if (!sigOk) throw new CryptoError('unauthenticated peer ephemeral key');

    const role: 'client' | 'server' = self.identityPub < peer.identityPub ? 'client' : 'server';
    const selfEphPub = fromB64(self.eph.publicKey);
    const selfEphSec = self.eph.privateKey;
    const peerEphPub = fromB64(peer.ephPub);

    // libsodium low-order/degenerate peer key'de crypto_scalarmult -1 döner → wrapper throw eder.
    let keys: { sharedRx: Uint8Array; sharedTx: Uint8Array };
    try {
      keys =
        role === 'client'
          ? sodium.crypto_kx_client_session_keys(selfEphPub, selfEphSec, peerEphPub)
          : sodium.crypto_kx_server_session_keys(selfEphPub, selfEphSec, peerEphPub);
    } catch {
      throw new CryptoError('invalid peer ephemeral key (low-order/degenerate)');
    }

    // (CONTRACT-C3 · 2) all-zero / low-order shared secret'i sabit-zamanlı reddet (belt-and-suspenders).
    if (isDegenerateKey(keys.sharedRx) || isDegenerateKey(keys.sharedTx)) {
      throw new CryptoError('degenerate shared secret rejected');
    }

    return new Session(keys.sharedRx, keys.sharedTx);
  }

  /**
   * AEAD şifreleme. nonce HER mesajda rastgele 24 byte (XChaCha20) → benzersizlik.
   * `fixedNonce` YALNIZCA deterministik interop test vektörleri için verilir; üretim
   * çağrıları HİÇBİR ZAMAN nonce vermez (CSPRNG zorunlu).
   */
  encrypt(
    plaintext: Uint8Array,
    ad: Uint8Array,
    fixedNonce?: Uint8Array,
  ): { nonce: Uint8Array; ct: Uint8Array } {
    const nonce =
      fixedNonce ?? sodium.randombytes_buf(sodium.crypto_aead_xchacha20poly1305_ietf_NPUBBYTES);
    const ct = sodium.crypto_aead_xchacha20poly1305_ietf_encrypt(plaintext, ad, null, nonce, this.tx);
    return { nonce, ct };
  }

  /**
   * AEAD çözme. Yanlış anahtar / oynanmış envelope / tekrar-nonce → DecryptError.
   *
   * REPLAY GARANTİSİ (belgeli):
   *  - Bu Session örneği yaşadığı sürece aynı (epoch, nonce) çifti EN FAZLA bir kez kabul edilir.
   *  - Görülen nonce'lar son REPLAY_WINDOW (=4096) ile SINIRLIDIR; taşınca en eski atılır (LRU).
   *  - `epoch` verilirse kabul epoch'a bağlanır: daha ESKİ epoch → 'stale epoch' reddi;
   *    daha YENİ epoch → pencere sıfırlanır (yeni epoch = yeni anahtar dönemi, eski nonce'lar konusuz).
   *  - Reconnect ile YENİ Session türetilirse pencere sıfırlanır; bu yüzden reconnect DAİMA epoch
   *    rotasyonu ile yapılmalı (eski-epoch envelope'ları yeni pencerede stale olarak düşer).
   *  - XChaCha nonce'u 24-byte CSPRNG olduğundan pencere-dışı çakışma olasılığı ihmal edilebilir.
   */
  decrypt(ct: Uint8Array, nonce: Uint8Array, ad: Uint8Array, epoch?: number): Uint8Array {
    const ep = epoch ?? 0;
    if (ep < this.maxEpochSeen) {
      throw new DecryptError('stale epoch'); // eski epoch → replay penceresi dışı
    }
    if (ep > this.maxEpochSeen) {
      this.maxEpochSeen = ep; // yeni epoch penceresi: eski nonce hafızasını temizle
      this.seenNonces.clear();
    }

    const nonceKey = b64(nonce);
    if (this.seenNonces.has(nonceKey)) {
      throw new DecryptError('nonce replay');
    }

    let plaintext: Uint8Array;
    try {
      plaintext = sodium.crypto_aead_xchacha20poly1305_ietf_decrypt(null, ct, ad, nonce, this.rx);
    } catch {
      throw new DecryptError();
    }

    // Yalnız BAŞARILI decrypt sonrası kaydet (başarısız denemeler pencereyi kirletmez / DoS'a açmaz).
    this.seenNonces.add(nonceKey);
    if (this.seenNonces.size > REPLAY_WINDOW) {
      const oldest = this.seenNonces.values().next().value as string | undefined;
      if (oldest !== undefined) this.seenNonces.delete(oldest); // LRU eviction → bounded bellek
    }
    return plaintext;
  }
}
