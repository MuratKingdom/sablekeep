# Screenshot Index — Faz 6.8 Premium Polish

Premium görsel kabuk screenshot paketi. Gerçek Flutter render
(`apps/mobile/test/screenshot_capture_test.dart`, `RepaintBoundary.toImage`). Emülatör/cihaz GEREKMEZ.
Fidelite için sistem fontu (`Roboto`←Segoe UI), `MaterialIcons` ve `monospace`←Consolas yüklendi; tema `Tg.theme()` (dark).

İki paket:
- **raw/** — ekranın kendisi (logical ~450×975 @2x).
- **framed/** — sunum cihaz çerçevesi (bezel + status bar 9:41 + dynamic-island + home indicator).

> Üretim: `cd apps/mobile && flutter test test/screenshot_capture_test.dart`

| Dosya (`_polished.png`) | Ekran | Premium iyileştirme | Güvenlik durumu |
|-------------------------|-------|---------------------|-----------------|
| `01_join_room_polished` | Token ile katıl | Dengeli brand alanı, token validation state (yeşil + "Geçerli token formatı"), rafine segmented, güçlü CTA, context kartı | token API-first, saklanmaz |
| `02_waiting_lobby_polished` | Bekleme lobisi | Rafine dikey stepper (detaylı), metric'li oda kartı, sakin waiting state, sakin "Lobiden ayrıl" | owner approval bekleniyor |
| `03_zero_trace_chat_polished` | Zero-Trace chat | Room status (canlı nokta), kompakt verified banner, timestamp + read-receipt balonlar, gün ayracı, premium view-once kartı, modern composer | verified secure session, view-once |
| `04_safety_number_polished` | Güvenlik doğrulaması | Monospace numara grid, temiz QR kartı, net katılımcı durumu, sabit alt aksiyon barı, sakin yeşil CTA | unverified secure session |
| `05_view_once_media_polished` | View Once Media | Gerçek dosya-viewer (başlık barı + belge satırları), kompakt capture chip, net "Kalan: 1" | capture guard, tek görüntüleme |
| `06_visual_gallery_polished` | Visual Gallery (dev) | Dashboard kartlar + mini status chip'ler (visual / güvenlik durumu / route) | — (dev index) |

## Dürüstlük çizgisi (tüm ekranlarda korundu)
- "Desteklenen cihazlarda engellenir veya karartılır" — fiziksel kamera / root / jailbreak için **%100 iddia yok**.
- "Hiçbir iz kalmaz" ifadesi kullanılmadı.

## Fidelite notu (dürüst)
- Çıktılar gerçek Flutter (Skia) render'dır; headless `flutter test` ortamında font yüklenerek tam okunabilirlik sağlandı.
- **framed** paketi uygulama içi gerçek bir cihaz mockup'ı değil, Flutter ile çizilen sunum çerçevesidir
  (deterministik, harici mockup aracı gerektirmez). Gerçek cihaz/emülatör QA ayrı iştir.
- Önceki "before" paketi `docs/screenshots/phase6_7_visuals/` olarak donduruldu.
