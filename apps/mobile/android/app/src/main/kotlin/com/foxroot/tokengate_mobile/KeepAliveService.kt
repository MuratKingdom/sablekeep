package com.foxroot.tokengate_mobile

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Oturum açıkken süreci CANLI tutan ön-plan servisi.
 *
 * NEDEN VAR: Uygulama arka plana geçtiğinde Android süreci istediği an öldürebilir;
 * WebSocket ölür ve kullanıcı mesaj/çağrı almaz. FCM push bunu çözerdi ama Google'a
 * "kime ne zaman mesaj geldiği" metadata'sını verirdi — sunucunun içeriği göremediği
 * bir üründe bu çekirdek vaadi deler. Bu yüzden üçüncü taraf YOK: süreç kendi
 * bildirimiyle canlı tutulur.
 *
 * DÜRÜSTÇE BEDELİ: bildirim çubuğunda KALICI bir satır durur. Telefonu eline alan biri
 * uygulamanın kurulu ve açık olduğunu görür. Bu, gizlenemeyecek bir takastır; bildirim
 * metni bu yüzden nötr tutulur ve İÇERİK/oda/kişi bilgisi TAŞIMAZ. Metin Dart'tan,
 * kullanıcının dilinde gelir.
 *
 * ÇAĞRI (AUDIT_2026-10-05 B5): Android 11+ arka plandaki uygulamanın mikrofon/kamera
 * erişimini, servis `microphone`/`camera` tipinde değilse keser — çağrı sırasında uygulama
 * arka plana geçince ses gider, görüntü kararırdı. Çağrı başlayınca Dart `update` ile medya
 * tipini bildirir; servis yalnız İZNİ VERİLMİŞ tipleri ister (Android 14'te izinsiz tip
 * SecurityException atar). Çağrı bitince yeniden yalnız temel tipe döner.
 *
 * Servis yalnız oturum aktifken çalışır; odadan çıkınca/uygulama kapanınca durdurulur.
 */
class KeepAliveService : Service() {

    private var title: String = "Sablekeep"
    private var text: String = ""
    private var channelName: String = "Session"
    private var media: String = MEDIA_NONE

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.getStringExtra(EXTRA_TITLE)?.let { title = it }
        intent?.getStringExtra(EXTRA_TEXT)?.let { text = it }
        intent?.getStringExtra(EXTRA_CHANNEL)?.let { channelName = it }
        intent?.getStringExtra(EXTRA_MEDIA)?.let { media = it }
        startWithType(buildNotification())
        // START_STICKY DEĞİL: süreç öldürülürse oturum zaten kopmuştur; servisi
        // kullanıcı bilgisi olmadan diriltmek "kapattım sandım ama çalışıyormuş"
        // durumuna yol açar. Kullanıcı uygulamayı açtığında yeniden başlar.
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    /** Tekrar çağrılabilir: aynı bildirim kimliğiyle tip GÜNCELLENİR (yeni servis açılmaz). */
    private fun startWithType(notification: Notification) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            startForeground(NOTIFICATION_ID, notification)
            return
        }
        try {
            startTyped(notification, serviceType())
        } catch (e: SecurityException) {
            // Medya tipi reddedildi (izin yok / arka plandan başlatma) → temel tipe düş;
            // oturum canlı kalır, yalnız arka planda çağrı medyası garanti edilmez.
            startTyped(notification, baseType())
        }
    }

    private fun startTyped(notification: Notification, type: Int) {
        if (type == 0) startForeground(NOTIFICATION_ID, notification)
        else startForeground(NOTIFICATION_ID, notification, type)
    }

    private fun baseType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }

    private fun serviceType(): Int {
        var type = baseType()
        if (media != MEDIA_NONE && granted(Manifest.permission.RECORD_AUDIO)) {
            type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
        }
        if (media == MEDIA_VIDEO && granted(Manifest.permission.CAMERA)) {
            type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
        }
        return type
    }

    private fun granted(permission: String): Boolean =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun buildNotification(): Notification {
        ensureChannel()
        // Bildirime dokununca uygulamaya döner.
        val acilis = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val pending = acilis?.let {
            PendingIntent.getActivity(
                this, 0, it,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }

        val builder = Notification.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            // İÇERİK YOK: oda, kişi, mesaj bilgisi bildirime KONMAZ.
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_stat_sablekeep) // tek renkli marka kalkanı (res/drawable)
            .setOngoing(true)
            .setShowWhen(false)
        if (pending != null) builder.setContentIntent(pending)
        return builder.build()
    }

    private fun ensureChannel() {
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (mgr.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            channelName,
            // DÜŞÜK önem: ses çıkarmaz, açılır pencere göstermez — kalıcı ama rahatsız etmez.
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            setShowBadge(false)
        }
        mgr.createNotificationChannel(channel)
    }

    companion object {
        private const val CHANNEL_ID = "sablekeep_session"
        private const val NOTIFICATION_ID = 4711
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_TEXT = "text"
        private const val EXTRA_CHANNEL = "channel"
        private const val EXTRA_MEDIA = "media"
        const val MEDIA_NONE = "none"
        const val MEDIA_VIDEO = "video"

        fun start(context: Context, title: String?, text: String?, channel: String?, media: String?) {
            val intent = Intent(context, KeepAliveService::class.java).apply {
                title?.let { putExtra(EXTRA_TITLE, it) }
                text?.let { putExtra(EXTRA_TEXT, it) }
                channel?.let { putExtra(EXTRA_CHANNEL, it) }
                media?.let { putExtra(EXTRA_MEDIA, it) }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        /** Çalışan servisin tipini günceller (onStartCommand yeniden çalışır). */
        fun update(context: Context, media: String?) =
            start(context, null, null, null, media ?: MEDIA_NONE)

        fun stop(context: Context) {
            context.stopService(Intent(context, KeepAliveService::class.java))
        }
    }
}
