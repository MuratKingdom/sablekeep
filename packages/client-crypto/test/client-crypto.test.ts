import { describe, it, expect, beforeAll } from 'vitest';
import {
  ready,
  generateIdentityKeyPair,
  generateIdentitySigningKeyPair,
  generateEphemeralKeyPair,
  buildSignedKeyBundle,
  Session,
  sealEnvelope,
  openEnvelope,
  createSafetyNumber,
  DecryptError,
  CryptoError,
  type PublicKeyBundle,
  type SelfKeys,
} from '../src/index.js';
import { ENVELOPE_VERSION, CIPHER_ALG } from '@tokengate/shared';

// İki client simülasyonu — GERÇEK libsodium crypto. Server/gateway BU PAKETİ kullanmaz.

interface SimClient {
  memberId: string;
  identity: ReturnType<typeof generateIdentityKeyPair>;
  sign: ReturnType<typeof generateIdentitySigningKeyPair>;
  eph: ReturnType<typeof generateEphemeralKeyPair>;
  self: SelfKeys;
  bundle: PublicKeyBundle; // ephPub, identitySignSec ile İMZALANMIŞ (CONTRACT-C3)
}

function makeClient(memberId: string): SimClient {
  const identity = generateIdentityKeyPair();
  const sign = generateIdentitySigningKeyPair();
  const eph = generateEphemeralKeyPair();
  const self: SelfKeys = {
    identityPub: identity.publicKey,
    identitySignPub: sign.publicKey,
    identitySignSec: sign.privateKey,
    eph,
  };
  const bundle = buildSignedKeyBundle({
    identityPub: identity.publicKey,
    identitySignPub: sign.publicKey,
    identitySignSec: sign.privateKey,
    ephPub: eph.publicKey,
  });
  return { memberId, identity, sign, eph, self, bundle };
}

describe('@tokengate/client-crypto', () => {
  beforeAll(async () => {
    await ready();
  });

  it('iki client keypair üretir; public key bundle yalnız public veri içerir', () => {
    const a = makeClient('A');
    expect(a.bundle.identityPub).toMatch(/.+/);
    expect(a.bundle.ephPub).toMatch(/.+/);
    // CONTRACT-C3: imzalı bundle Ed25519 identitySignPub + detached ephPubSig taşır.
    expect(a.bundle.identitySignPub).toMatch(/.+/);
    expect(a.bundle.ephPubSig).toMatch(/.+/);
    // bundle'da private key/imza-secret ALANI yok (yapısal).
    expect((a.bundle as any).privateKey).toBeUndefined();
    expect((a.bundle as any).secret).toBeUndefined();
    expect((a.bundle as any).identitySignSec).toBeUndefined();
    // imza private key'i bundle JSON'una sızmaz.
    const bundleJson = JSON.stringify(a.bundle);
    expect(bundleJson).not.toContain(Buffer.from(a.sign.privateKey).toString('base64'));
  });

  it('public key exchange sonrası A→B encrypt/decrypt PASS', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);

    const env = sealEnvelope(sa, { roomId: 'r1', senderId: 'A', epoch: 1, ts: 1000 }, 'merhaba');
    expect(openEnvelope(sb, env)).toBe('merhaba');
  });

  it('B→A encrypt/decrypt PASS (çift yönlü)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);

    const env = sealEnvelope(sb, { roomId: 'r1', senderId: 'B', epoch: 1, ts: 2000 }, 'selam A');
    expect(openEnvelope(sa, env)).toBe('selam A');
  });

  it('rol-deterministik: identityPub karşılaştırması iki tarafta uyumlu state verir', () => {
    // makeClient sırası fark etmeksizin A.tx==B.rx ve B.tx==A.rx olmalı.
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const e1 = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 10 }, 'x1');
    const e2 = sealEnvelope(sb, { roomId: 'r', senderId: 'B', epoch: 1, ts: 11 }, 'x2');
    expect(openEnvelope(sb, e1)).toBe('x1');
    expect(openEnvelope(sa, e2)).toBe('x2');
  });

  it('YANLIŞ peer key ile decrypt FAIL', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const C = makeClient('C'); // yabancı
    const sa = Session.derive(A.self, B.bundle);
    const scWrong = Session.derive(C.self, A.bundle); // C, A ile türetir ama mesaj B için

    const env = sealEnvelope(sa, { roomId: 'r1', senderId: 'A', epoch: 1, ts: 1000 }, 'gizli');
    expect(() => openEnvelope(scWrong, env)).toThrow(DecryptError);
  });

  it('metadata tampering (senderId değişimi) decrypt FAIL (ad bağlama)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);

    const env = sealEnvelope(sa, { roomId: 'r1', senderId: 'A', epoch: 1, ts: 1000 }, 'merhaba');
    const tampered = { ...env, senderId: 'EVE' };
    expect(() => openEnvelope(sb, tampered)).toThrow(DecryptError);
  });

  it('nonce benzersizliği: ardışık şifrelemeler farklı nonce üretir', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const e1 = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 }, 'm');
    const e2 = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 2 }, 'm');
    expect(e1.nonce).not.toBe(e2.nonce);
  });

  it('nonce replay reddedilir (aynı envelope iki kez çözülemez)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);

    const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 }, 'tekrar');
    expect(openEnvelope(sb, env)).toBe('tekrar');
    expect(() => openEnvelope(sb, env)).toThrow(DecryptError); // replay
  });

  it('ciphertext plaintext SIZDIRMAZ (ct içinde düz mesaj yok)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const secret = 'COK_GIZLI_MESAJ_12345';
    const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 }, secret);
    expect(env.ct).not.toContain(secret);
    // base64 decode edilse bile düz metin yok (AEAD ciphertext).
    expect(Buffer.from(env.ct, 'base64').toString('utf8')).not.toContain('GIZLI');
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// CONTRACT-C3 — E2EE ephemeral key exchange KİMLİK DOĞRULAMA (MITM fail-closed)
// ─────────────────────────────────────────────────────────────────────────────
describe('CONTRACT-C3 — authenticated ephemeral key exchange', () => {
  beforeAll(async () => {
    await ready();
  });

  it('geçerli imzalı bundle ile derive PASS', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    expect(() => Session.derive(A.self, B.bundle)).not.toThrow();
    expect(() => Session.derive(B.self, A.bundle)).not.toThrow();
  });

  it('relay ephPub SUBSTITUTION (MITM): imza tutmaz → CryptoError (fail-closed)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const Eve = makeClient('Eve'); // relay taze ephemeral üretir
    // Relay B'nin bundle'ında ephPub'ı Eve'inkiyle değiştirir ama B'nin identitySignPub/ephPubSig'ini korur.
    const mitmBundle: PublicKeyBundle = { ...B.bundle, ephPub: Eve.bundle.ephPub };
    expect(() => Session.derive(A.self, mitmBundle)).toThrow(CryptoError);
    expect(() => Session.derive(A.self, mitmBundle)).toThrow(/unauthenticated peer ephemeral key/);
  });

  it('relay hem ephPub hem identitySignPub değiştirir ama ephPubSig eski kalır → CryptoError', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const Eve = makeClient('Eve');
    // Relay identitySignPub'ı Eve'inkiyle değiştirse de eski ephPubSig yeni signPub ile doğrulanmaz.
    const mitmBundle: PublicKeyBundle = {
      ...B.bundle,
      ephPub: Eve.bundle.ephPub,
      identitySignPub: Eve.bundle.identitySignPub,
    };
    expect(() => Session.derive(A.self, mitmBundle)).toThrow(CryptoError);
  });

  it('bozuk/eksik ephPubSig → CryptoError (fail-closed, crash değil)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const bad: PublicKeyBundle = { ...B.bundle, ephPubSig: 'not-a-valid-signature!!!' };
    expect(() => Session.derive(A.self, bad)).toThrow(CryptoError);
  });

  it('low-order ephPub (32 sıfır byte, saldırgan imzalı) → shared secret reddi (fail-closed)', () => {
    const A = makeClient('A');
    const Eve = makeClient('Eve');
    // Saldırgan kendi signing key'iyle 32-sıfır-byte "ephPub"u imzalar → imza DOĞRULANIR,
    // ama X25519 scalarmult low-order noktada degenerate/all-zero olur → derive fail-closed.
    const zeroPubB64 = Buffer.alloc(32).toString('base64');
    const evil = buildSignedKeyBundle({
      identityPub: Eve.self.identityPub,
      identitySignPub: Eve.self.identitySignPub,
      identitySignSec: Eve.self.identitySignSec,
      ephPub: zeroPubB64,
    });
    expect(() => Session.derive(A.self, evil)).toThrow(CryptoError);
  });

  it('safety number iki tarafın Ed25519 identitySignPub üzerinden hesaplanır (rol-bağımsız simetri)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const fromA = createSafetyNumber(A.self.identitySignPub, B.self.identitySignPub, 'r1');
    const fromB = createSafetyNumber(B.self.identitySignPub, A.self.identitySignPub, 'r1');
    expect(fromA).toBe(fromB);
    // X25519 identityPub kullanılırsa FARKLI kod çıkar (yanlış anahtarı doğrulamayı önler).
    const overKx = createSafetyNumber(A.self.identityPub, B.self.identityPub, 'r1');
    expect(overKx).not.toBe(fromA);
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// LOW — bounded + epoch-tied replay guard
// ─────────────────────────────────────────────────────────────────────────────
describe('replay guard — bounded + epoch-tied', () => {
  beforeAll(async () => {
    await ready();
  });

  it('daha ESKİ epoch envelope reddedilir (stale-epoch replay)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const e2 = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 2, ts: 1 }, 'yeni');
    const e1 = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 2 }, 'eski');
    expect(openEnvelope(sb, e2)).toBe('yeni'); // epoch 2 penceresi açılır
    expect(() => openEnvelope(sb, e1)).toThrow(DecryptError); // epoch 1 < 2 → stale
  });

  it('görülen nonce seti REPLAY_WINDOW üstünde sınırlı kalır (bellek büyümesi yok)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    // 5000 mesaj (> 4096 pencere): hepsi çözülmeli, iç set sınırı aşmamalı.
    for (let i = 0; i < 5000; i++) {
      const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: i }, `m${i}`);
      expect(openEnvelope(sb, env)).toBe(`m${i}`);
    }
    const internal = (sb as any).seenNonces as Set<string>;
    expect(internal.size).toBeLessThanOrEqual(4096);
    // 5000 seal+open turu paralel test yükü altında 5 sn'lik varsayılanı aşabiliyor.
  }, 30_000);
});

// ─────────────────────────────────────────────────────────────────────────────
// CONTRACT-ENVELOPE-AAD — v|alg AD'ye bağlı + open'da min-version/alg zorlanır
// ─────────────────────────────────────────────────────────────────────────────
describe('CONTRACT-ENVELOPE-AAD — version/alg binding & downgrade enforce', () => {
  beforeAll(async () => {
    await ready();
  });

  it('seal ad = v|alg|roomId|epoch|senderId|ts (v ve alg AD prefix\'inde)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 3, ts: 42 }, 'x');
    const adStr = Buffer.from(env.ad, 'base64').toString('utf8');
    expect(adStr).toBe(`${ENVELOPE_VERSION}|${CIPHER_ALG}|r|3|A|42`);
  });

  it('open: env.v < ENVELOPE_VERSION → DecryptError (downgrade reddi, decrypt ÖNCESİ)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 }, 'm');
    const downgraded = { ...env, v: ENVELOPE_VERSION - 1 };
    expect(() => openEnvelope(sb, downgraded)).toThrow(DecryptError);
    expect(() => openEnvelope(sb, downgraded)).toThrow(/version too old/);
  });

  it('open: env.alg tamper → DecryptError (unsupported cipher alg)', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 }, 'm');
    const tampered = { ...env, alg: 'aes-gcm-downgrade' } as unknown as typeof env;
    expect(() => openEnvelope(sb, tampered)).toThrow(DecryptError);
  });

  it('AD prefix tamper (ts) → AEAD doğrulaması düşer', () => {
    const A = makeClient('A');
    const B = makeClient('B');
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const env = sealEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 }, 'm');
    expect(() => openEnvelope(sb, { ...env, ts: 999 })).toThrow(DecryptError);
  });
});
