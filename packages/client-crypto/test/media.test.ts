import { describe, it, expect, beforeAll } from 'vitest';
import {
  ready,
  generateIdentityKeyPair,
  generateIdentitySigningKeyPair,
  generateEphemeralKeyPair,
  buildSignedKeyBundle,
  Session,
  sealEnvelope,
  generateMediaKey,
  encryptMedia,
  decryptMedia,
  createMediaEnvelope,
  openMediaEnvelope,
  stripExif,
  sanitizeMediaMetadata,
  SecureMediaViewer,
  DecryptError,
  type SelfKeys,
} from '../src/index.js';
import { MediaState, canMediaTransition } from '@tokengate/shared';

function makeClient() {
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
  return { self, bundle };
}

const enc = (s: string) => new TextEncoder().encode(s);
const dec = (b: Uint8Array) => new TextDecoder().decode(b);

describe('Media encryption', () => {
  beforeAll(async () => {
    await ready();
  });

  it('encrypt → decrypt PASS (round-trip)', () => {
    const key = generateMediaKey();
    const plain = enc('GIZLI_FOTO_BYTES_😀');
    const blob = encryptMedia(plain, key);
    expect(dec(decryptMedia(blob, key))).toBe('GIZLI_FOTO_BYTES_😀');
  });

  it('yanlış media key ile decrypt FAIL', () => {
    const blob = encryptMedia(enc('x'), generateMediaKey());
    expect(() => decryptMedia(blob, generateMediaKey())).toThrow(DecryptError);
  });

  it('blob plaintext SIZDIRMAZ (magic/header/content yok)', () => {
    const secret = 'SUPER_SECRET_MEDIA_MARKER';
    const blob = encryptMedia(enc(secret), generateMediaKey());
    const asText = Buffer.from(blob).toString('latin1');
    expect(asText).not.toContain(secret);
    expect(asText).not.toContain('SECRET');
  });

  it('media key + metadata E2EE envelope ile taşınır (server göremez), peer açar', () => {
    const A = makeClient();
    const B = makeClient();
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);

    const mediaKey = generateMediaKey();
    const metadata = sanitizeMediaMetadata({ mediaId: 'm1', mimeType: 'image/jpeg', sizeBytes: 1234, ttlSec: 300 });
    const env = createMediaEnvelope(sa, { roomId: 'r', senderId: 'A', epoch: 1, ts: 1000 }, { mediaKey, metadata });

    // envelope ct opak — media key düz görünmez
    expect(env.ct).not.toContain(mediaKey);

    const payload = openMediaEnvelope(sb, env);
    expect(payload.mediaKey).toBe(mediaKey);
    expect(payload.metadata.mediaId).toBe('m1');
  });

  it('openMediaEnvelope: null metadata REDDEDİLİR (typeof null === object tuzağı)', () => {
    const A = makeClient();
    const B = makeClient();
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    // meta=null olan bir payload'ı doğrudan seal edip B'de aç → şema reddi.
    const env = sealEnvelope(
      sa,
      { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 },
      JSON.stringify({ mk: generateMediaKey(), meta: null }),
    );
    expect(() => openMediaEnvelope(sb, env)).toThrow(DecryptError);
  });

  it('openMediaEnvelope: şema-dışı metadata (eksik/yanlış-tipli alan) REDDEDİLİR', () => {
    const A = makeClient();
    const B = makeClient();
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const badMetas = [
      { mediaId: '', mimeType: 'image/png', sizeBytes: 1, viewOnce: true, ttlSec: 0 }, // boş mediaId
      { mediaId: 'm', mimeType: 'image/png', sizeBytes: -1, viewOnce: true, ttlSec: 0 }, // negatif boyut
      { mediaId: 'm', mimeType: 'image/png', sizeBytes: 1, viewOnce: 'yes', ttlSec: 0 }, // viewOnce string
      { mediaId: 'm', mimeType: 'image/png', sizeBytes: 1, viewOnce: true }, // ttlSec eksik
      { mediaId: 'm', sizeBytes: 1, viewOnce: true, ttlSec: 0 }, // mimeType eksik
    ];
    for (let i = 0; i < badMetas.length; i++) {
      const env = sealEnvelope(
        sa,
        { roomId: 'r', senderId: 'A', epoch: 1, ts: 100 + i },
        JSON.stringify({ mk: generateMediaKey(), meta: badMetas[i] }),
      );
      expect(() => openMediaEnvelope(sb, env)).toThrow(DecryptError);
    }
  });

  it('openMediaEnvelope: mk eksik/boş REDDEDİLİR', () => {
    const A = makeClient();
    const B = makeClient();
    const sa = Session.derive(A.self, B.bundle);
    const sb = Session.derive(B.self, A.bundle);
    const meta = sanitizeMediaMetadata({ mediaId: 'm', mimeType: 'image/png', sizeBytes: 1, ttlSec: 0 });
    const env = sealEnvelope(
      sa,
      { roomId: 'r', senderId: 'A', epoch: 1, ts: 1 },
      JSON.stringify({ mk: '', meta }),
    );
    expect(() => openMediaEnvelope(sb, env)).toThrow(DecryptError);
  });
});

describe('EXIF strip', () => {
  beforeAll(async () => {
    await ready();
  });

  // SOI + APP1(EXIF "Exif\0\0...") + SOS + veri + EOI içeren minimal JPEG.
  function jpegWithExif(): Uint8Array {
    const exifPayload = enc('Exif\0\0GPSLatitude=41.0;Make=SECRETCAM');
    const len = exifPayload.length + 2; // uzunluk kendisi dahil
    return new Uint8Array([
      0xff, 0xd8, // SOI
      0xff, 0xe1, (len >> 8) & 0xff, len & 0xff, ...exifPayload, // APP1
      0xff, 0xda, 0x00, 0x02, // SOS (min)
      0x12, 0x34, // sıkıştırılmış veri taklidi
      0xff, 0xd9, // EOI
    ]);
  }

  it('JPEG APP1/EXIF segmenti çıkarılır (GPS/Make sızmaz)', () => {
    const original = jpegWithExif();
    const cleaned = stripExif(original, 'image/jpeg');
    const text = Buffer.from(cleaned).toString('latin1');
    expect(text).not.toContain('Exif');
    expect(text).not.toContain('GPSLatitude');
    expect(text).not.toContain('SECRETCAM');
    // SOI ve EOI korunur
    expect(cleaned[0]).toBe(0xff);
    expect(cleaned[1]).toBe(0xd8);
    expect(cleaned[cleaned.length - 2]).toBe(0xff);
    expect(cleaned[cleaned.length - 1]).toBe(0xd9);
    expect(cleaned.length).toBeLessThan(original.length);
  });

  it('sanitizeMediaMetadata yalnız güvenli alanları korur (gps/konum atılır)', () => {
    const sanitized = sanitizeMediaMetadata({
      mediaId: 'm1',
      mimeType: 'image/jpeg',
      sizeBytes: 10,
      ttlSec: 60,
      // @ts-expect-error — denylist alanı bilerek veriliyor
      gps: '41.0,29.0',
      // @ts-expect-error
      device: 'iPhone',
    });
    expect(Object.keys(sanitized).sort()).toEqual(['mediaId', 'mimeType', 'sizeBytes', 'ttlSec', 'viewOnce']);
    expect((sanitized as any).gps).toBeUndefined();
    expect((sanitized as any).device).toBeUndefined();
  });

  it('desteklenmeyen tip için strip zorunluluğu (CryptoError)', () => {
    expect(() => stripExif(enc('x'), 'application/pdf')).toThrow();
  });

  // PNG chunk kurucu: length(4 BE) + type(4) + data + crc(4, test'te sıfır — stripPng CRC doğrulamaz).
  function pngChunk(type: string, data: Uint8Array): number[] {
    const len = data.length;
    return [
      (len >>> 24) & 0xff, (len >>> 16) & 0xff, (len >>> 8) & 0xff, len & 0xff,
      type.charCodeAt(0), type.charCodeAt(1), type.charCodeAt(2), type.charCodeAt(3),
      ...data,
      0, 0, 0, 0, // crc (test)
    ];
  }

  function pngWithMetadata(): Uint8Array {
    const PNG_SIG = [137, 80, 78, 71, 13, 10, 26, 10];
    return new Uint8Array([
      ...PNG_SIG,
      ...pngChunk('IHDR', enc('IHDRDATA13xxx')), // kritik → korunur
      ...pngChunk('tEXt', enc('Comment=SECRET_LEAK')), // metaveri → ATILIR
      ...pngChunk('eXIf', enc('GPSLatitude=41.0')), // EXIF → ATILIR
      ...pngChunk('zzZz', enc('UNKNOWN_ANCILLARY_FINGERPRINT')), // bilinmeyen ancillary → ATILIR
      ...pngChunk('iCCP', enc('ICCPROFILE_FINGERPRINT')), // fingerprint edilebilir → ATILIR
      ...pngChunk('gAMA', enc('\x00\x00\x00\x01')), // güvenli render → KORUNUR
      ...pngChunk('IDAT', enc('IMAGEDATA')), // kritik → korunur
      ...pngChunk('IEND', new Uint8Array(0)), // kritik → korunur
    ]);
  }

  it('PNG ALLOWLIST: bilinmeyen ancillary + metaveri + iCCP ATILIR; kritik/güvenli KORUNUR', () => {
    const cleaned = stripExif(pngWithMetadata(), 'image/png');
    const text = Buffer.from(cleaned).toString('latin1');
    // Atılanlar (allowlist dışı) sızmamalı:
    expect(text).not.toContain('tEXt');
    expect(text).not.toContain('SECRET_LEAK');
    expect(text).not.toContain('eXIf');
    expect(text).not.toContain('GPSLatitude');
    expect(text).not.toContain('UNKNOWN_ANCILLARY_FINGERPRINT');
    expect(text).not.toContain('zzZz'); // bilinmeyen chunk türü de gitmeli
    expect(text).not.toContain('iCCP');
    expect(text).not.toContain('ICCPROFILE_FINGERPRINT');
    // Allowlist içi korunur:
    expect(text).toContain('IHDR');
    expect(text).toContain('gAMA'); // güvenli render chunk
    expect(text).toContain('IDAT');
    expect(text).toContain('IEND');
  });
});

describe('View-once secure viewer', () => {
  it('ilk açılış PASS, ikinci açılış FAIL (view-once)', () => {
    const v = new SecureMediaViewer(10_000);
    expect(v.open(1000)).toBe(true);
    expect(v.state).toBe('viewing');
    expect(v.open(2000)).toBe(false); // ikinci açılış reddedilir
  });

  it('TTL geçmiş medya açılışı FAIL → expired', () => {
    const v = new SecureMediaViewer(1000);
    expect(v.open(2000)).toBe(false);
    expect(v.state).toBe('expired');
  });

  it('capture olayı → black/captured state', () => {
    const v = new SecureMediaViewer(10_000);
    v.open(100);
    v.onCaptureEvent();
    expect(v.state).toBe('captured');
  });

  it('app background → black/captured state', () => {
    const v = new SecureMediaViewer(10_000);
    v.open(100);
    v.onBackground();
    expect(v.state).toBe('captured');
  });

  it('consume sonrası consumed (storage erişimi kapanır)', () => {
    const v = new SecureMediaViewer(10_000);
    v.open(100);
    v.consume();
    expect(v.state).toBe('consumed');
  });
});

describe('Media state machine (shared)', () => {
  it('view-once geçişleri: delivered→opened→consumed', () => {
    expect(canMediaTransition(MediaState.delivered, MediaState.opened)).toBe(true);
    expect(canMediaTransition(MediaState.opened, MediaState.consumed)).toBe(true);
  });

  it('opened sonrası tekrar delivered/opened YASAK (view-once)', () => {
    expect(canMediaTransition(MediaState.opened, MediaState.delivered)).toBe(false);
    expect(canMediaTransition(MediaState.consumed, MediaState.opened)).toBe(false);
  });

  it('expired/consumed sonrası yalnız deleted', () => {
    expect(canMediaTransition(MediaState.expired, MediaState.deleted)).toBe(true);
    expect(canMediaTransition(MediaState.consumed, MediaState.deleted)).toBe(true);
    expect(canMediaTransition(MediaState.deleted, MediaState.uploaded)).toBe(false);
  });
});
