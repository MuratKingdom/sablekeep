# CRYPTO_ENVELOPE_SPEC.md

> **Altın kural: Custom crypto yazılmaz.** Primitive seviyesinde kendi algoritman yok. Olgun, denetlenmiş kütüphane (libsodium) kullanılır.

## 1. Kütüphane
- **MVP:** libsodium (Flutter: `flutter_sodium` / `sodium_libs`; Node: `sodium-native` / `libsodium-wrappers`).
- **Neden libsodium?** Misuse-resistant API, denetlenmiş, X25519 + XChaCha20-Poly1305 + HKDF/BLAKE2b hazır. Yanlış kullanım yüzeyi düşük.

## 2. Primitive seçimi
| Amaç | Primitive | Neden |
|------|-----------|-------|
| Anahtar değişimi | **X25519** (ECDH) | Hızlı, güvenli, libsodium native |
| Simetrik şifreleme | **XChaCha20-Poly1305 (AEAD)** | 192-bit nonce → nonce çakışma riski pratikte yok; bütünlük dahil |
| Anahtar türetme | **`crypto_kx` (BLAKE2b-512 tabanlı)** | Resmi V1 wire profili (TG-WIRE-V1). Shared secret'tan yönlü `rx`/`tx`. _Not: erken Flutter prototipi HKDF-SHA256 kullanıyordu; interop için kaldırıldı — bkz. §4.2._ |
| İmza (event/identity) | **Ed25519** | Identity & signed control event için |

## 3. Anahtar hiyerarşisi
```
Identity Key (X25519, uzun ömürlü, cihazda secure storage)
        │
        ├─ Ephemeral Session Key (X25519, oda başına) ──► Forward Secrecy
        │
   ECDH(my_ephemeral_priv, peer_pub) = shared_secret
        │
   HKDF(shared_secret, salt=room_id, info="tokengate-v1") = root_key
        │
        ├─ send_chain_key
        └─ recv_chain_key
                │
        her mesajda: message_key = HKDF(chain_key, info="msg"||counter)
                     chain_key   = HKDF(chain_key, info="chain")   (ratchet-lite)
```

- **MVP (1:1):** identity + per-session ephemeral X25519 → ECDH → HKDF → message key'ler. Per-message key türetme ile basit ileri yönlü ratchet.
- **V1:** tam **Double Ratchet** (Signal Protocol). Asenkron, post-compromise security.
- **V2 (grup):** **MLS / RFC 9420** (OpenMLS gibi olgun lib).

## 4. Envelope formatı (wire)
Mesaj server'a/relay'e **ciphertext envelope** olarak gider. Önerilen alanlar (örnek JSON; binary CBOR'a geçilebilir):

```json
{
  "v": 1,                         // envelope version
  "room_id": "uuid",
  "sender_id": "uuid",
  "epoch": 3,                     // grup için; 1:1'de sabit
  "alg": "x25519-xchacha20poly1305",
  "eph_pub": "base64",            // gönderenin session ephemeral public key'i (gerekiyorsa)
  "nonce": "base64(24B)",
  "ct": "base64",                 // XChaCha20-Poly1305 ciphertext
  "ad": "base64",                 // associated data: room_id|epoch|sender_id|ts
  "ts": 1719312000                // metadata (gizlenemez)
}
```

- `ad` (associated data) AEAD ile bağlanır → room/epoch/sender oynanırsa decrypt başarısız.
- Server **`ct`'yi açamaz**; sadece taşır (ve Secure modda saklar).

## 4.1 Implementasyon durumu (Faz 3 — `packages/client-crypto`)
GERÇEK client-side E2EE uygulandı (libsodium-wrappers, custom crypto YOK):

| Adım | Faz 3 implementasyonu | Not |
|------|------------------------|-----|
| Key exchange | `crypto_kx_*_session_keys` (X25519 + BLAKE2b KDF) | ECDH+KDF → yönlü `rx`/`tx` anahtarları tek primitive'de |
| Rol belirleme | `identityPub` lexicographic karşılaştırma | deterministik; A.tx==B.rx, B.tx==A.rx |
| Ephemeral | oturum başına `crypto_kx_keypair` | forward secrecy |
| AEAD | `crypto_aead_xchacha20poly1305_ietf` | 24B **rastgele** nonce/mesaj |
| AD bağlama | `roomId\|epoch\|senderId\|ts` | alıcıda yeniden hesaplanır; tamper-evident |
| Replay | alıcıda görülen-nonce set'i | tekrar nonce → `DecryptError` |

> **Dürüst sapma:** Faz 3 MVP, §3'teki **per-message HKDF chain ratchet'i** uygulamaz; bunun yerine
> yönlü session anahtarı + mesaj-başına rastgele nonce kullanır (XChaCha 192-bit nonce → çakışma pratikte yok).
> Tam **Double Ratchet** (post-compromise security) V1'e ertelendi. `eph_pub` envelope alanı opsiyonel
> taşınır; oturum türetimi key_bundle'daki `ephPub`'tan yapılır.
> Test: `packages/client-crypto/test/client-crypto.test.ts` + `apps/gateway/test/e2ee.integration.test.ts`.

## 4.2 Resmi V1 wire profili & Flutter ↔ TS interop (Faz 6.5)

**Tek resmi V1 profili: `TG-WIRE-V1`** (`alg = x25519-xchacha20poly1305`). İki ayrı crypto profili
audit/karmaşıklık riski olduğundan V1'de **tek profil** zorunludur; `alg` dallanması yoktur.

| Alan | Karar |
|------|-------|
| Oturum KDF | `BLAKE2b-512( q ‖ clientEphPub ‖ serverEphPub )` → ilk 32B / son 32B yönlü `rx`/`tx` (libsodium `crypto_kx` ile birebir) |
| `q` | `X25519(selfEphSk, peerEphPub)` ham scalarmult (32B) |
| Rol | `identityPub` base64 (ORIGINAL) karşılaştırması: küçük = `client` |
| AEAD | XChaCha20-Poly1305-IETF, 24B nonce, 32B key |
| `ct` | `ciphertext ‖ mac(16)` (combined mode; ayrı mac alanı YOK) |
| Encoding | base64 **ORIGINAL** (base64url DEĞİL) |
| AD | `roomId\|epoch\|senderId\|ts`, alıcıda yeniden hesaplanır |

**Karar (Option A):** TS referansı (`packages/client-crypto`, libsodium) audited kanonik kabul edildi;
**Flutter buna hizalandı**. Flutter (`apps/mobile`, `package:cryptography`) eski **HKDF-SHA256** tek-anahtar
türetimini bırakıp aynı `crypto_kx` formülünü **standart X25519 + BLAKE2b-512** primitive'leriyle uygular.

**Kanıt (deterministik, iki tarafta da koşar):**
- Taşınabilir formül `X25519 + BLAKE2b-512` == libsodium `crypto_kx` (rx/tx/yön): `packages/client-crypto/test/interop.test.ts`.
- Flutter, TS ile **byte-byte aynı** envelope üretir ve TS fixture'ını açar: `apps/mobile/test/crypto_interop_test.dart`.
- Sabit test vektörleri: [CRYPTO_INTEROP_TEST_VECTORS.md](CRYPTO_INTEROP_TEST_VECTORS.md).

Detaylı rapor: [PHASE6_5_FLUTTER_TS_INTEROP_REPORT.md](PHASE6_5_FLUTTER_TS_INTEROP_REPORT.md).

## 5. Versiyonlama & migrasyon
- `v` alanı envelope sürümüdür. v1 = libsodium basit ratchet, v2 = Double Ratchet, v3 = MLS.
- Client'lar desteklemediği `v`'yi reddeder (downgrade attack'a karşı min-version enforcement).
- **Neden?** Kripto zamanla yükseltilir; format versiyonlama olmadan güvenli geçiş yapılamaz.

## 6. Anahtar doğrulama (MITM'e karşı)
- TLS pinning (transport).
- **Faz 3.5 (uygulandı):** safety number / key fingerprint — kullanıcılar QR veya 60 haneli kodla peer
  identity key'ini doğrular. Detay: [SAFETY_NUMBER_SPEC.md](SAFETY_NUMBER_SPEC.md).
  Impl: `packages/client-crypto/src/{fingerprint,safety-number,verify-payload,trust-store}.ts`.
  Domain separation: `tokengate-safety-v1`. Yalnız public key'den türetilir; private/shared girmez.
  Key değişimi `security_event{peer_identity_changed}` ile yüzeye çıkar (otomatik trust yok).
- **Neden?** Server key dağıtımını yaparsa, kötü server sahte key enjekte edebilir; out-of-band doğrulama bunu kapatır.

## 7. Mutlak kurallar
- Private key & shared secret **server'a asla gitmez**.
- Nonce asla tekrar kullanılmaz (XChaCha geniş nonce + random/counter).
- Anahtarlar kullanım sonrası bellekten temizlenir (best-effort; GC'li dillerde sınırlı — risk olarak yazılı).
- Custom primitive yok, kendi mod-of-operation yok, "kendi ECDH"in yok.

## 8. Riskler
- GC'li dillerde (Dart/JS) anahtarın bellekten kesin silinmesi garanti değil → residual risk, dokümante.
- Per-message ratchet implementasyon hatası ciddi → V1'de Signal lib'e geçiş bunu azaltır.
- Grup MLS karmaşıklığı → erken aşamada pairwise/sender keys ile sınırlı kalınır.
