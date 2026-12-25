# MOBILE_SECURITY_GUARD.md

> Yaklaşım: **prevent + detect + hide**. iOS'ta Android FLAG_SECURE birebir yoktur → engelle, algıla, gizle üçlüsü.
> Native kısım Flutter platform channel ile (`apps/mobile`).
>
> **Impl durumu (Faz 4):** native köprü scaffold'ları + davranış sözleşmesi `apps/mobile/capture-guard/`
> (Android `CaptureGuardPlugin.kt` FLAG_SECURE, iOS `CaptureGuardPlugin.swift` isCaptured + black overlay).
> View-once viewer durum makinesi paylaşımlı çekirdekte ve **test edilir**:
> `packages/client-crypto/src/secure-viewer.ts` (capture/background → black; view-once; TTL → expired).
>
> **Impl durumu (Faz 6 — Flutter):** Dart tarafı eklendi + `flutter test` ile doğrulandı:
> `apps/mobile/lib/core/security/capture_guard.dart` — `SecureMediaViewerController` (capture/background → black;
> view-once; TTL → expired) + `CaptureGuard` platform channel (`tokengate/capture_guard`).
> `ViewOnceMediaViewer` widget background olunca black overlay'e geçer. Device matrix QA hâlâ **pending**.

## 1. Android
- **FLAG_SECURE**: chat, media viewer, secure document viewer ekranlarında aktif → screenshot/recording **siyah/boş** görünür, casting engellenir.
- **Recent apps preview gizleme**: app switcher'da içerik görünmez (FLAG_SECURE bunu da kapsar; ek olarak `onPause`'da blur/boş view).
- **Casting / non-secure display**: secure ekran external/non-secure display'e basılmaz.
- **Android 12+**: overlay saldırılarına karşı `HIDE_OVERLAY_WINDOWS` değerlendirilir (üstüne bindirilen kötü overlay'leri gizler).

## 2. iOS
- **`UIScreen.isCaptured` + `capturedDidChangeNotification`** takip edilir → screen recording / AirPlay / mirroring algılanınca **black overlay** açılır.
- **App switcher preview**: `applicationWillResignActive`'de siyah/blur view.
- **Screenshot**: `userDidTakeScreenshotNotification` ile screenshot **sonrası** security event üretilir (iOS screenshot'ı engelleyemez, sadece algılar).
- iOS'ta önleme tam değil → detect + hide + event ile telafi.

## 3. Ortak davranış
- Capture/recording/mirroring → **security event** (`packages/shared` event tipi) → karşı tarafa / owner-mod'a iletilir.
- Media viewer'da capture → medya kapanır, tekrar açılamaz.
- Paranoid Mode → capture attempt = kick + epoch değişimi.

## 4. Sınırlar (dürüstlük çizgisi — UI'da da yazılı)
| Platform | Engellenir | Engellenemez |
|----------|-----------|--------------|
| Android | screenshot/recording (FLAG_SECURE, desteklenen cihaz) | fiziksel kamera, root baypas |
| iOS | recording/mirroring → karartma; screenshot algılanır | screenshot'ın kendisi, fiziksel kamera, jailbreak |
| Web (sonra) | — | tarayıcı hiçbirini engelleyemez |

## 5. Neden bu yaklaşım?
- Platform yetenekleri asimetrik (Android FLAG_SECURE güçlü, iOS yok) → tek vaat "desteklenen cihazlarda engelle **veya** karart".
- Algılayamadığını dürüstçe söyle: fiziksel kamera & root her zaman residual risk.

## 6. Scaffold contract (Faz 4.5 audit) — durum: **scaffold PASS, device QA pending**
Native kod gerçek cihazda HENÜZ test edilmedi; davranış sözleşmesi sabit, kod illüstratif scaffold'tur.

| Platform | Kontrat | Durum |
|----------|---------|-------|
| Android | `enableSecure` → FLAG_SECURE set; `disableSecure` → clear; onPause/app switcher → FLAG_SECURE preview'ı da gizler | scaffold ✅, device QA ⏳ |
| iOS | `isCaptured==true` → black overlay; `capturedDidChangeNotification` → event; `userDidTakeScreenshotNotification` → SONRASINDA event; resign active → black | scaffold ✅, device QA ⏳ |
| Web | capture koruması YOK → iddia KURULMAZ | — |

> Test edilen çekirdek: `SecureMediaViewer` durum makinesi (capture/background → black; view-once; TTL → expired)
> — `packages/client-crypto/test/media.test.ts`. Native köprülerin cihaz-matrisi doğrulaması V1.

## 7. Riskler
- OS sürümleri arası davranış farkı → cihaz matrisinde test şart (device QA pending).
- isCaptured AirPlay dışı bazı mirroring'leri kaçırabilir → konservatif: şüphede karart.
- Root/jailbreak tespiti eklenebilir ama %100 değil → "best effort". Fiziksel kamera engellenemez (kurulmaz).
