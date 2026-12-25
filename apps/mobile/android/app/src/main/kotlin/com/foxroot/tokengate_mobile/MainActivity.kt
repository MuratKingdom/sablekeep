package com.foxroot.tokengate_mobile

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * TokenGate native köprüleri.
 *
 * 1) Capture guard — MethodChannel "tokengate/capture_guard".
 *    İLKE: prevent + hide. FLAG_SECURE → screenshot/screen-record SİYAH; ekran yansıtma (cast)
 *    engellenir; app switcher önizlemesi gizlenir. Hassas ekranlarda (chat / view-once / safety)
 *    Dart tarafı `enableSecure()` çağırır; ekran kapanınca `disableSecure()`.
 *    DÜRÜSTLÜK (üründe de yazılı): fiziksel kamera, root/jailbreak baypası %100 ENGELLENEMEZ —
 *    iddia yalnız "desteklenen cihazlarda engellenir veya karartılır".
 *
 * 2) Deep link — MethodChannel "tokengate/deeplink" (Faz 6.15).
 *    tokengate://join?t=tg_... linki uygulamayı açar; URI Dart'a iletilir, TOKEN BURADA
 *    LOGLANMAZ/SAKLANMAZ. Doğrulama (şema/format) Dart tarafında yapılır.
 *
 * 6) İzinler — MethodChannel "tokengate/permissions" (2.6). Yeni eklenti YOK.
 *    status(permission) → "granted" | "denied" | "permanentlyDenied"; request(permission);
 *    openAppSettings(). "Kalıcı ret" Android'de doğrudan sorgulanamaz: izin verilmemiş,
 *    sistem gerekçe göstermeyi önermiyor (shouldShowRequestPermissionRationale=false) VE
 *    daha önce sorulmuş (SharedPreferences bayrağı) ise sistem artık soru göstermez.
 *    Bildirim izni yalnız Android 13+ (API 33) çalışma zamanı iznidir; altında bildirimler
 *    açıksa granted, kullanıcı kapattıysa permanentlyDenied (yalnız Ayarlar'dan açılır).
 */
class MainActivity : FlutterActivity() {
    private val captureChannelName = "tokengate/capture_guard"
    private val deepLinkChannelName = "tokengate/deeplink"
    private val keepAliveChannelName = "tokengate/keepalive"
    private val shareChannelName = "tokengate/share"
    private val linksChannelName = "tokengate/links"
    private val permissionsChannelName = "tokengate/permissions"
    private var pendingPermission: Pair<String, MethodChannel.Result>? = null
    private var deepLinkChannel: MethodChannel? = null
    private var initialLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Soğuk başlangıç linki: activity'i açan intent VIEW ise sakla; Dart hazır olunca çeker.
        if (initialLink == null && intent?.action == Intent.ACTION_VIEW) {
            initialLink = intent?.data?.toString()
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, captureChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enableSecure" -> {
                        runOnUiThread {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    }
                    "disableSecure" -> {
                        runOnUiThread {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 3) Ön-plan servisi — oturum açıkken süreci canlı tutar (FCM YOK).
        //    Kalıcı bildirim bedeliyle mesaj/çağrı arka planda da alınır.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, keepAliveChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        KeepAliveService.start(
                            applicationContext,
                            call.argument<String>("title"),
                            call.argument<String>("text"),
                            call.argument<String>("channel"),
                            call.argument<String>("media"),
                        )
                        result.success(true)
                    }
                    // Çağrı başladı/bitti → servis tipi mikrofon/kamera ↔ temel (AUDIT B5).
                    "update" -> {
                        KeepAliveService.update(applicationContext, call.argument<String>("media"))
                        result.success(true)
                    }
                    "stop" -> {
                        KeepAliveService.stop(applicationContext)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 4) Paylaşım sayfası — davet linki (ACTION_SEND). Metin LOGLANMAZ.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareText" -> {
                        val text = call.argument<String>("text")
                        if (text.isNullOrEmpty()) {
                            result.error("empty", null, null)
                            return@setMethodCallHandler
                        }
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                            call.argument<String>("subject")?.let { putExtra(Intent.EXTRA_SUBJECT, it) }
                        }
                        startActivity(Intent.createChooser(send, null))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 5) Harici tarayıcı — kullanım şartları / gizlilik politikası. YALNIZ https.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, linksChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        val uri = url?.let { android.net.Uri.parse(it) }
                        if (uri == null || uri.scheme != "https") {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(true)
                        } catch (e: android.content.ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    // Kullanıcı bildirimi (Play UGC): e-posta uygulamasında TASLAK açılır,
                    // kullanıcı inceleyip kendisi gönderir. YALNIZ mailto; içerik LOGLANMAZ.
                    // E-posta uygulaması yoksa false → Dart panoya kopyalar.
                    "composeEmail" -> {
                        val uri = call.argument<String>("uri")?.let { android.net.Uri.parse(it) }
                        if (uri == null || uri.scheme != "mailto") {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            startActivity(Intent(Intent.ACTION_SENDTO, uri))
                            result.success(true)
                        } catch (e: android.content.ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 6) Çalışma zamanı izinleri (2.6) — gerekçe/"Ayarları aç" akışı Dart'ta.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permissionsChannelName)
            .setMethodCallHandler { call, result -> handlePermissionCall(call, result) }

        deepLinkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            deepLinkChannelName,
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLink" -> {
                        result.success(initialLink)
                        initialLink = null // bir kez teslim edilir (token tekrar sızmasın)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // ── 2.6 izinler ──────────────────────────────────────────────────────────────

    private fun handlePermissionCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                val name = call.argument<String>("permission")
                if (name == null || manifestPermission(name) == null && name != NOTIFICATIONS) {
                    result.error("unknown_permission", null, null)
                    return
                }
                result.success(permissionStatus(name))
            }
            "request" -> {
                val name = call.argument<String>("permission")
                val perm = name?.let { manifestPermission(it) }
                if (name == null || (perm == null && name != NOTIFICATIONS)) {
                    result.error("unknown_permission", null, null)
                    return
                }
                // Çalışma zamanı izni değil (bildirim < API 33) ya da zaten verilmiş → sorulacak bir şey yok.
                if (perm == null || isGranted(perm)) {
                    result.success(permissionStatus(name))
                    return
                }
                if (pendingPermission != null) {
                    result.error("request_in_progress", null, null)
                    return
                }
                pendingPermission = name to result
                requestPermissions(arrayOf(perm), PERMISSION_REQUEST_CODE)
            }
            "openAppSettings" -> {
                try {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            .setData(Uri.fromParts("package", packageName, null))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    result.success(true)
                } catch (e: android.content.ActivityNotFoundException) {
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST_CODE) return
        val pending = pendingPermission ?: return
        pendingPermission = null
        // Boş sonuç = diyalog iptal edildi (ör. döndürme); bu bir ret sayılmaz, bayrak yazılmaz.
        if (grantResults.isNotEmpty()) markRequested(pending.first)
        pending.second.success(permissionStatus(pending.first))
    }

    /** Dart adı → manifest izni. Bildirim yalnız API 33+'ta çalışma zamanı iznidir (yoksa null). */
    private fun manifestPermission(name: String): String? = when (name) {
        "microphone" -> Manifest.permission.RECORD_AUDIO
        "camera" -> Manifest.permission.CAMERA
        NOTIFICATIONS ->
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Manifest.permission.POST_NOTIFICATIONS
            } else {
                null
            }
        else -> null
    }

    private fun permissionStatus(name: String): String {
        val perm = manifestPermission(name)
        if (perm == null) {
            // API < 33 bildirim: izin yok, yalnız kullanıcının bildirim anahtarı var.
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            return if (mgr.areNotificationsEnabled()) GRANTED else PERMANENTLY_DENIED
        }
        if (isGranted(perm)) return GRANTED
        if (shouldShowRequestPermissionRationale(perm)) return DENIED
        return if (wasRequested(name)) PERMANENTLY_DENIED else DENIED
    }

    private fun isGranted(perm: String): Boolean =
        checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED

    private fun prefs() = getSharedPreferences(PERMISSION_PREFS, Context.MODE_PRIVATE)

    private fun wasRequested(name: String): Boolean = prefs().getBoolean("requested_$name", false)

    private fun markRequested(name: String) {
        prefs().edit().putBoolean("requested_$name", true).apply()
    }

    // Uygulama AÇIKKEN gelen link (singleTop): Dart'a anında iletilir.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) {
            val link = intent.data?.toString() ?: return
            deepLinkChannel?.invokeMethod("onLink", link)
        }
    }

    companion object {
        private const val PERMISSION_REQUEST_CODE = 0x5AB1
        private const val PERMISSION_PREFS = "sablekeep_permissions"
        private const val NOTIFICATIONS = "notifications"
        private const val GRANTED = "granted"
        private const val DENIED = "denied"
        private const val PERMANENTLY_DENIED = "permanentlyDenied"
    }
}
