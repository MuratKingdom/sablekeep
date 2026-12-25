# CRYPTO INTEROP TEST VECTORS — TG-WIRE-V1

> Bu doküman **Flutter** (`apps/mobile`, `package:cryptography`) ile **TypeScript referans**
> (`packages/client-crypto`, libsodium) istemcilerinin **birebir wire uyumluluğunu** kanıtlayan
> deterministik test fixture'larını içerir.
>
> İki taraf da bu vektörleri tüketir:
> - TS: `packages/client-crypto/test/interop.test.ts`
> - Flutter: `apps/mobile/test/crypto_interop_test.dart`

---

## ⚠️ TEST-ONLY — GERÇEK SECRET DEĞİLDİR

- Aşağıdaki **tüm private key'ler** yalnızca **deterministik test** içindir.
- Sabit, herkese açık seed'lerden (`seed(n) = (n*37 + i*11) & 0xff`) türetilmişlerdir.
- **ASLA** gerçek kullanıcı anahtarı olarak kullanılmaz, prod log/DB/telemetriye taşınmaz.
- Gerçek istemci anahtarları cihazda CSPRNG ile üretilir ve cihazdan **çıkmaz**.
- `*_TEST_ONLY` son eki, materyalin fixture olduğunu açıkça işaretler.

---

## 1. Resmi V1 Wire Crypto Profile

| Alan | Karar |
|------|-------|
| Profil adı | `TG-WIRE-V1` (CONTRACT-C3 + CONTRACT-ENVELOPE-AAD ile sertleştirilmiş) |
| `alg` etiketi | `x25519-xchacha20poly1305` |
| Anahtar değişimi | X25519 (RFC 7748) — ephemeral ECDH |
| **Kimlik imza anahtarı** | **Ed25519 (libsodium `crypto_sign`)** — uzun-ömürlü `identitySignPub`/`identitySignSec` |
| Oturum KDF | **libsodium `crypto_kx`** = `BLAKE2b-512( q ‖ clientEphPub ‖ serverEphPub )`, ilk 32B / son 32B yönlü `rx`/`tx` |
| `q` | `X25519(selfEphSk, peerEphPub)` ham scalarmult çıktısı (32B) |
| Rol belirleme | `identityPub` (X25519) base64 (ORIGINAL) karşılaştırması: küçük olan = `client` |
| **Ephemeral kimlik doğrulama** | `ephPubSig = crypto_sign_detached( rawBytes(ephPub), identitySignSec )`; alıcı `derive` ÖNCESİ `crypto_sign_verify_detached(ephPubSig, rawBytes(ephPub), identitySignPub)` — düşerse `CryptoError('unauthenticated peer ephemeral key')` |
| **Degenerate secret reddi** | `derive`, all-zero/low-order shared secret'i sabit-zamanlı reddeder (`CryptoError`) — libsodium scalarmult zaten low-order noktada throw eder |
| AEAD | XChaCha20-Poly1305-IETF |
| Nonce | 24 byte (XChaCha NPUB), her mesajda benzersiz CSPRNG |
| Key uzunluğu | 32 byte (rx/tx) |
| `ct` düzeni | `ciphertext ‖ mac(16)` (libsodium combined mode ile birebir) |
| `mac` | Poly1305, 16 byte, `ct` sonuna gömülü (ayrı alan YOK) |
| **AD türetimi** | **`v \| alg \| roomId \| epoch \| senderId \| ts`** (UTF-8), alıcıda envelope metadata'sından **yeniden hesaplanır**. `v`/`alg` AD'ye bağlıdır → downgrade AEAD ile yakalanır |
| **AD downgrade enforce** | `open`: `env.v < ENVELOPE_VERSION` → reddet; `env.alg !== CIPHER_ALG` → reddet (decrypt ÖNCESİ) |
| **Safety number kökü** | İki tarafın **Ed25519 `identitySignPub`** değerleri (sıralı) — X25519 `identityPub` DEĞİL (ephemeral substitution'ı kapılayan anahtarı out-of-band doğrular) |
| Encoding | base64 **ORIGINAL** (standart alfabe, `+`/`/`, padding `=` dahil) — base64url DEĞİL |
| Replay guard | görülen `nonce` set'i (LRU-SINIRLI, epoch-bağlı); tekrar/eski-epoch = `DecryptError` |

> **NOT (HKDF kaldırıldı):** Flutter eski profilde `HKDF-SHA256(info='tokengate-e2ee-v1')`
> ile **tek yönsüz** anahtar türetiyordu. TS referansı ise `crypto_kx` (BLAKE2b, yönlü)
> kullanıyordu — iki profil **wire-uyumsuz**du. V1 için tek resmi profil olarak
> **TS `crypto_kx` profili** seçildi; Flutter buna hizalandı. Detay: `PHASE6_5_FLUTTER_TS_INTEROP_REPORT.md`.

> **NOT (CONTRACT-C3 — MITM kapatma):** Relay güvenilmez kabul edildiğinden ephemeral anahtar
> değişimi artık uzun-ömürlü **Ed25519 identity signing key** ile imzalanır. `key_bundle` /
> `peer_key_bundle` event'leri `identitySignPub` + `ephPubSig` taşır; `Session.derive` bunları
> doğrulamadan oturum anahtarı türetmez. Relay `ephPub`'ı değiştirirse imza tutmaz → **fail-closed**.
> Safety number imza anahtarı üzerinden hesaplandığından, MITM denemesinde kod **değişir** (sahte
> "verified" olmaz). İki taraf da (TS + Flutter) bu adımı **birebir** uygular.

> **NOT (CONTRACT-ENVELOPE-AAD):** AD'ye `v` ve `alg` eklendi → sürüm/şifre downgrade'i AEAD ile
> bağlandı; `open` ayrıca min-version/alg'i decrypt ÖNCESİ zorlar. Bu yüzden bu revizyonda `ct`/`ad`
> vektörleri **yeniden üretildi** (Bölüm 4).

---

## 2. crypto_kx Eşdeğerlik Kanıtı (taşınabilir formül)

Flutter, libsodium'a bağımlı olmadan `package:cryptography`'nin **standart** X25519 + BLAKE2b-512
primitive'leriyle aşağıdaki formülü uygular:

```
q              = X25519(selfEphSk, peerEphPub)               # 32B ham scalarmult
keys64         = BLAKE2b-512( q ‖ clientEphPub ‖ serverEphPub )   # unkeyed, salt/personal yok
client: rx=keys64[0:32], tx=keys64[32:64]
server: rx=keys64[32:64], tx=keys64[0:32]
encrypt → tx ile, decrypt → rx ile
```

`packages/client-crypto/test/interop.test.ts` içindeki kanıt bu formülün
libsodium `crypto_kx_{client,server}_session_keys` çıktısıyla **byte-byte aynı** olduğunu
doğrular (`rx`, `tx` ve yön: `A.tx == B.rx`, `B.tx == A.rx`).

---

## 3. Fixtures (TEST-ONLY)

### Identity keypairs — X25519 (uzun-ömürlü; kx rol belirler)

| Taraf | publicKey (base64) | privateKey (TEST-ONLY) |
|-------|--------------------|------------------------|
| A | `CtzXZktRIuPV1jxYViYfDHpfZPzCNHoh0BE6vauO2UA=` | `Aj6w7mnsa8JtiDbN89XVrdENU1wCfZmIz49stB1fI6M=` |
| B | `3qvioHwN+tPj9Ob6OCTBAp98Q0RMXxa8ZPQcgtSjfnY=` | `b1guM2Zxia2MWOYhULDEFfMsHB/PUm7uGSZAgAECF1I=` |

> `identityPub_B` (`3qv...`) < `identityPub_A` (`Ctz...`) ⇒ **B = client, A = server**.
> Yön kanıtı: gönderen A (`server`) `tx` ile şifreler; alıcı B (`client`) `rx` ile çözer ve `rx_B == tx_A`.

### Identity SIGNING keypairs — Ed25519 (uzun-ömürlü; CONTRACT-C3, safety number kökü)

> `crypto_sign_seed_keypair(seed(n))` ile deterministik; `seed(n,i) = (n*37 + i*11) & 0xff`. A: n=10, B: n=11.

| Taraf | identitySignPub (base64) | identitySignSec (TEST-ONLY, 64B) |
|-------|--------------------------|----------------------------------|
| A | `JUaFkQN5QN0Q32K2p7PgLnIzo6kSX6cGa/wwFMK7jAw=` | `cn2Ik56ptL/K1eDr9gEMFyItOENOWWRveoWQm6axvMclRoWRA3lA3RDfYrans+AucjOjqRJfpwZr/DAUwruMDA==` |
| B | `T0oFvk9hcKms9iNvfR/jSzxl40Obct32O+8aivLm3eE=` | `l6KtuMPO2eTv+gUQGyYxPEdSXWhzfomUn6q1wMvW4exPSgW+T2Fwqaz2I299H+NLPGXjQ5ty3fY77xqK8ubd4Q==` |

### Ephemeral keypairs — X25519 (oturuma özel; KDF + scalarmult girdisi)

| Taraf | publicKey (base64) | privateKey (TEST-ONLY) |
|-------|--------------------|------------------------|
| A | `Ptq7A42FE01qIPkkrKQaAqDXr/UDNj+HNWr5RDTXRnA=` | `ZZeiqngL69LnkD02uddrrTHf3HVUtI73pPL6L5t7jS0=` |
| B | `oJv4n4UGHu8+fjzWVGmShAuUHUOnYeYcabr6RD025gg=` | `zaRhb4s4QMKEOOvu+PNgklMUc5HaWCwIgfRzXrN3MJE=` |

### Ephemeral signatures — `ephPubSig = crypto_sign_detached( rawBytes(ephPub), identitySignSec )`

> Ed25519 imzası deterministiktir (RFC 8032) → iki taraf da aynı ephemeral + imza anahtarı için **aynı** imzayı üretir.
> İmzalanan: `ephPub`'ın **HAM decode edilmiş** baytları (base64 string DEĞİL).

| Taraf | ephPubSig (base64, 64B detached) |
|-------|----------------------------------|
| A | `XIm6czIHGvvSyB4rxqGF42tL4a1nCVcORLE90uJpBz9eg1hJVcOxvxDjYbakH7kbd1FF46cH8ThUiQK9y0f1Dw==` |
| B | `vI/Bw7uBHPrycIz8d0R6fuwSdKwihKZJeYilA3I+a8aPW0YiBDpnCnyQ+H25mnLJf0NUPM6hwuo8kB1eofvFAw==` |

### İmzalı key bundle (peer'a taşınan PUBLIC veri; private/secret İÇERMEZ)

```json
// B'nin bundle'ı (A tarafça derive öncesi doğrulanır)
{
  "identityPub":     "3qvioHwN+tPj9Ob6OCTBAp98Q0RMXxa8ZPQcgtSjfnY=",
  "identitySignPub": "T0oFvk9hcKms9iNvfR/jSzxl40Obct32O+8aivLm3eE=",
  "ephPub":          "oJv4n4UGHu8+fjzWVGmShAuUHUOnYeYcabr6RD025gg=",
  "ephPubSig":       "vI/Bw7uBHPrycIz8d0R6fuwSdKwihKZJeYilA3I+a8aPW0YiBDpnCnyQ+H25mnLJf0NUPM6hwuo8kB1eofvFAw=="
}
```

### Mesaj parametreleri

| Alan | Değer |
|------|-------|
| roomId | `room-interop-1` |
| epoch | `1` |
| senderId | `A` |
| ts | `1700000000000` |
| plaintext | `merhaba` |
| nonce (base64) | `AwoRGB8mLTQ7QklQV15lbHN6gYiPlp2k` |
| ad plaintext | `1\|x25519-xchacha20poly1305\|room-interop-1\|1\|A\|1700000000000` |
| ad (base64) | `MXx4MjU1MTkteGNoYWNoYTIwcG9seTEzMDV8cm9vbS1pbnRlcm9wLTF8MXxBfDE3MDAwMDAwMDAwMDA=` |

> **AD (CONTRACT-ENVELOPE-AAD):** `v` ve `alg` artık AD'nin ilk iki alanıdır → downgrade koruması.
> nonce sabittir **yalnız bu deterministik vektör için**; üretimde nonce her mesajda CSPRNG'dir.

### Safety number — Ed25519 `identitySignPub` üzerinden (sıralı, roomId=`room-interop-1`)

```
29870 33458 43900 98816 82243 24551 96259 52617 44314 87631 33321 45849
```

> `createSafetyNumber(identitySignPub_A, identitySignPub_B, 'room-interop-1')` — rol-bağımsız, iki tarafta AYNI.
> **X25519 `identityPub` ile hesaplanırsa FARKLI çıkar** (relay ephemeral substitution'ı gizleyemez).

---

## 4. Beklenen Envelope (A → B, sabit nonce ile, YENİ AAD)

```json
{
  "v": 1,
  "roomId": "room-interop-1",
  "senderId": "A",
  "epoch": 1,
  "alg": "x25519-xchacha20poly1305",
  "ephPub": "Ptq7A42FE01qIPkkrKQaAqDXr/UDNj+HNWr5RDTXRnA=",
  "nonce": "AwoRGB8mLTQ7QklQV15lbHN6gYiPlp2k",
  "ct": "3+KP2wJHvGG8qQgF2uxrPnbzxJHBPCs=",
  "ad": "MXx4MjU1MTkteGNoYWNoYTIwcG9seTEzMDV8cm9vbS1pbnRlcm9wLTF8MXxBfDE3MDAwMDAwMDAwMDA=",
  "ts": 1700000000000
}
```

> **DEĞİŞTİ (CONTRACT-ENVELOPE-AAD):** `ct` ve `ad`, AD'ye `v\|alg` eklendiği için önceki revizyondan
> farklıdır (eski `ct=3+KP2wJHvPrM/0hCf8IbwoJAEWaIqvM=`). İki client de bu YENİ değeri üretmeli/açmalı.
> Not: A tarafça `derive(selfA, bundleB)` yapılmadan önce `bundleB.ephPubSig` **doğrulanır**; B tarafça
> `derive(selfB, bundleA)` yapılmadan önce `bundleA.ephPubSig` doğrulanır.

### Beklenen decrypt sonucu

```
merhaba
```

---

## 5. Negatif vektörler (her iki tarafta da FAIL / fail-closed beklenir)

| Senaryo | Mutasyon | Beklenen |
|---------|----------|----------|
| Yanlış AD | `senderId` → `EVE` (AD yeniden hesaplanır, uyuşmaz) | `DecryptError` |
| Tamper `ct` | `ct`'nin son byte'ı (mac) bozulur | `DecryptError` |
| Replay | aynı nonce ikinci kez `open` | `DecryptError` |
| Eski-epoch replay | `epoch` daha yeni bir epoch görüldükten sonra eski epoch envelope | `DecryptError` (stale epoch) |
| **Sürüm downgrade** | `env.v` → `0` (`< ENVELOPE_VERSION`) | `DecryptError` (version too old) |
| **Alg downgrade** | `env.alg` → farklı şifre etiketi | `DecryptError` (unsupported cipher alg) |
| **NEG-1 Relay MITM ephemeral** | `bundle.ephPub` → saldırgan ephemeral, `identitySignPub`/`ephPubSig` A/B'ninki kalır | `CryptoError('unauthenticated peer ephemeral key')` |
| **NEG-2 Low-order ephPub** | `bundle.ephPub` → 32 sıfır byte, saldırgan Ed25519 anahtarıyla İMZALI (imza doğrulanır) | `CryptoError` (degenerate/low-order shared secret reddi) |

### NEG-1 fixture — Relay MITM ephemeral substitution

Relay, B'nin bundle'ında yalnız `ephPub`'ı kendi ephemeral'ıyla değiştirir; `identitySignPub` ve `ephPubSig`
(B'nin GERÇEK ephemeral'ı üzerinde) korunur. `crypto_sign_verify_detached(ephPubSig_B, rawBytes(ephEve), identitySignPub_B)`
→ **false** → `derive` fail-closed.

| Alan | Değer (TEST-ONLY) |
|------|-------------------|
| ephEve.pub (X25519) | `f3VSywbNGGB2fUPYDzvsHuLhOpDqPzbCEbpWXwMwMhQ=` |
| ephEve.sec | `NZqn/xneT2/nevxleegSQhFw1iN5t6xYHDRZR9AubfY=` |
| Sahte bundle | `{ identityPub: A, identitySignPub: signPub_A, ephPub: ephEve.pub, ephPubSig: ephPubSig_A }` |
| Beklenen | `CryptoError('unauthenticated peer ephemeral key')` (imza uyuşmaz) |

### NEG-2 fixture — Low-order ephPub (imza geçerli, DH degenerate)

Saldırgan, 32 sıfır-byte "ephPub"u **kendi** Ed25519 anahtarıyla imzalar → imza DOĞRULANIR, ama X25519
scalarmult low-order noktada all-zero/degenerate olur → `derive` fail-closed (libsodium scalarmult zaten
throw eder; ek olarak rx/tx sabit-zamanlı sıfır-kontrolü yapılır).

| Alan | Değer (TEST-ONLY) |
|------|-------------------|
| signEve.pub (Ed25519) | `CD7qtj4iV8HuomBx9h8+I+jVlUwR+a8GJ0+x2+m2kLQ=` |
| signEve.sec | `vMfS3ejz/gkUHyo1QEtWYWx3go2Yo665xM/a5fD7BhEIPuq2PiJXwe6iYHH2Hz4j6NWVTBH5rwYnT7Hb6baQtA==` |
| ephPub (low-order) | `AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=` (32 sıfır byte) |
| ephPubSig | `O3/a2wVOSOd43zzFRmC07FD+1iSDTnntiJoZxaGxdxvQTL02zZ6KNfCPTlsrwOzZ3XfLfgaffDleG0CVH/H5DA==` |
| Sahte bundle | `{ identityPub: A, identitySignPub: signPub_Eve, ephPub: zero32, ephPubSig: eveSigOverZero }` |
| Beklenen | `CryptoError` (imza geçse de degenerate shared secret reddi) |

---

## 6. Üretim notu (regen)

Vektörler `packages/client-crypto` bağımlılıklarıyla (libsodium) sabit seed'lerden üretildi.
Profil/format değişirse vektörler yeniden üretilip bu doküman + iki test güncellenmelidir.
Üretim mantığı `interop.test.ts` içinde de bulunur (kanıt + deterministik seal aynı çıktıyı verir).

**Bu revizyon (CONTRACT-C3 + CONTRACT-ENVELOPE-AAD) için yeniden üretilenler:**
- Ed25519 `identitySignPub`/`identitySignSec` fixture'ları — `crypto_sign_seed_keypair(seed(n))`, A=n10 / B=n11 /
  saldırgan(signEve)=n12. Ed25519 imzası deterministik → `ephPubSig` fixture'ları `buildSignedKeyBundle`
  tarafından birebir yeniden üretilir (`interop.test.ts` "0. imzalı bundle DETERMİNİSTİK" testi bunu doğrular).
- Envelope `ct`/`ad` — AD'ye `v|alg` prefix'i eklendiğinden yeniden üretildi (eski `ct` artık geçersiz).
- NEG-1 relay MITM ephemeral (`crypto_kx_seed_keypair(seed(20))`) ve NEG-2 low-order (32 sıfır byte, signEve imzalı).

> **Flutter tarafı (apps/mobile — başka ajan):** Aynı `identitySignPub`/`ephPubSig`/AD/`ct` değerlerini
> üretmeli/doğrulamalı ve NEG-1/NEG-2'de fail-closed olmalı. `@tokengate/shared` `keyBundleEventSchema` +
> `peer_key_bundle` ServerEvent'ine `identitySignPub` + `ephPubSig` alanlarının eklenmesi bu sözleşmenin
> wire tarafıdır (shared paketi — başka ajan sahipliğinde).
