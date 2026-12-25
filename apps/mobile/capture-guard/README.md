# Mobile Capture Guard — Scaffold

> **Durum:** referans iskelet/spec. Gerçek Flutter projesi (`apps/mobile`) gelince entegre edilir.
> Davranış sözleşmesi ve durum makinesi şimdiden sabitlendi; native köprüler illüstratif scaffold'tur.

## Platform channel: `tokengate/capture_guard`

| Yön | Method | Anlam |
|-----|--------|-------|
| Dart → Native | `enableSecure` / `disableSecure` | Android: FLAG_SECURE aç/kapat (`bool` döner). iOS: aşağıya bak |
| Dart → Native | `isCaptured` | iOS anlık capture durumu |
| Native → Dart | `captureStateChanged{captured}` | iOS isCaptured değişti → viewer black overlay |
| Native → Dart | `screenshotDetected` | iOS screenshot SONRASI → security event |
| Native → Dart | `appBackgrounded` / `appForegrounded` | app switcher → black/locked |

### enableSecure dönüş sözleşmesi (dürüst-rapor — Invariant #8)

`enableSecure`, korumanın GERÇEKTEN etkin olup olmadığını döndürür; Dart tarafı bunu
`CaptureProtectionResult.secured` olarak yüzeye çıkarır. **Sessiz "başarı" YOKTUR.**

| Platform | Dönüş | secured | Anlam |
|----------|-------|:-------:|-------|
| Android | `true` | `true` | FLAG_SECURE aktif — screenshot/recording engellenir |
| iOS | `{"secured": false, "reason": "ios_no_flag_secure", "appSwitcherProtected": true}` | `false` | iOS'ta FLAG_SECURE eşdeğeri YOK; yalnız app-switcher gizleme + sonradan-tespit |
| web/desktop/test | MissingPlugin / non-map | `false` | koruma yok → "capture protection unavailable on this platform" |

**iOS kararı (KAPSAM):** Gerçek bir iOS Runner + secure-text-field katmanı MVP dışı olduğundan
DÜRÜST-RAPOR yolu seçildi: `CaptureGuardPlugin.swift` `enableSecure`/`disableSecure`'ü uygular,
app-switcher/arka-plan için siyah overlay kurar, ama screenshot engellenemediği için
`secured=false` raporlar. Dart katmanı bunu kullanıcıya dürüstçe iletir (`isSecureSupported`).

## Secure media viewer wiring

Durum makinesi paylaşımlı çekirdekte: [`@tokengate/client-crypto` `SecureMediaViewer`](../../../packages/client-crypto/src/secure-viewer.ts).
Dart viewer onu birebir yansıtır:

```
open(now)            → viewing | expired(false) | (ikinci açılış) false   // view-once
onCaptureEvent()     → captured (black overlay)
onBackground()       → captured (black/locked)
consume()            → consumed (storage erişimi kapanır)
```

Native olaylar → Dart viewer eşlemesi:
- `captureStateChanged{captured:true}` → `viewer.onCaptureEvent()` + `security_event{kind:'screen_recording'|'screen_mirroring'}`
- `screenshotDetected` → `security_event{kind:'screenshot'}` (iOS; engellenemez, algılanır)
- `appBackgrounded` → `viewer.onBackground()`
- view-once açılış → `security_event{kind:'media_view_once_opened'}`; TTL → `media_view_once_expired`

## Davranış kuralları (test edilen çekirdek)
- View-once: ilk açılış PASS, ikinci açılış FAIL.
- TTL geçmiş medya açılışı FAIL → `expired`.
- Capture/background → `captured` (black overlay / locked).
- Medya galeriye yazılmaz; download/share/forward/copy kapalı kabul edilir.

## Dürüstlük çizgisi (UI'da da yazılı)
- ✅ "Desteklenen cihazlarda ekran görüntüsü/kayıt/yansıtma engellenir veya içerik karartılır."
- ❌ "Fiziksel kamera / root / jailbreak %100 engellenir" — KURULMAZ.
- Web: capture koruması yok → net uyarı (iddia kurulmaz).
