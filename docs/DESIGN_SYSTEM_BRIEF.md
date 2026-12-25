# DESIGN_SYSTEM_BRIEF.md

> **Impl durumu (Faz 6):** Flutter MVP kabuğu Material 3 ile temel güvenlik sinyallerini uyguladı —
> trust banner (Unverified/Verified secure session, renk kodlu), peer-identity-changed bloklayıcı sheet,
> view-once black overlay, wipe summary (dürüstlük notuyla). Tam polish V1; MVP kabuk düzeyinde.
> `apps/mobile/lib/features/...`
>
> **Güncelleme (Faz 6.7):** dark-first premium görsel kabuk somutlaştı (`visual_kit.dart` + 5 ekran +
> dev gallery); gerçek screenshot çıktıları üretildi. Bkz. §8.

## 1. Tasarım ilkesi
"Güven, gösterişle değil **netlik ve dürüstlükle** kazanılır." UI, ne koruduğunu ve neyi koruyamadığını açıkça gösterir.

## 2. Ton & marka
- Sakin, profesyonel, "kurumsal güvenlik" hissi (B2B: avukat/müteahhit/şirket).
- Dark-first (gizlilik algısı + OLED'de capture overlay tutarlılığı).
- Abartılı "hacker/casus" estetiğinden kaçın → ciddiyeti zedeler, yanlış vaat çağrıştırır.

## 3. Güvenlik durum sinyalleri (kritik bileşenler)
| Durum | Görsel |
|-------|--------|
| Zero-Trace oda | belirgin "Zero-Trace" rozeti + "geçmiş saklanmaz" notu |
| Secure oda | "Secure" rozeti + "şifreli, süreli saklanır" notu |
| E2EE aktif | kilit + doğrulanmış key fingerprint göstergesi |
| Capture algılandı | tam ekran **siyah overlay** + uyarı |
| Oda kapanıyor/kapandı | "veriler temizlendi" onay ekranı |
| Web client | "bu platformda capture koruması yok" uyarı şeridi |

## 4. Dürüstlük UI'ı (zorunlu)
- Oda kurarken kullanıcıya **net sınır metni**: "Desteklenen cihazlarda screenshot/kayıt engellenir/kararır. Fiziksel kamera ve root cihazlar engellenemez."
- "Hiçbir iz kalmaz" gibi ifade **UI'da yasak**.

## 5. Tasarım token'ları (taslak)
- Renk: nötr koyu zemin, tek vurgu (güven mavisi/yeşili), tehlike (kırmızı: capture/kick).
- Tipografi: yüksek okunur, sistem fontu (gizli font yükleme metadata'sı yok).
- Komponentler: RoomBadge, SecurityBanner, CaptureOverlay, KeyFingerprintCard, WaitingLobby, ViewOnceViewer.

## 6. Erişilebilirlik
- Capture overlay renge bağlı kalmaz (ikon + metin).
- Kritik uyarılar screen-reader uyumlu.

## 7. Riskler
- Aşırı teknik UI → niş B2B kullanıcıyı korkutur; denge: güven sinyali görünür, jargon gizli.
- Yanlış güven hissi (UI çok "kusursuz" görünürse) → dürüstlük metinleri bunu dengeler.

## 8. Uygulanmış görsel kabuk (Faz 6.7 → 6.8 premium)
Tasarım dili `apps/mobile/lib/features/dev/visual_kit.dart` içinde somutlaştı (dark-first, premium,
sakin/kurumsal — Signal sadeliği + Proton güveni + Linear/Arc spacing + iOS kart derinliği; cyberpunk YOK).

**Faz 6.8 rafine token'ları:**
- **Yüzeyler (graphite, düz siyah değil):** `bg #0D1014`, `surface #161A20`, `surfaceAlt #1E242C`,
  `elevated #222932`, ince kenar `#242B34` (düşük kontrast), yumuşak gölge (iOS derinlik).
- **Metin (WCAG-dostu):** `textPrimary #EDF1F6`, `textSecondary #B3BECB`, `textMuted #7C8896`.
- **Anlamsal renkler (yumuşatıldı):** trust `#4C8DFF`, ok `#3DBE82`, warn `#E0A85A`, danger `#D26B72`.
  Mavi buton üstü **beyaz okunur metin** (koyu/mor değil).
- **Tipografi ölçeği:** display 30 / title 18 / body 14.5 / caption 12.5; sadece kritik alanlar bold;
  **monospace yalnız token & safety number & document id**.
- **Spacing:** 8/12/16/20/24; CTA'lar alta yakın, içerik üst yarıda yığılmaz.
- **Bileşenler:** `TgCard` (gölgeli), `TgIconBox` (tutarlı ikon dili), `TgChip`, `TgBanner`,
  `TgHonestyNote` (dürüstlük çizgisi zorunlu), `TgSectionLabel`, `TgPrimaryButton`. İkon dili: Material **rounded**.
- 5 ekran + dashboard gallery; gerçek screenshot (raw + device-frame): `docs/screenshots/phase6_8_polish/`.
- Dürüstlük metni her ekranda korunur; "%100" / "hiçbir iz kalmaz" kullanılmadı.
- Detay: [PHASE6_8_PREMIUM_VISUAL_POLISH_REPORT.md](PHASE6_8_PREMIUM_VISUAL_POLISH_REPORT.md)
  (önceki: [PHASE6_7_VISUALS_OBSIDIAN_REPORT.md](PHASE6_7_VISUALS_OBSIDIAN_REPORT.md)).
