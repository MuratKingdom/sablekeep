# Phase 6.9 — Android Pilot Screenshot Pack

Gerçek Flutter render (`RepaintBoundary.toImage`, pixelRatio 2.0). Emülatör/cihaz **gerekmedi**.
Üreten: `apps/mobile/test/screenshot_phase6_9_test.dart` (`--tags screenshot`).

> **framed** = Flutter ile çizilen Android sunum çerçevesi (status bar + gesture bar). Gerçek cihaz
> mockup'ı **DEĞİL**. Gerçek cihaz QA hâlâ beklemede (bkz. rapor — device QA pending).

| # | Dosya | Ekran | Kaynak |
|---|-------|-------|--------|
| 01 | `01_join_room_pilot.png` | Token ile katıl + validation state | `join_room_visual_screen.dart` |
| 02 | `02_waiting_lobby_pilot.png` | Bekleme lobisi + onay stepper | `waiting_lobby_visual_screen.dart` |
| 03 | `03_chat_pilot.png` | Zero-Trace E2EE chat | `zero_trace_chat_visual_screen.dart` |
| 04 | `04_view_once_pilot.png` | View-once medya + capture guard | `view_once_media_visual_screen.dart` |
| 05 | `05_safety_pilot.png` | Safety number + QR doğrulama | `safety_number_visual_screen.dart` |
| 06 | `06_wipe_summary_pilot.png` | Room close / wipe özeti | `wipe_summary_visual_screen.dart` (yeni) |
| 07 | `07_error_states_pilot.png` | Hata/uç durum kataloğu (içeriksiz kodlar) | `error_states_visual_screen.dart` (yeni) |

Her ekran iki varyantta: `raw/` (ekranın kendisi) ve `framed/` (Android sunum çerçevesi).

## Dürüstlük

- Ekranlar **statik sunum**; gerçek veri/live state SessionController ile bağlanır (kod hazır, UI binding kısmi).
- Capture guard iddiası: **desteklenen cihazlarda** engellenir/karartılır — fiziksel kamera/root %100 değil.
- Tüm hata kodları içeriksizdir; token/JWT/plaintext yansıtılmaz.
