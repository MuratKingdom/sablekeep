# SAFETY_NUMBER_SPEC.md

> Faz 3.5 — Identity key doğrulama (MITM'e karşı). Impl: `packages/client-crypto/src/{fingerprint,safety-number,verify-payload,trust-store}.ts`.
> **Mutlak:** doğrulama yalnızca **public identity key** + domain separation ile yapılır; private key / shared secret HİÇBİR hesaba/payload'a girmez.

## 1. Amaç
Faz 3 E2EE döngüsü çalışıyor ama anahtar dağıtımını gateway yapıyor → kötü/ele geçirilmiş sunucu sahte
public key enjekte ederse MITM mümkün (R-06). Safety number / fingerprint, kullanıcıların peer identity
key'ini **out-of-band** (QR veya sesli okuma) doğrulamasını sağlar.

## 2. Domain separation (İKİ KATMANLI)
Tüm türevler BLAKE2b (libsodium `crypto_generichash`) ile. Domain separation iki katmanlı:

1. **Keyed BLAKE2b** — key parametresi sabit domain string'i (birincil mekanizma):
   ```
   SAFETY_DOMAIN = "tokengate-safety-v1"   (19 byte; BLAKE2b key aralığında)
   ```
2. **Input prefix bağlama** — hash girişine domain + purpose + bağlam açıkça yazılır:
   ```
   input = SAFETY_DOMAIN | purpose | identityPub [ | roomId ]      (ayırıcı: 0x1f)
   purpose ∈ { "fpr", "num" }   → fingerprint ve safety-number çıktıları çakışmaz
   ```

> Keyed BLAKE2b tek başına yeterli/doğru domain separation'dır; input prefix'i **defense-in-depth** ve
> niyeti in-band görünür kılmak içindir (biri ileride keyed kullanımı kaldırırsa bile ayrım korunur).
> `0x1f` (unit separator) ayırıcı; base64 public key / UUID roomId / sabit purpose'lar bu baytı içermez.
> Versiyon son ekiyle (`-v1`) ileride güvenli rotasyon mümkün.

## 3. Fingerprint (per-identity)
`fingerprintIdentity(identityPub)`:
- `BLAKE2b(SAFETY_DOMAIN|"fpr"|identityPub, key=SAFETY_DOMAIN)` → 32 byte → hex → 4'lü gruplar.
- Oda-bağımsız; trust store anahtarı ve QR `fpr` alanı olarak kullanılır.
- Deterministik: aynı pub → aynı fingerprint; farklı pub → farklı (100-key collision testi).

## 4. Safety number (per-pair, 60 hane)
`createSafetyNumber(selfIdentityPub, peerIdentityPub, roomId?)`:
- Her identity için 30 haneli `numericFingerprint`:
  `BLAKE2b-64(SAFETY_DOMAIN|"num"|identityPub[|roomId], key=domain)` → 6 grup.
  **Her 5 haneli grup, hash'ten 8-BYTE (64-bit) unsigned chunk alınıp** `uint64(chunk) % 100000` →
  `padStart(5)` ile üretilir (tek-byte DEĞİL; her grup ≥64 bit entropiden gelir; mod bias ~5e-15 ihmal).
- İki sayısal parmak izi **sıralanıp** birleştirilir → 60 hane (5'li gruplar).
- Sıralama sayesinde A `(self=A, peer=B)` ile B `(self=B, peer=A)` **aynı** safety number'ı üretir.
- `roomId` verilirse oturuma bağlanır: aynı roomId → aynı; farklı roomId → farklı; roomId'siz → ayrı değer.

> Format kararı: 60 haneli sayısal kod (Signal benzeri). UI 5'li gruplar gösterir; sesli okuma/QR ile karşılaştırılır.
> Padding invariantı: çıktı uzunluğu daima tam 60 hane (grup düşmez) — testle sabitlendi.

## 5. QR verify payload (yalnız public)
`createVerifyQrPayload(selfIdentityPub, fingerprint, version=1)` →
```json
{ "v": 1, "identityPub": "<base64 public>", "fpr": "<fingerprint>" }
```
- **İçermez:** private key, shared secret, token, JWT.
- `verifyPeerQrPayload(peerPayload, expectedPeerIdentityPub)`:
  1. `payload.v === VERIFY_PAYLOAD_VERSION` — **sürüm kapısı** (bilinmeyen sürüm → `false`; downgrade/forward koruması).
  2. `payload.identityPub === expectedPeerIdentityPub` (oturumda görülen public key ile uyuşmalı).
  3. `payload.fpr === fingerprintIdentity(payload.identityPub)` (public'ten YENİDEN hesaplanır → tamper-evident).
  - Üçü de geçerse `true`; aksi halde `false`.
- **Extra-field stratejisi (net):** bilinmeyen ek alanlar **YOK SAYILIR** — güvenlik kararı yalnız
  `{v, identityPub, fpr}` üzerinden verilir. `fpr` public key'e bağlı olduğundan ek alan zerk etmek kararı
  DEĞİŞTİREMEZ; tampered `fpr` ek alanla maskelenemez (testli). Yeni alanlar sürüm bump'ı (v2) ile tanınır.

## 6. Key change detection
`observePeerIdentity(store, peerId, identityPub, now)`:
- İlk görülme → `unverified`.
- Aynı key → status korunur, `lastSeen` güncellenir.
- **Farklı key → `changed`** (ASLA otomatik trust). Caller şunu yapmalı:
  - `security_event{kind:'peer_identity_changed'}` üret (içeriksiz).
  - UI: *"Bu kişinin güvenlik anahtarı değişti. Devam etmeden önce tekrar doğrulayın."*
- `markVerified(store, peerId, now)`: out-of-band doğrulama başarılıysa `verified`.

UI durumları: doğrulanmamış oda → **"Unverified secure session"**; doğrulanmış → **"Verified secure session"**;
değişmiş → uyarı + yeniden doğrulama.

## 7. Trust store
`PeerTrust { peerId, identityPub, fingerprint, status, lastSeen }` — **plaintext mesaj TUTMAZ**;
private key / shared secret TUTMAZ.

| Platform | Persistence |
|----------|-------------|
| iOS | Keychain |
| Android | Keystore / EncryptedSharedPreferences |
| Web (MVP) | IndexedDB/localStorage — **şifrelenmemiş + XSS riski**; güvenlik notu RISK_REGISTER R-21 |

`InMemoryTrustStore` referans/web-fallback implementasyonudur (ve testlerde kullanılır).

## 8. Güvenlik invariantları
- Fingerprint/safety/QR yalnız **public** identity key + domain'den türetilir.
- private key / shared secret / token / JWT hiçbir payload/log içine girmez.
- Key değişimi sessiz geçmez; otomatik trust yoktur.
- Server/gateway bu fonksiyonları çağırmaz (statik guard testi).

## 9. Riskler / kapsam
- **Kapsanan:** MITM doğrulama mekanizması (R-06 azaltıldı — kullanıcı doğrularsa).
- **Açık:** kullanıcı doğrulamayı atlarsa MITM hâlâ mümkün (UX zorlaması V1); Double Ratchet/PCS ayrı (V1).
- Web trust store şifrelenmemiş (R-21) — MVP'de net uyarı.

## 10. Test
- `packages/client-crypto/test/safety-number.test.ts` — deterministik fingerprint, A/B aynı safety number,
  QR no-secret, tamper FAIL, key change detection, trust store metadata-only.
- `packages/client-crypto/test/safety-audit.test.ts` (Faz 3.5 audit) — 100-key collision, 30/60 hane padding
  invariantı, roomId bağlama ayrımı, sürüm kapısı, extra-field yok-sayma + tamper maskeleme reddi.
- Audit raporu: [PHASE3_5_SAFETY_NUMBER_AUDIT.md](PHASE3_5_SAFETY_NUMBER_AUDIT.md).
