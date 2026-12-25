import sodium from './sodium.js';

// Identity key DOĞRULAMA (MITM'e karşı). Yalnız PUBLIC identity key + domain separation kullanılır.
// private key / shared secret HİÇBİR fingerprint hesabına girmez.
//
// CONTRACT-C3: Bu fonksiyonlara geçirilen `identitySignPub`, ephemeral substitution'ı kapılayan
// uzun-ömürlü Ed25519 SIGNING public key olmalıdır (X25519 identityPub DEĞİL). Böylece fingerprint /
// safety number, imza doğrulamasını yapan kimlik anahtarını out-of-band doğrular.
export const SAFETY_DOMAIN = 'tokengate-safety-v1';

// Birim ayırıcı (0x1f) — input parçalarını ayırır; canonicalization belirsizliğini önler.
// (base64 public key, UUID roomId ve sabit purpose'lar 0x1f içermez.)
const SEP = String.fromCharCode(0x1f);

function domainKey(): Uint8Array {
  // BLAKE2b ANAHTAR parametresi = domain string (keyed hash → birincil domain separation, 19 byte).
  return sodium.from_string(SAFETY_DOMAIN);
}

// Domain separation İKİ KATMANLI:
//  (1) keyed BLAKE2b (key = SAFETY_DOMAIN) — birincil mekanizma.
//  (2) hash INPUT prefix'i = domain | purpose | pub [ | roomId ] — açık, in-band, purpose-ayrımlı.
// purpose 'fpr' (fingerprint) ile 'num' (safety number) çıktılarının çakışmasını da engeller.
function hashInput(purpose: string, identitySignPub: string, roomId?: string): Uint8Array {
  const parts = [SAFETY_DOMAIN, purpose, identitySignPub];
  if (roomId !== undefined) parts.push(roomId);
  return sodium.from_string(parts.join(SEP));
}

/**
 * Tek bir identity için deterministik, okunabilir fingerprint.
 * BLAKE2b(domain|"fpr"|identitySignPub, key=domain) → 32 byte → hex, 4'lü gruplar.
 * Aynı identitySignPub → aynı fingerprint; farklı → farklı. Oda-bağımsız (trust store / QR için).
 * Girdi: Ed25519 identitySignPub (CONTRACT-C3 — imza doğrulama kökü).
 */
export function fingerprintIdentity(identitySignPub: string): string {
  const h = sodium.crypto_generichash(32, hashInput('fpr', identitySignPub), domainKey());
  const hex = sodium.to_hex(h);
  return (hex.match(/.{1,4}/g) ?? []).join(' ');
}

/**
 * Bir identity için 30 haneli sayısal parmak izi (safety number bileşeni).
 * BLAKE2b(domain|"num"|identitySignPub[|roomId], key=domain) → 64 byte.
 * Her 5 haneli grup, hash'ten alınan 8-BYTE (64-bit) unsigned chunk'tan türetilir:
 *   uint64(chunk) % 100000 → padStart(5). (Tek-byte değil; her grup yeterli entropiden gelir.)
 * roomId verilirse oturuma bağlanır (her iki tarafta aynı roomId → aynı sonuç).
 * Girdi: Ed25519 identitySignPub (CONTRACT-C3 — imza doğrulama kökü).
 */
export function numericFingerprint(identitySignPub: string, roomId?: string): string {
  const h = sodium.crypto_generichash(64, hashInput('num', identitySignPub, roomId), domainKey());
  let digits = '';
  for (let i = 0; i < 6; i++) {
    const chunk = h.slice(i * 8, i * 8 + 8); // 8 byte = 64 bit
    let n = 0n;
    for (const b of chunk) n = (n << 8n) | BigInt(b);
    digits += (n % 100000n).toString().padStart(5, '0'); // 00000–99999
  }
  return digits; // 6 × 5 = 30 hane
}
