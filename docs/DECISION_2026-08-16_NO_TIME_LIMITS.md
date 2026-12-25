# Karar — Süre tabanlı yaşam döngüsü kaldırıldı (2026-08-16)

> Durum: KABUL EDİLDİ. Kod bu dokümanı takip eder.
> Etkilenen invariant'lar: #3 (Zero-Trace persistence yok), #10 (state tek otorite = api).

## 1. Karar

Odalardan **süre** kavramı kaldırıldı. Erişimi sınırlayan tek kısıt **kişi sayısı** ve bu sayı
oda açılırken **elle girilir**.

| Eski | Yeni |
|------|------|
| `ttlSec` — oda süresi (10 dk / 30 dk / 1 saat / 3 saat) | YOK. Oda, son üye çıkana kadar yaşar. |
| `tokenTtlSec` — davet linki geçerliliği (5/15 dk / 1 saat) | YOK. Token, oda dolunca veya kapanınca ölür. |
| `maxMembers` — mod'a göre kırpılır (zero_trace 10, secure 100) | Elle girilir, alt sınır 2 (2026-08-31: üst sınır tekrar kondu, bkz. §6). |
| Süreli mesajlar (opsiyonel) | KORUNDU, varsayılan Kapalı. |

## 2. Neden bu tasarım

Süre bu mimaride yalnız bir kısıt değil, **temizliği tetikleyen mekanizmaydı**: `expiresAt`
dolunca `RoomExpirySweeper` odayı `expire()` ediyor, bu da `room_wipe` job'unu kuyruğa atıp
`tg:room-closed` yayınlıyordu. Süre kaldırılırken bu tetikleyici boş bırakılsaydı "oda kapanınca
veriler temizlenir" vaadi (invariant #3) çökerdi.

Bu yüzden yaşam döngüsü **zaman-tabanlıdan olay-tabanlıya** çevrildi. Temizlik artık şu
olaylarla tetiklenir:

1. Owner/moderator `end()` çağırır (mevcut yol, değişmedi)
2. **Son üye odadan çıkar** → oda kapanır → `room_wipe` kuyruğa girer (YENİ ana tetikleyici)

## 3. Yeni yaşam döngüsü

```
create(maxMembers)          → state=created, everOccupied=false
ilk katılım/bağlantı        → state=waiting/active, everOccupied=true
                              emptySince=null
son üye bağlantısı düşer    → emptySince=now
  ├─ grace içinde geri gelir → emptySince=null (oda yaşamaya devam)
  └─ grace boyunca boş kalır → closeEmpty() → ENDING → room_wipe → tg:room-closed
```

`leave()` (açık çıkış) `leftAt` yazar ve aktif üye kalmadıysa odayı **hemen** kapatır —
grace beklemez. Grace yalnız beklenmedik kopmalar (şebeke, uygulama arka plana atılması)
içindir.

### Grace period — bu bir "oda süresi" DEĞİLDİR

`EMPTY_ROOM_GRACE_SECONDS` (varsayılan 60 sn) bir ürün kısıtı değil, **yeniden bağlanma
toleransıdır**. Olmasaydı tek bir şebeke kesintisi odayı wipe ederdi. Kullanıcı arayüzünde
gösterilmez, geri sayım yoktur, odanın ömrünü sınırlamaz — oda içinde biri olduğu sürece
sonsuza kadar yaşar.

### Terk edilmiş oda temizliği (housekeeping)

Hiç kimsenin bağlanmadığı oda (`everOccupied=false`) hiçbir zaman "boşalmaz", dolayısıyla
yukarıdaki kural onu kapatmaz ve satır sonsuza kadar kalır. Bu bir ürün süresi değil,
**operasyonel çöp toplamadır**: `ABANDONED_ROOM_GC_SECONDS` (varsayılan 24 saat) sonra
kullanılmamış odalar kapatılır. Kullanıcıya süre olarak sunulmaz.

## 4. Token ömrü

`RoomToken.expiresAt` kaldırıldı. Token artık şu koşullarda geçersizdir:

- oda kapalı (`ending`/`wiped`/`expired`/`revoked`)
- oda dolu (aktif üye sayısı `maxMembers`'a ulaştı) → kapasiteye ulaşınca token'lar revoke edilir
- single-use token tüketilmiş (mevcut CAS mantığı korundu)
- owner elle revoke etti

Kapasite kontrolü zaten `approve()` içindeki Serializable transaction'da yapılıyordu; token
ölümü buna bağlandı. `TokenState.expired` enum değeri artık **yazılmaz** (geçmiş satırlar için
okunabilir kalır).

## 5. Oturum (JWT) ömrü — ayrı konu

JWT'nin `exp`'i güvenlik hijyeni gereği kalır; oda süresi değildir. Eskiden oda `expiresAt`'ine
bağlıydı, artık `MEMBER_SESSION_TTL_SECONDS` (varsayılan 30 gün) kullanılır. Üyelik iptali
JWT süresine değil, `revoked:member:{id}` denylist'ine ve `tg:room-closed` yayınına dayanır
(mevcut mekanizma, değişmedi).

## 6. Kapasite — mod'a göre kırpma kaldırıldı, sunucu tavanı geri kondu

`maxMembers` artık zorunlu ve elle girilir; moda göre kırpma (`zeroTraceMaxGroup`/
`secureMaxGroup`) kaldırıldı.

> **GÜNCELLEME (2026-08-31):** Bu bölüm ilk yazıldığında "üst sınır yok" deniyordu.
> O iddia artık DOĞRU DEĞİL: `ROOM_MAX_MEMBERS = 100` sunucu tavanı geri kondu
> (`apps/api/src/modules/rooms/dto/dto.ts`, `@Max(ROOM_MAX_MEMBERS)`), çünkü grup
> medyasında `expectedOpens` tavanı 100 olduğu için 101+ üyeli odada medya gönderimi
> sessizce 400 dönüyordu. Aşağıdaki "Açık risk" notu bu yüzden artık geçerli değil;
> 100'lük sunucu tavanı, o notun bahsettiği test edilmemiş bölgeye girmeyi zaten engelliyor.

**Tarihsel not (invariant #8 gereği kayda geçirilir, artık açık risk değil):** sender-keys grup
dağıtımı ve onay kuyruğu 100 kişiye kadar test edilmiştir. 100 üstü değerler o zaman test
edilmemiş bir bölgeydi; şimdi ise `ROOM_MAX_MEMBERS = 100` sunucu tavanı bu değerleri zaten
reddediyor (bkz. yukarıdaki güncelleme), dolayısıyla performans/anahtar dağıtım maliyeti sorusu
moot hale geldi. Ürün iddiasında "sınırsız kişi" denmez.

## 7. Invariant analizi

| # | Invariant | Etki |
|---|-----------|------|
| 1 | Plaintext server'a gitmez | Değişmedi |
| 2 | Private key cihazdan çıkmaz | Değişmedi |
| 3 | Zero-Trace'te persistence yok | **Korundu** — wipe tetikleyicisi süreden olaya taşındı, kaldırılmadı |
| 4 | Token düz saklanmaz | Değişmedi (HMAC+pepper aynı) |
| 5 | Loglarda içerik yok | Değişmedi |
| 6 | Push body içeriksiz | Değişmedi |
| 7 | Admin içerik göremez | Değişmedi |
| 8 | Ürün iddiası ≤ teknik gerçeklik | §6'daki kapasite riski kayda geçirildi |
| 9 | Custom crypto yok | Değişmedi |
| 10 | State tek otorite = api | **Korundu** — boşluk tespiti API sweeper'ında, gateway yalnız presence yazar |

## 8. Kod etkisi

**API**
- `prisma/schema.prisma`: `Room.expiresAt` düştü; `Room.emptySince`, `Room.everOccupied` eklendi.
  `RoomToken.expiresAt` düştü.
- `dto.ts`: `ttlSec`/`tokenTtlSec` düştü; `maxMembers` zorunlu (2026-08-31: `@Max(ROOM_MAX_MEMBERS=100)` geri kondu, bkz. §6).
- `token.service.ts`: TTL'siz issue/verify; `revokeAllForRoom()` eklendi.
- `room.service.ts`: `leave()` eklendi; kapasite dolunca token revoke; JWT exp config'ten.
- `room-expiry.sweeper.ts` → `room-lifecycle.sweeper.ts`: boş oda + terk edilmiş oda taraması.
- `redis.service.ts`: `countByPattern()` eklendi.

**Gateway** — değişiklik yok (presence zaten yazılıyor; sweeper okur).

**Worker** — `ttl_sweep` job tipi **medya** TTL'i için korunur (medya view-once/TTL bu karardan
etkilenmez).

**Mobile** — "SÜRELER" bölümünden oda süresi + davet linki süresi kaldırılır; süreli mesajlar
kalır. Kişi sayısı için elle sayısal giriş eklenir. Oda/token geri sayım chip'leri kaldırılır.
