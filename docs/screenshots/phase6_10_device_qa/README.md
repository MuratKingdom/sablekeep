# Phase 6.10 — On-Device QA Evidence (Android Emulator)

**Cihaz:** Android Emulator **Pixel 8** (AVD), x86_64, gerçek Android runtime.
**Not:** Bu bir **emülatör**dür — fiziksel iki-cihaz pilotu **değildir**. Gerçek backend yokken peer akışı
(join/approve/E2EE/medya) koşulamaz; aşağıdaki kanıtlar **install + launch + config + FLAG_SECURE + log**
katmanını gerçek Android runtime'da doğrular.

| # | Dosya | Ne kanıtlıyor |
|---|-------|---------------|
| 01 | `01_home_live_badge_emulator.png` | Release APK install + **çökmeden açıldı**; transport rozeti **"CANLI · pi***le"** (live config + host maskeleme on-device çalışıyor) |
| 02 | `02_capture_probe_splash_visible.png` | Capture-probe başlarken Flutter splash **görünür** yakalandı (kontrol grubu — FLAG_SECURE henüz aktif değil) |
| 03 | `03_capture_guard_flag_secure_black.png` | enableSecure() sonrası probe ekranı (parlak mavi + "CAPTURE GUARD PROBE") `adb screencap`'te **tamamen SİYAH** → **FLAG_SECURE çalışıyor** |

## FLAG_SECURE doğrulama yöntemi

Geçici `lib/main_capture_probe.dart` (smoke sonrası **silindi**) initState'te `CaptureGuard().enableSecure()`
çağırdı. `MainActivity.configureFlutterEngine` → MethodChannel `tokengate/capture_guard` →
`window.addFlags(FLAG_SECURE)`. Sonuç: `adb exec-out screencap` çıktısı app penceresinde **siyah**
(02'deki görünür splash ile kontrast → fark FLAG_SECURE'dur, blank/crash değil).

## Log audit (aynı oturum)

`adb logcat` taraması (yalnız `com.foxroot.tokengate` süreci):
- `[tokengate]` SafeLog çıktısı **YOK** (release modda kDebugMode kapalı).
- token / JWT / plaintext / ct / mediaKey / shared/private key **YOK**.
- FATAL / AndroidRuntime exception **YOK** (crash yok).

## Dürüstlük sınırı

- Emülatör FLAG_SECURE'u onurlandırdı; **gerçek OEM cihazlarda davranış değişebilir** (best effort).
- Fiziksel kamera / root / jailbreak baypası **garanti değildir**.
- Bu emülatör QA, **fiziksel iki-cihaz pilot smoke'unun yerine geçmez** — o hâlâ bekliyor.
