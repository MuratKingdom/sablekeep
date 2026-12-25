import { numericFingerprint } from './fingerprint.js';

// Safety number: iki tarafın Ed25519 identity SIGNING key'lerini (identitySignPub) birleştiren
// 60 haneli doğrulama kodu. Signal benzeri: her identity'nin sayısal parmak izi SIRALANIP
// birleştirilir → her iki tarafta AYNI.
//
// CONTRACT-C3: Safety number, ephemeral substitution'ı KAPILAYAN anahtar üzerinden hesaplanır,
// yani X25519 identityPub DEĞİL, Ed25519 identitySignPub. Böylece kullanıcıların out-of-band
// karşılaştırdığı kod, imza doğrulamasını yapan kimlik anahtarını doğrular; relay MITM yaparsa
// (imza tutmaz + safety number DEĞİŞİR) yanlış "verified" hissi oluşmaz.
//
// private key / shared secret İÇERMEZ; yalnız public identity SIGNING key'lerden türetilir.

/**
 * İki client'ın okuyup karşılaştıracağı 60 haneli safety number.
 * Sıralama sayesinde A(self,peer) ile B(self,peer) AYNI sonucu verir (rol-bağımsız).
 * roomId verilirse oturuma bağlar. Girdiler Ed25519 identitySignPub (base64) olmalıdır.
 */
export function createSafetyNumber(
  selfIdentitySignPub: string,
  peerIdentitySignPub: string,
  roomId?: string,
): string {
  const a = numericFingerprint(selfIdentitySignPub, roomId);
  const b = numericFingerprint(peerIdentitySignPub, roomId);
  const [x, y] = [a, b].sort(); // deterministik birleşim
  const combined = x + y; // 60 hane
  return (combined.match(/.{1,5}/g) ?? []).join(' '); // 5'li gruplar (okunabilir)
}
