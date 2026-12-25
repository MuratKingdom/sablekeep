// SCAFFOLD — Android capture guard köprüsü (Flutter platform channel).
// Bu dosya referans iskelettir; gerçek Flutter projesi gelince entegre edilir.
// İLKE: prevent + detect + hide. FLAG_SECURE → screenshot/recording siyah, casting engellenir.
// DÜRÜSTLÜK: fiziksel kamera ve root baypas ENGELLENEMEZ — ürün iddiası bunu kurmaz.

package app.tokengate.captureguard

import android.app.Activity
import android.view.WindowManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel

/**
 * MethodChannel: "tokengate/capture_guard"
 *  - enableSecure(): hassas ekranda FLAG_SECURE açar (screenshot/recording → siyah; cast engellenir;
 *    app switcher preview de gizlenir).
 *  - disableSecure(): ekran hassas değilken kaldırır.
 *
 * NOT: Android'de screenshot OLAYI uygulamaya bildirilmez (FLAG_SECURE doğrudan engeller).
 * Bu yüzden Android'de "screenshot_attempt" event'i yerine ENGELLEME yapılır; iOS detect eder.
 */
class CaptureGuardPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var activity: Activity? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "tokengate/capture_guard").also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onMethodCall(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "enableSecure" -> {
                activity?.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                result.success(true)
            }
            "disableSecure" -> {
                activity?.window?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) { activity = binding.activity }
    override fun onDetachedFromActivity() { activity = null }
    override fun onReattachedToActivityForConfigChanges(b: ActivityPluginBinding) { activity = b.activity }
    override fun onDetachedFromActivityForConfigChanges() { activity = null }
    override fun onDetachedFromEngine(b: FlutterPlugin.FlutterPluginBinding) { channel?.setMethodCallHandler(null) }
}
