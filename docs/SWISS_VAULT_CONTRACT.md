# TokenGate — "Swiss Vault" Kırmızı-Beyaz Tasarım Sözleşmesi

> Müşteri talebi (2026-07-17): kırmızı + beyaz profesyonel tema. Bu belge, çok-agentli
> Flutter port'unun (swiss-vault-port workflow) uyduğu BAĞLAYICI sözleşmedir.
> Tasarım kaynağı: "Swiss Vault" 12-ekran HTML seti.
> İlke özeti: [[tokengate-design-language]] memory.

## İki katmanlı sistem
- **KAĞIT (light chrome):** ana ekran, oda oluştur, davet/lobi, katıl, güvenlik-numarası, wipe,
  hata. Açık, editöryel, gizli-evrak dili.
- **KASA (dark, hassas):** sohbet, çağrı, view-once, kimlik-değişti. Koyu grafit — bilinçli
  (ekran görüntüsü riski + "korunan alandasın" sinyali).

## Palet (kesin hex)
| Grup | Token | Hex |
|---|---|---|
| Kağıt | paper / paperAlt / hairline | #FAF9F7 / #F1EEE9 / #E0DAD1 |
| Kağıt metin | ink / inkMuted / inkFaint | #1A1714 / #57504A / #6B635B |
| Kasa | vaultBg / vaultSurface / vaultSurfaceAlt / vaultBorder | #14110F / #211C18 / #26221E / #37302A |
| Kasa metin | vaultInk / vaultInkMuted | #F1ECE4 / #B8AEA4 |
| **brand** (sınır çizer) | brand / brandInk / onBrand | #8C1420 / #6E0F19 / #FAF9F7 |
| **alert** (sınır uyarır) | alert / onAlert | #C4111C / #FFFFFF |
| gold (kırmızı-olmayan uyarı) | gold(kağıt/kasa) | #9A7B3F / #C79A55 |

## Kırmızının İKİ ayrı işi
- **brand #8C1420** → SINIRI ÇİZER: sınıflandırma çubuğu, mühür, birincil eylem butonu.
  **Asla durum/uyarı bildirmez.** Buton içeri gömülü, ortalanmış.
- **alert #C4111C** → SINIRI UYARIR: **yalnız** tam-genişlik uyarı bandı zemini, daima
  ikon+metinle, kenardan kenara taşar, taralı üst/alt kenar. **Asla dekoratif/buton değil.**
- Ayrım TON'la değil **ALAN+BİÇİM+PARLAKLIK**'la (renk körlüğünde de okunur).
- "verified/OK" için **yeşil YOK** → brand + tik/mühür. "bekliyor/unverified" → gold.

## İmza öğe
Sol kenarda **3px sınıflandırma çubuğu (brand) = E2EE sınırı**. Yalnızca gerçekten uçtan uca
şifreli içeriği saran yüzeyde. Sohbette **tek çubuk bütün dökümü** sarar (her baloncuğa ayrı
çubuk = gürültü). Çubuk `Border(left: BorderSide(width:3))` ile çizilir — `Row`+`stretch`
KULLANMA (ListView'de sınırsız yükseklik alıp patlar).

## Tipografi
IBM Plex: Condensed (display/başlık), Sans (gövde), Mono (kripto materyali — token/güvenlik
numarası/geri sayım). Mono'da `fontFamilyFallback: ['monospace']`. Fontlar `assets/fonts/`
altında bundle edilir (Zero-Trace: google_fonts ağ isteği = metadata sızıntısı, YASAK).

## Katman ataması (ekran → katman + imza öğe)
| Ekran | Katman | Özel |
|---|---|---|
| Ana / oda oluştur / lobi / katıl | KAĞIT | — |
| Güvenlik numarası | KAĞIT | brand vurgu, mono |
| Wipe / oturum sonu | KAĞIT | TgStamp "DOSYA KAPANDI" |
| Hata | KAĞIT | dost mesaj (ham kod yok) |
| Zero-Trace sohbet | KASA | tek TgClassificationBar |
| Kimlik değişti | KASA | TgAlertSlab vitrini |
| Çağrı | KASA | kalıcı "kaydedilebilir" bandı (ayrı ton, alert değil) |
| View-once | KASA | saf siyah sahne |

## Bileşen API'si (visual_kit.dart)
Korunanlar (restyle, aynı imza): `TgCard, TgIconBox, TgBanner, TgHonestyNote, TgChip,
TgSectionLabel, TgPrimaryButton`.
Yeni: `PaperScaffold, VaultScaffold, PaperCard, VaultCard, TgClassificationBar, TgAlertSlab,
TgStamp, TgSecondaryButton, TgDangerButton`. `Tg.theme()` = light (paper); `Tg.vaultTheme()`.
Geriye-uyum: eski token adları (bg/surface/textPrimary/trust/ok/warn/danger…) kasa değerlerine
eşlenir ki taşınmamış/dev-galeri dosyalar derlensin (trust→brand, ok→brand, warn→gold,
danger→alert).

## Değişmez sözleşme (testler kontrol eder)
Tüm `Key('...')`'ler ve kullanıcı-metni string'leri korunur (join validasyon metinleri,
trustBanner label'ları, wipeSummaryFor başlıkları, "Bu çağrı karşı tarafça kaydedilebilir",
"Token kopyalandı" …). Public sınıf/fonksiyon imzaları değişmez. Dev galeri (`features/dev/*`,
`*_visual_screen.dart`) kapsam dışı.
