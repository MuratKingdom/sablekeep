import { describe, it, expect, beforeAll } from 'vitest';
import {
  ready,
  generateIdentityKeyPair,
  fingerprintIdentity,
  createSafetyNumber,
  createVerifyQrPayload,
  verifyPeerQrPayload,
  InMemoryTrustStore,
  observePeerIdentity,
  markVerified,
  type VerifyQrPayload,
} from '../src/index.js';

// Faz 3.5 — identity doğrulama (MITM'e karşı). GERÇEK libsodium, server bu paketi kullanmaz.

describe('@tokengate/client-crypto — fingerprint & safety number', () => {
  beforeAll(async () => {
    await ready();
  });

  it('aynı identityPub aynı fingerprint üretir (deterministik)', () => {
    const a = generateIdentityKeyPair();
    expect(fingerprintIdentity(a.publicKey)).toBe(fingerprintIdentity(a.publicKey));
  });

  it('farklı identityPub farklı fingerprint üretir', () => {
    const a = generateIdentityKeyPair();
    const b = generateIdentityKeyPair();
    expect(fingerprintIdentity(a.publicKey)).not.toBe(fingerprintIdentity(b.publicKey));
  });

  it('fingerprint okunabilir (gruplu hex) ve hassas materyal içermez', () => {
    const a = generateIdentityKeyPair();
    const fp = fingerprintIdentity(a.publicKey);
    expect(fp).toMatch(/^[0-9a-f ]+$/); // yalnız hex + boşluk
    expect(fp).not.toContain(Buffer.from(a.privateKey).toString('base64'));
    expect(fp).not.toContain(a.publicKey); // ham public key değil, türev
  });

  it('A ve B AYNI safety number üretir (rol-bağımsız, 60 hane)', () => {
    const A = generateIdentityKeyPair();
    const B = generateIdentityKeyPair();
    const fromA = createSafetyNumber(A.publicKey, B.publicKey, 'room1');
    const fromB = createSafetyNumber(B.publicKey, A.publicKey, 'room1');
    expect(fromA).toBe(fromB);
    expect(fromA.replace(/\s/g, '')).toHaveLength(60);
    expect(fromA.replace(/\s/g, '')).toMatch(/^\d{60}$/);
  });

  it('farklı peer çifti farklı safety number verir', () => {
    const A = generateIdentityKeyPair();
    const B = generateIdentityKeyPair();
    const C = generateIdentityKeyPair();
    expect(createSafetyNumber(A.publicKey, B.publicKey)).not.toBe(
      createSafetyNumber(A.publicKey, C.publicKey),
    );
  });
});

describe('QR verify payload', () => {
  beforeAll(async () => {
    await ready();
  });

  it('QR payload yalnız public alan içerir (private/shared/token/JWT YOK)', () => {
    const a = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(a.publicKey, fingerprintIdentity(a.publicKey));
    expect(Object.keys(payload).sort()).toEqual(['fpr', 'identityPub', 'v']);
    const json = JSON.stringify(payload);
    expect(json).not.toContain(Buffer.from(a.privateKey).toString('base64'));
    expect(json.toLowerCase()).not.toContain('jwt');
    expect(json.toLowerCase()).not.toContain('token');
    expect(json.toLowerCase()).not.toContain('secret');
  });

  it('doğru peer payload doğrulanır (true)', () => {
    const peer = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(peer.publicKey, fingerprintIdentity(peer.publicKey));
    expect(verifyPeerQrPayload(payload, peer.publicKey)).toBe(true);
  });

  it('tamper edilmiş fpr reddedilir (false)', () => {
    const peer = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(peer.publicKey, fingerprintIdentity(peer.publicKey));
    // İlk hex hanesini GARANTİLİ farklı bir haneyle değiştir (deterministik tamper).
    const tampered: VerifyQrPayload = {
      ...payload,
      fpr: payload.fpr.replace(/[0-9a-f]/, (c) => (c === '0' ? '1' : '0')),
    };
    expect(verifyPeerQrPayload(tampered, peer.publicKey)).toBe(false);
  });

  it('beklenenden farklı identityPub reddedilir (false)', () => {
    const peer = generateIdentityKeyPair();
    const other = generateIdentityKeyPair();
    const payload = createVerifyQrPayload(peer.publicKey, fingerprintIdentity(peer.publicKey));
    expect(verifyPeerQrPayload(payload, other.publicKey)).toBe(false);
  });

  it('eksik/bozuk payload reddedilir', () => {
    expect(verifyPeerQrPayload(null, 'x')).toBe(false);
    expect(verifyPeerQrPayload({ identityPub: 'x' }, 'x')).toBe(false);
  });
});

describe('Trust store + key change detection', () => {
  beforeAll(async () => {
    await ready();
  });

  it('ilk görülme: unverified kaydedilir, plaintext mesaj tutulmaz', () => {
    const store = new InMemoryTrustStore();
    const peer = generateIdentityKeyPair();
    const r = observePeerIdentity(store, 'peerA', peer.publicKey, 1000);
    expect(r.firstSeen).toBe(true);
    expect(r.status).toBe('unverified');
    const rec = store.get('peerA')!;
    expect(Object.keys(rec).sort()).toEqual(['fingerprint', 'identityPub', 'lastSeen', 'peerId', 'status']);
  });

  it('aynı key tekrar: status korunur (changed DEĞİL)', () => {
    const store = new InMemoryTrustStore();
    const peer = generateIdentityKeyPair();
    observePeerIdentity(store, 'peerA', peer.publicKey, 1000);
    markVerified(store, 'peerA', 1500);
    const r = observePeerIdentity(store, 'peerA', peer.publicKey, 2000);
    expect(r.changed).toBe(false);
    expect(r.status).toBe('verified');
  });

  it('peer identity DEĞİŞİMİ algılanır (changed=true, otomatik trust YOK)', () => {
    const store = new InMemoryTrustStore();
    const peer1 = generateIdentityKeyPair();
    const peer2 = generateIdentityKeyPair(); // saldırgan/yeni cihaz
    observePeerIdentity(store, 'peerA', peer1.publicKey, 1000);
    markVerified(store, 'peerA', 1100);
    const r = observePeerIdentity(store, 'peerA', peer2.publicKey, 2000);
    expect(r.changed).toBe(true);
    expect(r.previousIdentityPub).toBe(peer1.publicKey);
    expect(r.status).toBe('changed'); // ASLA otomatik 'verified'
    expect(store.get('peerA')!.status).toBe('changed');
  });
});
