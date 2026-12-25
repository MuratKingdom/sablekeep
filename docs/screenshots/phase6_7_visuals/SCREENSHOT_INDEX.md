# Screenshot Index — Faz 6.7 In-App Visuals

Gerçek Flutter render çıktıları. `apps/mobile/test/screenshot_capture_test.dart` ile
`RepaintBoundary.toImage` üzerinden üretildi (logical ~450×975 @2x). Fidelite için sistem
fontu (`Roboto` ailesine Segoe UI/Arial) + `MaterialIcons` yüklendi; tema `Tg.theme()` (dark).

> Üretim komutu: `cd apps/mobile && flutter test test/screenshot_capture_test.dart`
> Bu testler gerçek emülatör/cihaz GEREKTİRMEZ; headless `flutter test` renderer kullanır.

| Dosya | Ekran | Amaç | Gösterilen güvenlik durumu | Notlar |
|-------|-------|------|----------------------------|--------|
| `01_join_room.png` | Token ile odaya katıl | Token girişi + API-first doğrulama | Token saklanmaz/paylaşılmaz; gateway'e gitmez; "Zero-Trace mod aktif" | CTA "Güvenli Odaya Gir" |
| `02_waiting_lobby.png` | Bekleme lobisi / owner approval | Onay öncesi durum + stepper | "Token doğrulandı" → "Onay bekleniyor" → "Güvenli oturum"; owner onayı bekleniyor | Oda kartı: süre/sahip/katılımcı |
| `03_zero_trace_chat.png` | Zero-Trace chat | E2EE oturum + view-once medya | "Verified secure session"; "Uçtan uca şifreleme aktif • Ekran görüntüsü korumalı"; view-once "Kalan: 1" | Mesaj balonları + composer |
| `04_safety_number.png` | Güvenlik doğrulaması | Safety number + QR ile MITM doğrulama | "Unverified secure session"; katılımcılar "Doğrulanmadı"; QR Göster/Tara/Doğruladım | 60 haneli numara grupları |
| `05_view_once_media.png` | View Once Media viewer | Tek görüntüleme + capture guard | "Yalnızca 1 kez"; "Ekran görüntüsü ve kayıt korumalıdır"; "Yakalama koruması aktif"; "Kalan: 1 görüntüleme" | Confidential belge önizleme |
| `06_visual_gallery.png` | Visual gallery (dev) | Tüm ekranlara dev erişimi | — (dev preview index) | Route adları: /visual/* |

## Dürüstlük çizgisi (tüm görsellerde)
- "Desteklenen cihazlarda engellenir veya karartılır" — fiziksel kamera / root / jailbreak için **%100 iddia yok**.
- "Hiçbir iz kalmaz" ifadesi **kullanılmadı**.
- Güvenlik durumları gerçek modeli yansıtır: unverified/verified ayrımı, token API-first akışı, E2EE opak relay.

## Fidelite notu (dürüst)
- Çıktılar gerçek Flutter render'dır (Skia). `flutter test` headless ortamında metin için sistem
  fontu, ikonlar için `MaterialIcons` fontu yüklenerek tam okunabilirlik sağlandı.
- Gerçek cihaz/emülatör screenshot'ı değildir; layout/renk/tipografi cihazdakiyle aynı motorla
  üretilir, ancak platforma özgü status bar / gesture bar / sistem fontu farkları olmayabilir.
