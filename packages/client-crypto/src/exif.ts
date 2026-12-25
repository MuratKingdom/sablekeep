import { CryptoError } from './errors.js';
import type { MediaMetadata } from '@tokengate/shared';

// Upload ÖNCESİ metaveri temizliği. EXIF/GPS/timestamp gibi tanımlayıcı veriler ÇIKARILIR.
// MUTLAK: EXIF temizlenmeden encrypt/upload YOK (mimari kural).

// JPEG: SOI korunur; APPn (0xFFE0–0xFFEF, EXIF=APP1) ve COM (0xFFFE) segmentleri ATILIR.
function stripJpeg(buf: Uint8Array): Uint8Array {
  if (buf.length < 2 || buf[0] !== 0xff || buf[1] !== 0xd8) throw new CryptoError('not a JPEG');
  const out: number[] = [0xff, 0xd8];
  let i = 2;
  while (i < buf.length) {
    if (buf[i] !== 0xff) {
      for (; i < buf.length; i++) out.push(buf[i]); // beklenmeyen → kalanı kopyala
      break;
    }
    const marker = buf[i + 1];
    if (marker === 0xda) {
      for (; i < buf.length; i++) out.push(buf[i]); // SOS → sıkıştırılmış veri, kalanı kopyala
      break;
    }
    if (marker >= 0xd0 && marker <= 0xd9) {
      out.push(0xff, marker); // uzunluksuz standalone marker
      i += 2;
      continue;
    }
    const len = (buf[i + 2] << 8) | buf[i + 3]; // uzunluk 2 byte'ı dahil
    const stripped = (marker >= 0xe0 && marker <= 0xef) || marker === 0xfe; // APPn veya COM
    if (!stripped) {
      for (let k = i; k < i + 2 + len; k++) out.push(buf[k]);
    }
    i += 2 + len;
  }
  return new Uint8Array(out);
}

const PNG_SIG = [137, 80, 78, 71, 13, 10, 26, 10];

// PNG ALLOWLIST (denylist DEĞİL — fail-closed): yalnız kritik + BİLİNEN-GÜVENLİ render chunk'ları KORUNUR.
// Diğer HER ŞEY atılır: metaveri (tEXt/iTXt/zTXt/eXIf/tIME), fingerprint edilebilir iCCP ve
// TÜM BİLİNMEYEN ancillary chunk'lar. Böylece gelecekte eklenen/özel chunk'lar sessizce sızmaz.
const PNG_ALLOW = new Set([
  // Kritik chunk'lar (görüntü için zorunlu)
  'IHDR',
  'PLTE',
  'IDAT',
  'IEND',
  // Bilinen-güvenli render/ayar chunk'ları (tanımlayıcı metaveri taşımaz)
  'tRNS',
  'gAMA',
  'cHRM',
  'sRGB',
  'sBIT',
  'bKGD',
  'pHYs',
  'hIST',
  'sPLT',
]);

// PNG: ALLOWLIST dışındaki tüm chunk'lar ATILIR (bilinmeyen ancillary dahil). Kritik chunk'lar korunur.
function stripPng(buf: Uint8Array): Uint8Array {
  for (let k = 0; k < 8; k++) if (buf[k] !== PNG_SIG[k]) throw new CryptoError('not a PNG');
  const out: number[] = [...PNG_SIG];
  let i = 8;
  while (i + 8 <= buf.length) {
    const len = ((buf[i] << 24) | (buf[i + 1] << 16) | (buf[i + 2] << 8) | buf[i + 3]) >>> 0;
    const type = String.fromCharCode(buf[i + 4], buf[i + 5], buf[i + 6], buf[i + 7]);
    const total = 12 + len; // length(4)+type(4)+data+crc(4)
    if (PNG_ALLOW.has(type)) {
      for (let k = i; k < i + total && k < buf.length; k++) out.push(buf[k]);
    }
    i += total;
    if (type === 'IEND') break;
  }
  return new Uint8Array(out);
}

/**
 * Medya baytlarından tanımlayıcı metaveriyi temizler.
 * - image/jpeg → APPn/COM (EXIF dahil) atılır.
 * - image/png → ALLOWLIST: yalnız kritik + güvenli render chunk'ları korunur, gerisi atılır.
 * - diğer → desteklenmeyen; çağıran encrypt etmeden ÖNCE bilinçli karar vermeli (CryptoError).
 */
export function stripExif(buffer: Uint8Array, mimeType: string): Uint8Array {
  switch (mimeType) {
    case 'image/jpeg':
    case 'image/jpg':
      return stripJpeg(buffer);
    case 'image/png':
      return stripPng(buffer);
    default:
      throw new CryptoError(`unsupported media type for exif strip: ${mimeType}`);
  }
}

// Metadata allowlist — yalnız içeriksiz, güvenli alanlar korunur; GPS/konum/cihaz/zaman atılır.
export function sanitizeMediaMetadata(metadata: Partial<MediaMetadata>): MediaMetadata {
  return {
    mediaId: String(metadata.mediaId ?? ''),
    mimeType: String(metadata.mimeType ?? 'application/octet-stream'),
    sizeBytes: Number(metadata.sizeBytes ?? 0),
    viewOnce: metadata.viewOnce ?? true,
    ttlSec: Number(metadata.ttlSec ?? 0),
  };
}
