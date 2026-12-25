import { describe, it, expect, beforeAll } from 'vitest';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import sodium from '../src/sodium.js';
import {
  ready,
  Session,
  sealEnvelope,
  openEnvelope,
  buildSignedKeyBundle,
  createSafetyNumber,
  DecryptError,
  CryptoError,
  fromB64,
  type SelfKeys,
  type PublicKeyBundle,
  type KeyPair,
} from '../src/index.js';

// ─────────────────────────────────────────────────────────────────────────────
// TG-WIRE-V1 Flutter ↔ TypeScript interop. Vektörler: docs/CRYPTO_INTEROP_TEST_VECTORS.md
// TEST-ONLY private key'ler — gerçek secret DEĞİL, sabit seed'lerden türetilmiş fixture.
//
// CONTRACT-C3: key bundle artık Ed25519 identitySignPub + ephPubSig taşır; derive ephemeral'ı
// imza doğrular. CONTRACT-ENVELOPE-AAD: ad = v|alg|roomId|epoch|senderId|ts (ct bu yüzden yeniden üretildi).
// ─────────────────────────────────────────────────────────────────────────────
const V = {
  identityA: { pub: 'CtzXZktRIuPV1jxYViYfDHpfZPzCNHoh0BE6vauO2UA=', sec: 'Aj6w7mnsa8JtiDbN89XVrdENU1wCfZmIz49stB1fI6M=' },
  identityB: { pub: '3qvioHwN+tPj9Ob6OCTBAp98Q0RMXxa8ZPQcgtSjfnY=', sec: 'b1guM2Zxia2MWOYhULDEFfMsHB/PUm7uGSZAgAECF1I=' },
  ephA: { pub: 'Ptq7A42FE01qIPkkrKQaAqDXr/UDNj+HNWr5RDTXRnA=', sec: 'ZZeiqngL69LnkD02uddrrTHf3HVUtI73pPL6L5t7jS0=' },
  ephB: { pub: 'oJv4n4UGHu8+fjzWVGmShAuUHUOnYeYcabr6RD025gg=', sec: 'zaRhb4s4QMKEOOvu+PNgklMUc5HaWCwIgfRzXrN3MJE=' },
  // NEW — Ed25519 identity SIGNING keypairs (crypto_sign_seed_keypair, seed(n,i)=(n*37+i*11)&0xff)
  signA: {
    pub: 'JUaFkQN5QN0Q32K2p7PgLnIzo6kSX6cGa/wwFMK7jAw=',
    sec: 'cn2Ik56ptL/K1eDr9gEMFyItOENOWWRveoWQm6axvMclRoWRA3lA3RDfYrans+AucjOjqRJfpwZr/DAUwruMDA==',
  },
  signB: {
    pub: 'T0oFvk9hcKms9iNvfR/jSzxl40Obct32O+8aivLm3eE=',
    sec: 'l6KtuMPO2eTv+gUQGyYxPEdSXWhzfomUn6q1wMvW4exPSgW+T2Fwqaz2I299H+NLPGXjQ5ty3fY77xqK8ubd4Q==',
  },
  // NEW — detached ephemeral signatures = crypto_sign_detached(rawBytes(ephPub), identitySignSec)
  ephPubSigA: 'XIm6czIHGvvSyB4rxqGF42tL4a1nCVcORLE90uJpBz9eg1hJVcOxvxDjYbakH7kbd1FF46cH8ThUiQK9y0f1Dw==',
  ephPubSigB: 'vI/Bw7uBHPrycIz8d0R6fuwSdKwihKZJeYilA3I+a8aPW0YiBDpnCnyQ+H25mnLJf0NUPM6hwuo8kB1eofvFAw==',
  // NEG-1 — relay MITM ephemeral (attacker X25519 eph). ephPubSigA/B bunun üzerinde DOĞRULANMAZ.
  ephEve: { pub: 'f3VSywbNGGB2fUPYDzvsHuLhOpDqPzbCEbpWXwMwMhQ=', sec: 'NZqn/xneT2/nevxleegSQhFw1iN5t6xYHDRZR9AubfY=' },
  // NEG-2 — low-order ephPub (32 sıfır byte), saldırgan Ed25519 anahtarıyla İMZALI (imza doğrulanır, DH degenerate).
  signEve: {
    pub: 'CD7qtj4iV8HuomBx9h8+I+jVlUwR+a8GJ0+x2+m2kLQ=',
    sec: 'vMfS3ejz/gkUHyo1QEtWYWx3go2Yo665xM/a5fD7BhEIPuq2PiJXwe6iYHH2Hz4j6NWVTBH5rwYnT7Hb6baQtA==',
  },
  zeroPub: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
  eveSigOverZero: 'O3/a2wVOSOd43zzFRmC07FD+1iSDTnntiJoZxaGxdxvQTL02zZ6KNfCPTlsrwOzZ3XfLfgaffDleG0CVH/H5DA==',
  roomId: 'room-interop-1',
  epoch: 1,
  senderId: 'A',
  ts: 1700000000000,
  plaintext: 'merhaba',
  nonce_b64: 'AwoRGB8mLTQ7QklQV15lbHN6gYiPlp2k',
  ad_b64: 'MXx4MjU1MTkteGNoYWNoYTIwcG9seTEzMDV8cm9vbS1pbnRlcm9wLTF8MXxBfDE3MDAwMDAwMDAwMDA=',
  expectedEnvelope: {
    v: 1,
    roomId: 'room-interop-1',
    senderId: 'A',
    epoch: 1,
    alg: 'x25519-xchacha20poly1305',
    ephPub: 'Ptq7A42FE01qIPkkrKQaAqDXr/UDNj+HNWr5RDTXRnA=',
    nonce: 'AwoRGB8mLTQ7QklQV15lbHN6gYiPlp2k',
    ct: '3+KP2wJHvGG8qQgF2uxrPnbzxJHBPCs=',
    ad: 'MXx4MjU1MTkteGNoYWNoYTIwcG9seTEzMDV8cm9vbS1pbnRlcm9wLTF8MXxBfDE3MDAwMDAwMDAwMDA=',
    ts: 1700000000000,
  },
} as const;

function kp(pub: string, sec: string): KeyPair {
  return { publicKey: pub, privateKey: fromB64(sec) };
}
const selfA: SelfKeys = {
  identityPub: V.identityA.pub,
  identitySignPub: V.signA.pub,
  identitySignSec: fromB64(V.signA.sec),
  eph: kp(V.ephA.pub, V.ephA.sec),
};
const selfB: SelfKeys = {
  identityPub: V.identityB.pub,
  identitySignPub: V.signB.pub,
  identitySignSec: fromB64(V.signB.sec),
  eph: kp(V.ephB.pub, V.ephB.sec),
};
const bundleA: PublicKeyBundle = {
  identityPub: V.identityA.pub,
  identitySignPub: V.signA.pub,
  ephPub: V.ephA.pub,
  ephPubSig: V.ephPubSigA,
};
const bundleB: PublicKeyBundle = {
  identityPub: V.identityB.pub,
  identitySignPub: V.signB.pub,
  ephPub: V.ephB.pub,
  ephPubSig: V.ephPubSigB,
};

const sealParams = {
  roomId: V.roomId,
  senderId: V.senderId,
  epoch: V.epoch,
  ts: V.ts,
  ephPub: V.ephA.pub,
  fixedNonce: fromB64(V.nonce_b64),
};

describe('TG-WIRE-V1 interop (TS ↔ Flutter)', () => {
  beforeAll(async () => {
    await ready();
  });

  it('crypto_kx eşdeğerlik kanıtı: X25519 + BLAKE2b-512 == libsodium crypto_kx', () => {
    // Flutter (package:cryptography) bu taşınabilir formülü uygular. Burada libsodium
    // crypto_kx ile byte-byte aynı olduğunu kanıtlıyoruz.
    const manualKx = (
      selfEphSec: Uint8Array,
      peerEphPub: Uint8Array,
      clientEphPub: Uint8Array,
      serverEphPub: Uint8Array,
      role: 'client' | 'server',
    ) => {
      const q = sodium.crypto_scalarmult(selfEphSec, peerEphPub);
      const msg = new Uint8Array(q.length + clientEphPub.length + serverEphPub.length);
      msg.set(q, 0);
      msg.set(clientEphPub, q.length);
      msg.set(serverEphPub, q.length + clientEphPub.length);
      const keys = sodium.crypto_generichash(64, msg);
      const k0 = keys.slice(0, 32);
      const k1 = keys.slice(32, 64);
      return role === 'client' ? { rx: k0, tx: k1 } : { rx: k1, tx: k0 };
    };

    const ephApub = fromB64(V.ephA.pub);
    const ephAsec = fromB64(V.ephA.sec);
    const ephBpub = fromB64(V.ephB.pub);
    const ephBsec = fromB64(V.ephB.sec);

    // identityPub_B < identityPub_A ⇒ B=client, A=server
    const roleA: 'client' | 'server' = V.identityA.pub < V.identityB.pub ? 'client' : 'server';
    const roleB: 'client' | 'server' = roleA === 'client' ? 'server' : 'client';
    expect(roleA).toBe('server');

    const clientEphPub = roleA === 'client' ? ephApub : ephBpub;
    const serverEphPub = roleA === 'client' ? ephBpub : ephApub;

    const manA = manualKx(ephAsec, ephBpub, clientEphPub, serverEphPub, roleA);
    const manB = manualKx(ephBsec, ephApub, clientEphPub, serverEphPub, roleB);

    const kxA =
      roleA === 'client'
        ? sodium.crypto_kx_client_session_keys(ephApub, ephAsec, ephBpub)
        : sodium.crypto_kx_server_session_keys(ephApub, ephAsec, ephBpub);
    const kxB =
      roleB === 'client'
        ? sodium.crypto_kx_client_session_keys(ephBpub, ephBsec, ephApub)
        : sodium.crypto_kx_server_session_keys(ephBpub, ephBsec, ephApub);

    expect(Array.from(manA.rx)).toEqual(Array.from(kxA.sharedRx));
    expect(Array.from(manA.tx)).toEqual(Array.from(kxA.sharedTx));
    expect(Array.from(manB.rx)).toEqual(Array.from(kxB.sharedRx));
    expect(Array.from(manB.tx)).toEqual(Array.from(kxB.sharedTx));
    // Yön: A.tx == B.rx ve B.tx == A.rx (gönderen→alıcı çözülebilir)
    expect(Array.from(manA.tx)).toEqual(Array.from(manB.rx));
    expect(Array.from(manB.tx)).toEqual(Array.from(manA.rx));
  });

  it('0. imzalı bundle DETERMİNİSTİK: buildSignedKeyBundle fixture ephPubSig\'i birebir üretir (Ed25519)', () => {
    // Ed25519 imzası deterministiktir (RFC 8032) → TS referansı fixture imzasını yeniden üretir.
    const rebuiltA = buildSignedKeyBundle({
      identityPub: V.identityA.pub,
      identitySignPub: V.signA.pub,
      identitySignSec: fromB64(V.signA.sec),
      ephPub: V.ephA.pub,
    });
    const rebuiltB = buildSignedKeyBundle({
      identityPub: V.identityB.pub,
      identitySignPub: V.signB.pub,
      identitySignSec: fromB64(V.signB.sec),
      ephPub: V.ephB.pub,
    });
    expect(rebuiltA).toEqual(bundleA);
    expect(rebuiltB).toEqual(bundleB);
  });

  it('1. test vector\'dan envelope üretir ve beklenen envelope ile birebir uyuşur', () => {
    const sa = Session.derive(selfA, bundleB);
    const env = sealEnvelope(sa, sealParams, V.plaintext);
    expect(env).toEqual(V.expectedEnvelope);
  });

  it('2. safety number Ed25519 identitySignPub üzerinden (rol-bağımsız, deterministik)', () => {
    const fromA = createSafetyNumber(V.signA.pub, V.signB.pub, V.roomId);
    const fromB = createSafetyNumber(V.signB.pub, V.signA.pub, V.roomId);
    expect(fromA).toBe(fromB);
    expect(fromA).toBe('29870 33458 43900 98816 82243 24551 96259 52617 44314 87631 33321 45849');
  });

  it('3. Flutter-uyumlu fixture envelope\'u B açabilir → "merhaba"', () => {
    const sb = Session.derive(selfB, bundleA);
    // Beklenen envelope'u doğrudan tüket (Flutter-üretimi ile aynı baytlar).
    const env = { ...V.expectedEnvelope };
    expect(openEnvelope(sb, env)).toBe(V.plaintext);
  });

  it('4. yanlış AD (senderId tamper) → FAIL', () => {
    const sb = Session.derive(selfB, bundleA);
    const tampered = { ...V.expectedEnvelope, senderId: 'EVE' };
    expect(() => openEnvelope(sb, tampered)).toThrow(DecryptError);
  });

  it('5a. NEG relay MITM ephemeral substitution → derive fail-closed (imza tutmaz)', () => {
    // Relay bundleA'da ephPub'ı Eve'inkiyle değiştirir; identitySignPub/ephPubSig A'nınki kalır.
    // ephPubSigA, ephEve üzerinde DOĞRULANMAZ → CryptoError. İki taraf da fail-closed olmalı.
    const mitmBundle: PublicKeyBundle = { ...bundleA, ephPub: V.ephEve.pub };
    expect(() => Session.derive(selfB, mitmBundle)).toThrow(CryptoError);
    expect(() => Session.derive(selfB, mitmBundle)).toThrow(/unauthenticated peer ephemeral key/);
    // Simetri: A tarafı da B için aynı saldırıyı reddeder.
    const mitmBundleB: PublicKeyBundle = { ...bundleB, ephPub: V.ephEve.pub };
    expect(() => Session.derive(selfA, mitmBundleB)).toThrow(CryptoError);
  });

  it('5b. NEG low-order ephPub (saldırgan imzalı) → shared secret reddi (fail-closed)', () => {
    // Saldırgan 32-sıfır-byte ephPub'u KENDİ Ed25519 anahtarıyla imzalar → imza DOĞRULANIR,
    // ama X25519 scalarmult degenerate/all-zero → derive fail-closed.
    const lowOrderBundle: PublicKeyBundle = {
      identityPub: V.identityA.pub, // selfB.identityPub'dan farklı (rol için)
      identitySignPub: V.signEve.pub,
      ephPub: V.zeroPub,
      ephPubSig: V.eveSigOverZero,
    };
    expect(() => Session.derive(selfB, lowOrderBundle)).toThrow(CryptoError);
  });

  it('6. tamper edilmiş ct → FAIL', () => {
    const sb = Session.derive(selfB, bundleA);
    const ctBytes = fromB64(V.expectedEnvelope.ct);
    ctBytes[ctBytes.length - 1] ^= 0x01; // mac son byte bozulur
    const tampered = {
      ...V.expectedEnvelope,
      ct: sodium.to_base64(ctBytes, sodium.base64_variants.ORIGINAL),
    };
    expect(() => openEnvelope(sb, tampered)).toThrow(DecryptError);
  });

  it('7. nonce replay guard → ikinci open FAIL', () => {
    const sb = Session.derive(selfB, bundleA);
    expect(openEnvelope(sb, { ...V.expectedEnvelope })).toBe(V.plaintext);
    expect(() => openEnvelope(sb, { ...V.expectedEnvelope })).toThrow(DecryptError);
  });

  it('8. server/gateway runtime bu decrypt path\'i import ETMEZ', () => {
    const repoRoot = join(process.cwd(), '..', '..');
    const targets = [join(repoRoot, 'apps', 'api', 'src'), join(repoRoot, 'apps', 'gateway', 'src')];
    const offenders: string[] = [];
    const walk = (dir: string) => {
      let entries: string[];
      try {
        entries = readdirSync(dir);
      } catch {
        return;
      }
      for (const name of entries) {
        const p = join(dir, name);
        if (statSync(p).isDirectory()) {
          if (name === 'node_modules') continue;
          walk(p);
        } else if (p.endsWith('.ts')) {
          const src = readFileSync(p, 'utf8');
          if (/@tokengate\/client-crypto/.test(src)) offenders.push(p);
        }
      }
    };
    targets.forEach(walk);
    expect(offenders, `client-crypto import edildi:\n${offenders.join('\n')}`).toEqual([]);
  });
});
