import { describe, it, expect, beforeAll } from 'vitest';
import {
  ready,
  generateIdentityKeyPair,
  fingerprintIdentity,
  numericFingerprint,
  createSafetyNumber,
  createVerifyQrPayload,
  verifyPeerQrPayload,
  VERIFY_PAYLOAD_VERSION,
} from '../src/index.js';

// Faz 3.5 AUDIT — kriptografik format/padding/collision/sürüm sertleştirme.

describe('Safety audit — fingerprint collision & format', () => {
  beforeAll(async () => {
    await ready();
  });

  it('100 farklı identityPub için fingerprint collision yok', () => {
    const fps = new Set<string>();
    for (let i = 0; i < 100; i++) {
      fps.add(fingerprintIdentity(generateIdentityKeyPair().publicKey));
    }
    expect(fps.size).toBe(100);
  });

  it('numericFingerprint daima 30 hane (6×5, padded — leading zero düşmez)', () => {
    for (let i = 0; i < 100; i++) {
      const num = numericFingerprint(generateIdentityKeyPair().publicKey);
      expect(num).toMatch(/^\d{30}$/); // tam 30 hane → her 5'li grup padded
      const groups = num.match(/.{5}/g)!;
      expect(groups).toHaveLength(6);
      for (const g of groups) expect(g).toMatch(/^\d{5}$/); // 00000–99999
    }
  });

  it('100 farklı pair için safety number daima 60 hane (12×5 padded)', () => {
    for (let i = 0; i < 100; i++) {
      const a = generateIdentityKeyPair().publicKey;
      const b = generateIdentityKeyPair().publicKey;
      const sn = createSafetyNumber(a, b);
      const raw = sn.replace(/\s/g, '');
      expect(raw).toMatch(/^\d{60}$/);
      const groups = sn.split(' ');
      expect(groups).toHaveLength(12);
      for (const g of groups) expect(g).toMatch(/^\d{5}$/);
    }
  });
});

describe('Safety audit — symmetry & roomId binding', () => {
  beforeAll(async () => {
    await ready();
  });

  it('A(self=A,peer=B) === B(self=B,peer=A) (rol-bağımsız simetri)', () => {
    for (let i = 0; i < 20; i++) {
      const A = generateIdentityKeyPair().publicKey;
      const B = generateIdentityKeyPair().publicKey;
      expect(createSafetyNumber(A, B, 'room-x')).toBe(createSafetyNumber(B, A, 'room-x'));
    }
  });

  it('aynı roomId → aynı; farklı roomId → farklı; roomId\'siz → farklı', () => {
    const A = generateIdentityKeyPair().publicKey;
    const B = generateIdentityKeyPair().publicKey;
    const r1 = createSafetyNumber(A, B, 'room1');
    const r1b = createSafetyNumber(B, A, 'room1');
    const r2 = createSafetyNumber(A, B, 'room2');
    const none = createSafetyNumber(A, B);
    expect(r1).toBe(r1b); // aynı roomId, iki taraf
    expect(r1).not.toBe(r2); // farklı roomId
    expect(r1).not.toBe(none); // roomId'li vs roomId'siz
    expect(none).toBe(createSafetyNumber(B, A)); // roomId'siz de simetrik
  });
});

describe('Safety audit — QR payload sürüm & extra-field stratejisi', () => {
  beforeAll(async () => {
    await ready();
  });

  it('bilinmeyen sürüm reddedilir (version gate)', () => {
    const peer = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(peer.publicKey, fingerprintIdentity(peer.publicKey));
    const wrongVersion = { ...payload, v: 999 };
    expect(verifyPeerQrPayload(wrongVersion, peer.publicKey)).toBe(false);
    // doğru sürüm hâlâ geçer
    expect(payload.v).toBe(VERIFY_PAYLOAD_VERSION);
    expect(verifyPeerQrPayload(payload, peer.publicKey)).toBe(true);
  });

  it('extra alan YOK SAYILIR — geçerli payload + ek alan hâlâ true', () => {
    const peer = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(peer.publicKey, fingerprintIdentity(peer.publicKey));
    const withExtra = { ...payload, evil: 'ignored', nested: { a: 1 } };
    // Ek alan kararı DEĞİŞTİREMEZ (fpr public key'e bağlı).
    expect(verifyPeerQrPayload(withExtra, peer.publicKey)).toBe(true);
  });

  it('extra alan tamper\'ı maskeleyemez — bozuk fpr + ek alan yine false', () => {
    const peer = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(peer.publicKey, fingerprintIdentity(peer.publicKey));
    const tampered = { ...payload, fpr: '0000 0000', evil: 'x' };
    expect(verifyPeerQrPayload(tampered, peer.publicKey)).toBe(false);
  });
});
