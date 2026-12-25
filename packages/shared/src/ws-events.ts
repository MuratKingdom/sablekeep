// WEBSOCKET_EVENTS.md karşılığı — realtime protokol sözleşmesi.
// GÜVENLİK KARARI (revize): tokenPlain ASLA gateway'e gitmez.
//   Doğru akış: guest token'ı API /rooms/join'e verir -> API kısa ömürlü oturum JWT döner
//   -> gateway YALNIZ auth{jwt, roomId} kabul eder. Bu yüzden 'join_waiting' KALDIRILDI.
import { z } from 'zod';
import { cryptoEnvelopeSchema, type CryptoEnvelope } from './crypto-envelope.js';
import { SecurityEventType, MemberRole } from './enums.js';

// ─────────────────────────────────────────────────────────────────────────────
// İstemci -> Sunucu (runtime ZOD doğrulamalı; geçersiz event = drop/structured error)
// ─────────────────────────────────────────────────────────────────────────────
export const authEventSchema = z.object({
  t: z.literal('auth'),
  jwt: z.string().min(1),
  roomId: z.string().min(1),
});

// CONTRACT-C3: ephemeral anahtar değişimi uzun-ömürlü Ed25519 identity SIGNING
// anahtarıyla kimlik-doğrulanır (MITM CRITICAL kapanışı). identitySignPub = base64
// Ed25519 public signing key; ephPubSig = crypto_sign_detached(rawBytes(ephPub), identitySignSec).
// İki alan da ZORUNLU: client-crypto Session.derive imzayı derivasyondan ÖNCE doğrular.
// CONTRACT-SIZECAPS: sabit-boyutlu kripto materyali (auth-öncesi bellek/CPU DoS yüzeyi)
// YAPISAL üst sınırla korunur — cryptoEnvelopeSchema.ephPub (.max(512)) ile aynı mantık.
// X25519/Ed25519 public key ~32 byte → ~44 base64 char; Ed25519 imza ~64 byte → ~88 char.
// Sınırlar meşru değerlere bol pay bırakacak şekilde seçildi (128 anahtar, 256 imza).
export const keyBundleEventSchema = z.object({
  t: z.literal('key_bundle'),
  roomId: z.string().min(1),
  identityPub: z.string().min(1).max(128),
  identitySignPub: z.string().min(1).max(128),
  ephPub: z.string().min(1).max(128),
  ephPubSig: z.string().min(1).max(256),
});

// 2.5 — İSTEMCİ MESAJ KİMLİĞİ (cid). Gönderen her giden metin için RASTGELE üretir
// (16 bayt → base64url, 22 karakter). Şifreli zarfın DIŞINDA, `env`'in yanında durur:
// içerikten türetilmez, içerik taşımaz — yalnız sunucunun msg_ack / delivery_failed
// yanıtını gönderenin baloncuğuyla eşleştirmeye yarar. Alfabe + uzunluk sınırı, alanın
// gizli bir içerik kanalına dönüşmesini (ve şişirmeyi) yapısal olarak engeller.
// OPSİYONEL: eski istemciler ve review-bot cid göndermez; onlara ack da gitmez.
export const CLIENT_MSG_ID_MAX = 64;
export const clientMsgIdSchema = z
  .string()
  .min(1)
  .max(CLIENT_MSG_ID_MAX)
  .regex(/^[A-Za-z0-9_-]+$/);

export const msgEventSchema = z.object({
  t: z.literal('msg'),
  env: cryptoEnvelopeSchema, // yalnız YAPI doğrulanır; ct açılmaz
  // Faz 6.17 — GRUP (pairwise E2EE): hedef üye. Pairwise zarf yalnız TEK alıcı
  // tarafından açılabilir; `to` relay'in gereksiz yayınını önler (routing metadata'sı,
  // secret değil). Yoksa (1:1 / eski istemci) relay peer'a/odaya yayınlar.
  to: z.string().min(1).optional(),
  // 2.5 — teslim korelasyonu (bkz. clientMsgIdSchema). Alıcılara İLETİLMEZ.
  cid: clientMsgIdSchema.optional(),
});

export const typingEventSchema = z.object({
  t: z.literal('typing'),
  roomId: z.string().min(1),
});

export const securityEventInSchema = z.object({
  t: z.literal('security_event'),
  roomId: z.string().min(1),
  kind: z.nativeEnum(SecurityEventType),
});

export const leaveEventSchema = z.object({
  t: z.literal('leave'),
  roomId: z.string().min(1),
});

export const pingEventSchema = z.object({ t: z.literal('ping') });

// Faz 4 — view-once medya. media_offer, media key + metadata'yı taşıyan OPAK envelope içerir
// (server açamaz/loglamaz). storageRef = şifreli blob'un depolama anahtarı (içerik değil).
export const mediaOfferEventSchema = z.object({
  t: z.literal('media_offer'),
  roomId: z.string().min(1),
  mediaId: z.string().min(1),
  storageRef: z.string().min(1),
  env: cryptoEnvelopeSchema, // media key + metadata E2EE sealed; ct açılmaz
  // 2.5 — teslim korelasyonu (bkz. clientMsgIdSchema). Alıcılara İLETİLMEZ.
  cid: clientMsgIdSchema.optional(),
});

export const mediaOpenedEventSchema = z.object({
  t: z.literal('media_opened'),
  roomId: z.string().min(1),
  mediaId: z.string().min(1),
});

export const mediaExpiredEventSchema = z.object({
  t: z.literal('media_expired'),
  roomId: z.string().min(1),
  mediaId: z.string().min(1),
});

export const mediaDeletedEventSchema = z.object({
  t: z.literal('media_deleted'),
  roomId: z.string().min(1),
  mediaId: z.string().min(1),
});

// ─────────────────────────────────────────────────────────────────────────────
// V2 (additive) — 1:1 E2EE sesli/görüntülü çağrı SİNYALLEŞMESİ (CONTRACT-SIGNALING).
// Medya WebRTC DTLS-SRTP ile UÇTAN UCA şifreli & peer-to-peer taşınır. Gateway
// SDP/ICE'i tıpkı 'msg' gibi OPAK relay eder: yapısını doğrular, İÇERİĞİNİ asla
// açmaz / loglamaz / persist etmez (çağrılar EFEMERALdir — Zero-Trace ile uyumlu).
// max() sınırları auth-öncesi bellek/CPU DoS yüzeyini keser (envelope ile aynı mantık).
// KAPSAM: yalnız 1:1. Grup A/V burada YOK (gelecekte SFrame/SFU gerektirir).
// DÜRÜSTLÜK: canlı çağrı karşı tarafça (OS kaydı / ikinci cihaz) KAYDEDİLEBİLİR —
// engellenemez; bu bir gizlilik iddiası değil sinyalleşme sözleşmesidir.
// ─────────────────────────────────────────────────────────────────────────────

// Medya türü: yalnız ses ('audio') veya ses+görüntü ('video').
export type CallMediaKind = 'audio' | 'video';
export const callMediaKindSchema = z.enum(['audio', 'video']);

// Çağrı sonlandırma nedeni (opak; UI/metrik için, içerik değil).
export type CallEndReason = 'hangup' | 'declined' | 'busy' | 'failed' | 'unsupported';
export const callEndReasonSchema = z.enum(['hangup', 'declined', 'busy', 'failed', 'unsupported']);

export const callInviteEventSchema = z.object({
  t: z.literal('call_invite'),
  roomId: z.string().min(1),
  media: callMediaKindSchema,
  // CONTRACT-TARGETED-SIGNALING: mesh'te sinyal TEK hedefe gider. YOKSA eski yayın
  // davranışı sürer (1:1 geriye uyum). Hedefin oda üyeliğini GATEWAY doğrular.
  to: z.string().min(1).max(64).optional(),
});

export const callOfferEventSchema = z.object({
  t: z.literal('call_offer'),
  roomId: z.string().min(1),
  sdp: z.string().min(1).max(20000), // opak SDP; gateway açmaz/loglamaz
  // CONTRACT-SDP-AUTH: SDP'yi taşıyan olay Ed25519 ile İMZALIDIR. İmza, gönderenin
  // uzun-ömürlü identitySignSec'iyle üretilir ve alıcı TrustStore'daki identitySignPub
  // ile doğrular (metin yolundaki ephPubSig ile AYNI kök). Gateway imzayı ÜRETEMEZ:
  // özel anahtar cihazdan çıkmaz. İmzasız/geçersiz olay alıcıda REDDEDİLİR (fail-closed),
  // böylece gateway a=fingerprint satırını değiştirip aktif MITM yapamaz.
  // Alan zorunludur — geriye uyum YOKTUR (bkz. TESLIM_IDDIA_DENETIMI_2026-08-22.md, iddia 3).
  sdpSig: z.string().min(1).max(128),
  // CONTRACT-TARGETED-SIGNALING: mesh'te sinyal TEK hedefe gider. YOKSA eski yayın
  // davranışı sürer (1:1 geriye uyum). Hedefin oda üyeliğini GATEWAY doğrular.
  to: z.string().min(1).max(64).optional(),
});

export const callAnswerEventSchema = z.object({
  t: z.literal('call_answer'),
  roomId: z.string().min(1),
  sdp: z.string().min(1).max(20000), // opak SDP; gateway açmaz/loglamaz
  // CONTRACT-SDP-AUTH (bkz. call_offer). Zorunludur; geriye uyum YOKTUR.
  sdpSig: z.string().min(1).max(128),
  // CONTRACT-TARGETED-SIGNALING (bkz. call_invite).
  to: z.string().min(1).max(64).optional(),
});

export const iceCandidateEventSchema = z.object({
  t: z.literal('ice_candidate'),
  roomId: z.string().min(1),
  candidate: z.string().min(1).max(4000), // opak ICE candidate; gateway açmaz/loglamaz
  // CONTRACT-TARGETED-SIGNALING (bkz. call_invite). Mesh'te aday sayısı peer başına
  // ayrı üretilir; hedefsiz yayın hem gereksiz trafik hem yanlış eşleşme demektir.
  to: z.string().min(1).max(64).optional(),
});

export const callEndEventSchema = z.object({
  t: z.literal('call_end'),
  roomId: z.string().min(1),
  reason: callEndReasonSchema,
  // CONTRACT-TARGETED-SIGNALING (bkz. call_invite). Mesh'te tek bir peer'la bağlantı
  // kapatılabilir; `to` yoksa çağrının TAMAMI sonlandırılır (1:1 davranışı).
  to: z.string().min(1).max(64).optional(),
});

export const clientEventSchema = z.discriminatedUnion('t', [
  authEventSchema,
  keyBundleEventSchema,
  msgEventSchema,
  typingEventSchema,
  securityEventInSchema,
  leaveEventSchema,
  pingEventSchema,
  mediaOfferEventSchema,
  mediaOpenedEventSchema,
  mediaExpiredEventSchema,
  mediaDeletedEventSchema,
  // V2 çağrı sinyalleşmesi (opak relay, tıpkı 'msg')
  callInviteEventSchema,
  callOfferEventSchema,
  callAnswerEventSchema,
  iceCandidateEventSchema,
  callEndEventSchema,
]);

export type ClientEvent = z.infer<typeof clientEventSchema>;

export type ClientEventParseResult =
  | { ok: true; event: ClientEvent }
  | { ok: false; error: string };

/**
 * Ham WS payload'ını güvenle ayrıştırır.
 * - JSON parse hatası / şema uyumsuzluğu -> { ok:false } (gateway bağlantıyı drop eder veya
 *   structured error döner). Plaintext/ct loglanmaz; yalnız hata türü taşınır.
 */
export function parseClientEvent(raw: string | Buffer): ClientEventParseResult {
  let json: unknown;
  try {
    json = JSON.parse(typeof raw === 'string' ? raw : raw.toString('utf8'));
  } catch {
    return { ok: false, error: 'invalid_json' };
  }
  const parsed = clientEventSchema.safeParse(json);
  if (!parsed.success) return { ok: false, error: 'invalid_event' };
  return { ok: true, event: parsed.data };
}

// ─────────────────────────────────────────────────────────────────────────────
// Sunucu -> İstemci (server tarafından ÜRETİLİR; inbound değil, runtime-validate gerekmez)
// ─────────────────────────────────────────────────────────────────────────────

export const deliveryFailedReasonSchema = z.enum(['peer_offline', 'rate_limited', 'not_member', 'invalid_event']);
export type DeliveryFailedReason = z.infer<typeof deliveryFailedReasonSchema>;

/**
 * 2.5 — Gönderene teslim onayı. `delivered` = zarfın bu an ÇEVRİMİÇİ olan kaç alıcıya
 * relay edildiği. DÜRÜSTLÜK: bu "okundu" DEĞİLDİR; yalnız karşı cihaz(lar)ın açık
 * bağlantısına iletildiğini söyler. 0 = kimse çevrimiçi değildi (mesaj saklanmaz, kayboldu).
 * Şema, istemci tarafı sözleşme testleri ve tip türetimi içindir (sunucu üretir).
 */
export const msgAckEventSchema = z.object({
  t: z.literal('msg_ack'),
  cid: clientMsgIdSchema,
  delivered: z.number().int().min(0),
});
export type MsgAckEvent = z.infer<typeof msgAckEventSchema>;

/** delivery_failed — `cid` varsa başarısız olan giden mesajı işaret eder (geriye uyum: opsiyonel). */
export const deliveryFailedEventSchema = z.object({
  t: z.literal('delivery_failed'),
  reason: deliveryFailedReasonSchema,
  cid: clientMsgIdSchema.optional(),
});
export type DeliveryFailedEvent = z.infer<typeof deliveryFailedEventSchema>;

export type ServerEvent =
  | { t: 'auth_ok'; memberId: string; role: MemberRole }
  | { t: 'auth_err'; reason: string }
  | { t: 'waiting'; position?: number }                        // lobide bekliyor
  | { t: 'approved'; roomId: string; epoch: number }           // owner onayladı, session başlar
  | { t: 'peer_key_bundle'; memberId: string; identityPub: string; identitySignPub: string; ephPub: string; ephPubSig: string } // CONTRACT-C3: imzalı ephemeral
  | { t: 'msg'; env: CryptoEnvelope }
  | DeliveryFailedEvent
  | MsgAckEvent
  | { t: 'epoch_changed'; epoch: number; reason: 'member_added' | 'member_removed' }
  | { t: 'security_event'; from: string; kind: SecurityEventType } // owner/mod'a fan-out
  | { t: 'media_offer'; from: string; mediaId: string; storageRef: string; env: CryptoEnvelope } // opak relay
  | { t: 'media_opened'; from: string; mediaId: string }
  | { t: 'media_expired'; mediaId: string }
  | { t: 'media_deleted'; mediaId: string }
  // V2 çağrı sinyalleşmesi — gönderenin memberId'si 'from' olarak eklenerek OPAK forward edilir.
  // sdp/candidate açılmaz/loglanmaz/persist edilmez; medya WebRTC DTLS-SRTP ile E2EE peer-to-peer.
  | { t: 'peer_call_invite'; from: string; media: CallMediaKind }
  | { t: 'peer_call_offer'; from: string; sdp: string; sdpSig: string }
  | { t: 'peer_call_answer'; from: string; sdp: string; sdpSig: string }
  | { t: 'peer_ice_candidate'; from: string; candidate: string }
  | { t: 'peer_call_end'; from: string; reason: string }
  // Faz 6.18 sözleşmesi (SEC-GAP #1 kapanışı): üye ayrılınca kalanlara yayınlanır →
  // client sender-key epoch rotasyonu yapar (post-compromise security). memberId =
  // ayrılan üyenin SERVER-bilinen kimliği (içerik değil, routing metadata'sı).
  | { t: 'peer_left'; memberId: string }
  | { t: 'room_closed'; reason: 'ended' | 'expired' | 'wiped' }
  | { t: 'pong' };
