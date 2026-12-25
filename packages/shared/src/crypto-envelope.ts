// CRYPTO_ENVELOPE_SPEC.md karşılığı — server bu yapıyı TAŞIR, AÇAMAZ.
// Server `ct`/`nonce`/`ad`'yi opak kabul eder; içerik client-side E2EE.
import { z } from 'zod';

export const ENVELOPE_VERSION = 1 as const;
export const CIPHER_ALG = 'x25519-xchacha20poly1305' as const;
// GROUP_ROOM_SPEC §6 — sender-keys grup şifresi (≤100 üye). Server bu zarfı da OPAK
// taşır (ct'yi açamaz); yalnız YAPISAL doğrulama için alg'ı tanıması gerekir. Bu değer
// eklenmeden grup metin mesajları `invalid_event` ile düşerdi (pairwise zarflar geçerken).
export const GROUP_CIPHER_ALG = 'senderkey-xchacha20poly1305' as const;

export interface CryptoEnvelope {
  v: number;              // envelope sürümü (downgrade koruması için min-version enforce)
  roomId: string;
  senderId: string;
  epoch: number;          // grup epoch; 1:1'de sabit
  alg: typeof CIPHER_ALG | typeof GROUP_CIPHER_ALG;
  ephPub?: string;        // base64 — gönderenin session ephemeral public key'i (grup zarfında yok)
  nonce: string;          // base64 (24 byte, XChaCha20)
  ct: string;             // base64 ciphertext — SERVER GÖREMEZ
  ad: string;             // base64 associated data (roomId|epoch|senderId|ts ile bağlı)
  ts: number;             // metadata (gizlenemez)
}

// CONTRACT-SIZECAPS: string alanlar için üst sınırlar. Aşırı boyutlu envelope'lar
// (auth öncesi bellek/CPU DoS yüzeyi) YAPISAL olarak reddedilir. Gateway ayrıca
// WebSocketServer maxPayload = 1 MiB (1048576) ile eşleşerek frame'i JSON.parse'tan
// ÖNCE keser; bu şema ikinci savunma katmanıdır. Değerler > çözülmüş plaintext boyutu
// olacak şekilde bolca seçildi (ct base64 ~1.33x overhead, ~750 KiB plaintext'e denk).
export const cryptoEnvelopeSchema = z.object({
  v: z.number().int(),
  roomId: z.string().min(1),
  senderId: z.string().min(1),
  epoch: z.number().int(),
  alg: z.union([z.literal(CIPHER_ALG), z.literal(GROUP_CIPHER_ALG)]),
  ephPub: z.string().max(512).optional(),
  nonce: z.string().min(1).max(64),
  ct: z.string().min(1).max(1_000_000),
  ad: z.string().max(4096),
  ts: z.number().int(),
}) satisfies z.ZodType<CryptoEnvelope>;
