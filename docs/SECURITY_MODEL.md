# SECURITY_MODEL.md

## 1. Temel ilke
**Server zero-knowledge'a yakın çalışır.** Server iletim, koordinasyon ve TTL'den sorumludur; içerik gizliliğinden değil. İçerik gizliliği **client-side E2EE** ile sağlanır.

## 2. Trust boundary

```
┌──────────── GÜVENİLEN (client cihaz) ────────────┐
│  - private key (asla çıkmaz)                      │
│  - shared secret / session key (asla çıkmaz)      │
│  - plaintext mesaj & medya                        │
│  - decrypt işlemleri                              │
└───────────────────────────────────────────────────┘
                    │  sadece ciphertext + metadata
                    ▼
┌──────────── YARI-GÜVENİLİR (server) ──────────────┐
│  görür:  room id, member id, public key,          │
│          token HASH, ciphertext (Secure modda),   │
│          timing/size metadata, security events    │
│  GÖRMEZ: private key, shared secret, plaintext,    │
│          düz token, medya içeriği                  │
└───────────────────────────────────────────────────┘
```

**Tehdit varsayımı:** Server "honest-but-curious" + olası ihlal (breach) altında değerlendirilir. Server diske düşen her şeyin bir gün sızabileceği varsayılır → bu yüzden Zero-Trace modda içerik diske *hiç* düşmez, Secure modda sadece ciphertext düşer.

## 3. Anahtar custody
- **Identity key pair (X25519):** client'ta üretilir, private kısım secure storage'da (iOS Keychain / Android Keystore) tutulur.
- **Public key** server'a kaydedilir (dağıtım için).
- **Session/ephemeral key:** her oda için client'ta üretilir; forward secrecy sağlar.
- **Shared secret:** ECDH ile her iki client'ta bağımsız hesaplanır; **server'a asla gitmez**.
- **Identity doğrulama (Faz 3.5):** safety number / fingerprint ile peer identity key out-of-band doğrulanır
  (MITM/R-06). Yalnız public key + domain'den türetilir; private/shared girmez. Key değişimi
  `security_event{peer_identity_changed}` ile uyarılır, otomatik trust yok. Detay: [SAFETY_NUMBER_SPEC.md](SAFETY_NUMBER_SPEC.md).
- Detay: CRYPTO_ENVELOPE_SPEC.

## 4. Server'ın görebildiği / göremediği (garanti matrisi)

| Veri | Server görür mü? | Not |
|------|------------------|-----|
| Mesaj plaintext | ❌ asla | E2EE |
| Mesaj ciphertext | Zero-Trace: ❌ (sadece relay, RAM) / Secure: ✅ saklar | |
| Medya içeriği | ❌ | client-side şifreli blob (Faz 4: XChaCha20-Poly1305; server yalnız opak blob + metadata) |
| Media key | ❌ asla | E2EE envelope içinde peer'a; server düz görmez |
| Private key | ❌ asla | client secure storage |
| Shared secret | ❌ asla | ECDH client-side |
| Düz token | ❌ | sadece hash saklanır |
| Public key | ✅ | dağıtım için |
| Room/member metadata | ✅ | id, rol, zaman |
| Mesaj zamanı/boyutu | ✅ (metadata) | gizlenemez; bkz. residual risk |
| Security event | ✅ | capture event vb. |
| IP / cihaz fingerprint | ✅ (sınırlı) | abuse/ratelimit için minimum |

> **Impl durumu (Faz 3 — test ile zorlanıyor):** Zero-Trace relay yolu için bu matris artık testlerle
> doğrulanıyor: gerçek client E2EE (`crypto_kx`+XChaCha20) → gateway yalnız opak `ct` taşır; plaintext/
> private key/shared secret server'da YOK (statik guard: `@tokengate/client-crypto` server runtime'ında
> import edilmez). Loglarda plaintext/`ct`/jwt/private key SIZMAZ — `apps/gateway/test/e2ee.integration.test.ts`.
>
> **Faz 6.5 — tek resmi wire profili (`TG-WIRE-V1`):** TS referansı ile **Flutter** istemcisi aynı tek profilde birleşti
> (X25519 + `crypto_kx`/BLAKE2b-512 + XChaCha20-Poly1305). İki ayrı crypto profili audit/karmaşıklık riski olduğundan V1'de
> tek profil zorunludur. Interop deterministik kanıtlandı (byte-byte aynı envelope + çapraz decrypt); no-secret log guard
> hem Flutter hem TS tarafında. Detay: [CRYPTO_ENVELOPE_SPEC.md §4.2](CRYPTO_ENVELOPE_SPEC.md), CRYPTO_INTEROP_TEST_VECTORS.md.
>
> **Faz 6.6 — gerçek transport contract smoke:** Flutter gerçek `http`/`web_socket_channel` ile in-process sunuculara
> wire JSON üzerinden bağlanır. Doğrulanan güvenlik kuralları: **TokenPlain yalnız `/rooms/join`** body'sinde (Gateway'e/
> başka endpoint'e gitmez); **JWT yalnız `Authorization` header'ında** (gövdede değil); request/response body **loglanmaz**;
> WS **auth-first** (auth_ok öncesi event yok, `auth_err`→kapanış); **Zero-Trace offline queue yok**. Detay:
> [PHASE6_6_FLUTTER_REAL_TRANSPORT_REPORT.md](PHASE6_6_FLUTTER_REAL_TRANSPORT_REPORT.md).
>
> **Faz 6.7 — görsel ekranlarda dürüst güvenlik durumu:** in-app ekranlar (join / lobby / chat / safety /
> view-once) bu modeli DÜRÜST yansıtır: token API-first ve saklanmaz; "Unverified/Verified secure session"
> ayrımı; view-once capture sınırı **"desteklenen cihazlarda engellenir veya karartılır"** (fiziksel kamera/
> root için %100 iddia YOK); **"hiçbir iz kalmaz" ifadesi kullanılmaz**. Görsel kabuk güvenlik çekirdeğini
> değiştirmez. Detay: [PHASE6_7_VISUALS_OBSIDIAN_REPORT.md](PHASE6_7_VISUALS_OBSIDIAN_REPORT.md).

## 5. İki güvenlik modu — güvenlik açısından

### Secure Room
- Server ciphertext saklayabilir (TTL'li).
- Offline mesaj teslimi mümkün.
- Kullanım kolaylığı yüksek.
- **Risk:** Breach durumunda ciphertext sızar; gelecekte kripto kırılırsa (harvest-now-decrypt-later) tehdit. Mitigasyon: forward secrecy + kısa TTL.

### Zero-Trace Room
- Server message DB **kullanmaz**; sadece WS memory relay.
- Her iki taraf online değilse mesaj teslim edilmez; offline queue yok.
- Local message DB yok.
- **En güçlü garanti:** içerik hiçbir kalıcı katmana düşmez.
- Capture guard **zorunlu**.

## 6. Loglama politikası (kritik)
Aşağıdakiler loglara **asla** yazılmaz:
- plaintext mesaj
- düz token / QR payload
- medya payload veya çözülmüş içerik
- private key / shared secret / session key
- push notification body (içerik)

> **ZERO-TRACE LOGLAMA (2026-08-22 — bu politikayı GEÇERSİZ KILAR):** artık **hiçbir log yazılmaz.**
> Yukarıdaki "izin verilen log" satırı tarihseldir; uygulanan politika değildir.
>
> **Neden değişti:** "içeriksiz structured event" yeterli sanılmıştı. Değildi — `room_id + member_id +
> timestamp` üçlüsü, içerik olmadan da **kim, ne zaman, kiminle, ne kadar** sosyal grafiğini tam olarak
> yeniden kurar. Üstelik retention yalnızca *belgede* kısaydı: `docker-compose.prod.yml` hiçbir log
> rotasyonu tanımlamıyordu, yani json-file sürücüsü satırları **süresiz** diskte tutuyordu.
>
> **Kapatılan dört kanal** (regresyon kapısı: `apps/worker/test/zero-trace-logging.test.ts`):
> | Kanal | Önce | Sonra |
> |---|---|---|
> | Gateway logger | `auth_ok`/`msg_relay`/`call_signal`/`disconnect` + roomId/memberId | no-op (`apps/gateway/src/main.ts`) |
> | Worker logger | oda/medya silme zaman çizelgesi | no-op (`apps/worker/src/main.ts`) |
> | coturn | `log-file=stdout` → her allocation'da istemci IP:port | `no-stdout-log` + `/dev/null` |
> | Caddy | varsayılan logger, TLS/bağlantı hataları IP ile | `log { output discard }` |
> | Docker | `json-file`, rotasyonsuz, süresiz | `logging.driver: "none"` (10/10 servis) |
>
> **Bedeli (bilinçli):** `docker compose logs` boş döner; bir servis çökerse nedeni görülmez.
> Teşhis için geçici olarak tek servis json-file ile çalıştırılır, sonra geri alınır.

> **Media authorization (Faz 4.5):** `open`/`delete` member JWT'sindeki `roomId` ile doğrulanır →
> cross-room/cross-member erişim FAIL (testli). Storage object key OPAK (`blob/<rastgele-token>`) → enumeration yok.
> `security_event`/`media_*` event'leri **içeriksiz** kalır: yalnız `kind`/`mediaId`/`from`/timestamp; media key,
> blob içeriği, plaintext, token, JWT, ct TAŞIMAZ (testli).

## 7. Push notification
- Bildirim gövdesinde mesaj içeriği **olmaz**. Sadece "yeni mesaj var / odaya davet" gibi içeriksiz tetik.
- **Neden?** Push, Apple/Google sunucularından ve kilit ekranından geçer; içerik koymak E2EE'yi delip geçer.

## 8. Admin yetki sınırı
- Admin paneli **içerik göremez** (mimari olarak: içerik hiç düz halde server'da yok).
- Admin sadece: servis sağlığı, anonim/aggregate metrik, oda sayısı, hata oranları görür.
- Ayrı auth + MFA + IP allowlist + tam audit log.
- **Faz 5:** admin verisi içeriksiz `HealthSnapshot` (sayaç/durum); deletion worker log/DB'ye yalnız job meta +
  hata KODU yazar — plaintext/token/JWT/mediaKey/blob/ct YOK (test ile doğrulandı).
- **Faz 5.5:** production adapter'lar (Prisma/ioredis/MinIO) yalnız içeriksiz metadata taşır; `PrismaTokenRepo`
  düz token DÖNMEZ (yalnız hash); `S3StorageOps` object key/secret loglamaz; redis SCAN (KEYS değil). Adapter testli.
- **Faz 6 (Flutter MVP):** client tarafı invariantları kabukta korunur ve `flutter test` ile doğrulanır — private key
  cihazda, shared secret cihazda, plaintext/tokenPlain server'a gitmez, local message DB yok, no-secret log guard.

## 9. Güvenlik iddiası ↔ gerçeklik eşlemesi
| İddia | Gerçek karşılığı |
|-------|------------------|
| "Uçtan uca şifreli" | ✅ X25519+XChaCha20-Poly1305 (libsodium), server plaintext görmez — **Faz 3'te uygulandı + test edildi** |
| "Sohbet bitince temizlenir" | ✅ *uygulamanın kontrol ettiği* server+cihaz verisi; OS/backup/forensic dışı |
| "Sunucuda oda geçmişi tutulmaz" | ✅ oda kapanınca `Room` satırı **fiziksel silinir** (cascade: üye/token/medya/olay) + öksüz `Identity` temizlenir — 2026-08-22, `RoomRepo.purge` |
| "Sunucu log tutmaz" | ✅ uygulama/docker/coturn/Caddy log kanallarının **hepsi kapalı** — 2026-08-22 (§6) |
| "Screenshot engellenir" | ⚠️ desteklenen cihazlarda; fiziksel kamera/root hariç |
| "Hiçbir iz kalmaz" | ❌ HÂLÂ KURULMAZ — log ve DB satırları silinse de kontrolümüz dışındaki katmanlar kalır: Postgres silinen satırı `VACUUM`'a kadar heap/WAL'de tutar, dosya sistemi bloğu üzerine yazılana dek diskte durur, hosting sağlayıcısının hipervizör/ağ kayıtları bizde değildir |
| "Sesli/görüntülü çağrı uçtan uca şifreli" | ✅ WebRTC DTLS-SRTP P2P; server/gateway/TURN medya içeriği görmez (§10) |
| "Çağrı aktif MITM'e karşı korumalı" | ✅ **2026-08-24'ten beri** — SDP imzalı, alıcıda fail-closed doğrulanır (CONTRACT-SDP-AUTH, §10) |
| "Çağrı kaydedilemez" | ❌ KURULMAZ — karşı peer/ikinci cihaz canlı çağrıyı kaydedebilir (R-24) |
| "Grup sesli/görüntülü çalışır" | ✅ 2026-08-24'ten beri — mesh (SFU YOK, sunucu medyayı göremez); sesli en fazla 6, görüntülü 4 kişi |

## 10. Sesli/Görüntülü çağrı (V2 A/V katmanı — additive, 1:1)

> Tam sözleşme + state machine + tehdit modeli: [VOICE_VIDEO_SPEC.md](VOICE_VIDEO_SPEC.md).
> Bu bölüm güvenlik modelinin çağrıya uzanan özeti. Mevcut metin/medya invariantlarını değiştirmez.

**E2EE medya:** 1:1 sesli/görüntülü çağrı **WebRTC DTLS-SRTP** ile iki cihaz arasında peer-to-peer
uçtan uca şifrelidir. DTLS-SRTP anahtarları cihazda türetilir, **server'a asla gitmez** (Invariant #1, #2);
medya içeriği yalnız iki client'ta açıktır (custom crypto yok, Invariant #9 — standart WebRTC).

**Gateway / TURN'ün gördüğü metadata (dürüst sınır):**

| Katman | Görür | Görmez |
|--------|-------|--------|
| Gateway (sinyal relay) | çağrının **varlığı** + zamanı, `media` türü (ses/video), SDP/ICE metni (opak taşınır) | ses/görüntü içeriği, DTLS-SRTP anahtarı |
| coturn TURN (zorunlu relay) | her iki ucun **IP'si**, SRTP paket zamanı/hacmi | SRTP içeriği (çözemez), plaintext medya |
| Karşı peer | ses/görüntünün tamamı (meşru alıcı) | — → **kaydedebilir (R-24, engellenemez)** |

- **Peer IP gizli:** `iceTransportPolicy:'relay'` ZORUNLU → peer'lar birbirinin gerçek IP'sini görmez
  (yalnız TURN relay adresi). TURN'ün kendisi uçların IP'sini görür (relay doğası, kaçınılmaz).
- **Efemerallik:** SDP/ICE/medya hiçbir kalıcı katmana yazılmaz, kuyruğa alınmaz (Invariant #3).
- **Loglama:** `sdp`/`candidate`/medya/DTLS-SRTP anahtarı/`TURN_STATIC_SECRET`/türetilmiş TURN
  `credential`/JWT loglara **ASLA** yazılmaz (Invariant #5). Gateway `sdp`/`candidate`'ı inspect/parse etmez.
- **TURN kimlik bilgisi:** API'den efemeral (HMAC-SHA1, TTL 300 sn, `memberId`-bağlı); secret loglanmaz.
  Config yoksa endpoint `turn_not_configured` (501) → client çağrıyı sessizce devre dışı bırakır.
- **CONTRACT-SDP-AUTH (2026-08-24 — kapandı):** SDP artık **imzalıdır**. Teklif/yanıt, gönderenin
  uzun-ömürlü Ed25519 `identitySignSec`'iyle imzalanır; alıcı, `TrustStore`'daki `identitySignPub` ile
  doğrular — **metin yolundaki `ephPubSig` ile AYNI güven kökü**. İmzalanan yük alan-ayrımlıdır:
  `sablekeep-sdp-auth-v1 | roomId | from | to | offer\|answer | sdp`. Gateway imzayı **üretemez**
  (özel anahtar cihazdan çıkmaz); `a=fingerprint` satırını değiştirirse imza tutmaz ve çağrı **düşer**.
  **Fail-closed, geriye uyum YOK:** imzasız/geçersiz offer-answer `setRemoteDescription`'a hiç ulaşmaz.
  Kullanıcıya ayrı uyarı gösterilir ("güvenlik doğrulamasından geçemedi") — sıradan bağlantı hatasıyla
  KARIŞTIRILMAZ. Kanıt: `apps/mobile/test/sdp_auth_test.dart` (12 saldırı varyantı) +
  `apps/mobile/test/call_controller_test.dart` (uçtan uca MITM) + `apps/gateway/test/signaling.relay.test.ts`.
- **Eski residual (tarihsel):** 2026-08-24 öncesi SDP imzasızdı ve kötü niyetli gateway DTLS
  `a=fingerprint`'i swap ederek MITM yapabilirdi. O tarihe kadar "çağrı MITM-proof" iddiası kurulmuyordu.
- **Dürüstlük:** ses=biyometrik, video=yüz; canlı çağrı karşı tarafça kaydedilebilir (R-24). UI kalıcı
  "**bu çağrı karşı tarafça kaydedilebilir**" şeridi + AUP/consent gösterir. **Grup A/V UYGULANMADI** (gelecek).
