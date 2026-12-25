// SCAFFOLD — iOS capture guard köprüsü (Flutter platform channel).
// Bu dosya referans iskelettir; gerçek Flutter iOS Runner projesi gelince entegre edilir.
//
// DÜRÜSTLÜK / Invariant #8 (KRİTİK):
//   iOS'ta Android FLAG_SECURE eşdeğeri YOKTUR. Screenshot ve ekran-kaydının KENDİSİ
//   engellenemez; fiziksel kamera ve jailbreak baypas edilemez. Bu yüzden `enableSecure`
//   iOS'ta SESSİZCE "başarılı" DÖNMEZ — dürüstçe `secured=false, reason="ios_no_flag_secure"`
//   raporlar. Dart katmanı bunu "capture protection unavailable on this platform" olarak
//   yüzeye çıkarır (CaptureGuard.enableSecure → CaptureProtectionResult.secured=false).
//
//   iOS'ta GERÇEKTEN yapılabilen (bu dosyanın uyguladığı) KISMİ korumalar:
//     - App-switcher / arka plan önizlemesini karartma (black overlay).
//     - Ekran-kaydı/mirroring'i SONRADAN tespit (UIScreen.isCaptured → captureStateChanged).
//     - Screenshot'ı SONRADAN tespit (userDidTakeScreenshot → içeriksiz security_event).
//   Tam iOS FLAG_SECURE için gerçek bir iOS Runner + (opsiyonel) secure-text-field katmanı
//   gerekir; bu MVP kapsamı dışıdır → dürüst-rapor yolu seçildi.

import Flutter
import UIKit

public class CaptureGuardPlugin: NSObject, FlutterPlugin {
    private var channel: FlutterMethodChannel?
    private var secureEnabled = false
    private var overlayWindow: UIWindow?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = CaptureGuardPlugin()
        instance.channel = FlutterMethodChannel(name: "tokengate/capture_guard",
                                                binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(instance, channel: instance.channel!)
        instance.observe()
    }

    private func observe() {
        let nc = NotificationCenter.default
        // Screen recording / AirPlay / mirroring → isCaptured değişimi
        nc.addObserver(self, selector: #selector(captureChanged),
                       name: UIScreen.capturedDidChangeNotification, object: nil)
        // Screenshot iOS'ta ENGELLENEMEZ; yalnız SONRASINDA event üretilir
        nc.addObserver(self, selector: #selector(screenshotTaken),
                       name: UIApplication.userDidTakeScreenshotNotification, object: nil)
        // App switcher / arka plan → black overlay
        nc.addObserver(self, selector: #selector(willResign),
                       name: UIApplication.willResignActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(didBecomeActive),
                       name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func captureChanged() {
        let captured = UIScreen.main.isCaptured
        // Dart tarafı: captured=true → SecureMediaViewer.onCaptureEvent() (black overlay)
        channel?.invokeMethod("captureStateChanged", arguments: ["captured": captured])
    }

    @objc private func screenshotTaken() {
        // İçeriksiz security event → relay (screenshot ≙ security_event{screenshot})
        channel?.invokeMethod("screenshotDetected", arguments: nil)
    }

    @objc private func willResign() {
        channel?.invokeMethod("appBackgrounded", arguments: nil) // → onBackground() (black/locked)
        if secureEnabled { showOverlay() } // app-switcher önizlemesini karart (GERÇEK kısmi koruma)
    }

    @objc private func didBecomeActive() {
        channel?.invokeMethod("appForegrounded", arguments: nil)
        removeOverlay()
    }

    // App-switcher / arka plan önizlemesini karartan basit siyah overlay penceresi.
    private func showOverlay() {
        guard overlayWindow == nil else { return }
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.windowLevel = .alert + 1
        window.backgroundColor = .black
        let vc = UIViewController()
        vc.view.backgroundColor = .black
        window.rootViewController = vc
        window.isHidden = false
        overlayWindow = window
    }

    private func removeOverlay() {
        overlayWindow?.isHidden = true
        overlayWindow = nil
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "isCaptured":
            result(UIScreen.main.isCaptured)
        case "enableSecure":
            // DÜRÜST-RAPOR: iOS'ta FLAG_SECURE screenshot/recording engellemesi YOK.
            // App-switcher gizleme + sonradan-tespit AÇIK, ama secured=false (sessiz başarı YOK).
            secureEnabled = true
            result([
                "secured": false,
                "platform": "ios",
                "reason": "ios_no_flag_secure",
                "appSwitcherProtected": true,
            ])
        case "disableSecure":
            secureEnabled = false
            removeOverlay()
            result([
                "secured": false,
                "platform": "ios",
                "reason": "ios_no_flag_secure",
            ])
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
