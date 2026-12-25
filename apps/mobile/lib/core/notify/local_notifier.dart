import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../safe_log.dart';

/// YEREL bildirim yüzeyi — üçüncü taraf YOK.
///
/// NEDEN FCM DEĞİL (bilinçli karar, 2026-08-17): Push kullanılsaydı Google
/// "kime, ne zaman mesaj geldiğini" görürdü. Sunucunun içeriği göremediği bir üründe
/// bu METADATA SIZINTISIDIR ve çekirdek vaadi deler. Bildirimler tamamen cihazda,
/// canlı WebSocket üzerinden gelen olaylardan üretilir.
///
/// DÜRÜSTLÜK / İÇERİK: Bildirim metni ASLA mesaj içeriği, gönderen kimliği veya oda
/// kimliği taşımaz. Kilit ekranında görünen bir metin, telefonu eline alan herkese
/// görünür — E2EE'nin koruduğu şeyi bildirim çubuğunda sızdırmak anlamsız olurdu.
/// Bu yüzden yalnız NÖTR bir ifade kullanılır ("Yeni bir mesaj var").
/// Bildirimde görünen (yerelleştirilmiş) metinler. G1: core katmanı l10n'a bağımlı
/// olmasın diye metinler UI katmanında (context'ten) çözülüp her çağrıda geçilir.
class LocalNotifierTexts {
  const LocalNotifierTexts({
    required this.callChannelName,
    required this.callChannelDescription,
    required this.messageChannelName,
    required this.messageChannelDescription,
    required this.incomingVoiceCall,
    required this.incomingVideoCall,
    required this.newMessage,
  });
  final String callChannelName;
  final String callChannelDescription;
  final String messageChannelName;
  final String messageChannelDescription;
  final String incomingVoiceCall;
  final String incomingVideoCall;
  final String newMessage;
}

class LocalNotifier {
  LocalNotifier({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _hazir = false;

  /// Sessiz olmayan, uyarı düzeyinde kanal (gelen çağrı için).
  static AndroidNotificationDetails _cagriKanali(LocalNotifierTexts t) =>
      AndroidNotificationDetails(
        'sablekeep_call',
        t.callChannelName,
        channelDescription: t.callChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.call,
        // İçerik yok: yalnız "çağrı var" bilgisi.
        ticker: t.callChannelName,
      );

  static AndroidNotificationDetails _mesajKanali(LocalNotifierTexts t) =>
      AndroidNotificationDetails(
        'sablekeep_message',
        t.messageChannelName,
        channelDescription: t.messageChannelDescription,
        importance: Importance.high,
        priority: Priority.defaultPriority,
      );

  /// Bildirim altyapısını hazırlar. İzin BURADA İSTENMEZ (2.6): oda açılırken sistem
  /// sorusu bağlamsızdır. İzin lobideki tek seferlik gerekçe kartından istenir
  /// (NotificationPromptPolicy). İzin yoksa gösterim sessizce no-op olur.
  Future<void> init() async {
    if (_hazir) return;
    const ayarlar = InitializationSettings(
      // Tek renkli marka ikonu (res/drawable, raw/keep.xml ile R8 budamasından korunur).
      android: AndroidInitializationSettings('@drawable/ic_stat_sablekeep'),
    );
    await _plugin.initialize(ayarlar);
    _hazir = true;
  }

  /// Gelen çağrı uyarısı. Arayanın kimliği TAŞINMAZ.
  Future<void> gelenCagri({
    required bool video,
    required LocalNotifierTexts texts,
  }) async {
    await _goster(
      id: 1001,
      baslik: 'Sablekeep',
      govde: video ? texts.incomingVideoCall : texts.incomingVoiceCall,
      detay: _cagriKanali(texts),
      olay: 'notify_incoming_call',
    );
  }

  /// Yeni mesaj/medya uyarısı. İçerik ve gönderen TAŞINMAZ.
  Future<void> yeniMesaj(LocalNotifierTexts texts) async {
    await _goster(
      id: 1002,
      baslik: 'Sablekeep',
      govde: texts.newMessage,
      detay: _mesajKanali(texts),
      olay: 'notify_new_message',
    );
  }

  /// Çağrı bitince/uygulamaya dönünce uyarıyı kaldırır.
  Future<void> temizle() async {
    if (!_hazir) return;
    await _plugin.cancelAll();
  }

  Future<void> _goster({
    required int id,
    required String baslik,
    required String govde,
    required AndroidNotificationDetails detay,
    required String olay,
  }) async {
    if (!_hazir) return;
    // İçeriksiz olay: hangi tür bildirim gösterildi (mesaj/oda/gönderen YOK).
    SafeLog.event(olay, const {});
    await _plugin.show(id, baslik, govde, NotificationDetails(android: detay));
  }
}
