import 'package:flutter/services.dart';

import '../safe_log.dart';

/// Oturum açıkken süreci canlı tutan ön-plan servisinin Dart yüzü.
///
/// NEDEN VAR: Uygulama arka plana geçince Android süreci öldürebilir; WebSocket ölür ve
/// mesaj/çağrı hiç gelmez. FCM push bunu çözerdi ama Google'a "kime ne zaman mesaj
/// geldiği" metadata'sını verirdi — sunucunun içeriği göremediği bir üründe bu çekirdek
/// vaadi deler. Bu yüzden üçüncü taraf YOK.
///
/// DÜRÜSTÇE BEDELİ: bildirim çubuğunda KALICI bir satır durur; telefonu eline alan biri
/// uygulamanın kullanıldığını görür. Gizlenemez bir takastır, bu yüzden bildirim metni
/// nötrdür ve oda/kişi/mesaj bilgisi TAŞIMAZ.
///
/// Servis YALNIZ aktif oturum boyunca çalışır: odadan çıkınca durdurulur — "kapattım
/// sandım ama arka planda duruyormuş" durumu olmamalı.
/// Çağrıda kullanılan donanım → ön-plan servis tipi. Android 11+ arka plandaki bir uygulamanın
/// mikrofon/kamera erişimini, servis o tipte DEĞİLSE keser (ses gider, görüntü kararır).
enum KeepAliveMedia { none, audio, video }

class SessionKeepAlive {
  SessionKeepAlive({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('tokengate/keepalive');

  final MethodChannel _channel;
  bool _calisiyor = false;
  KeepAliveMedia _media = KeepAliveMedia.none;

  /// Servis şu an çalışıyor mu (gözlem/test için).
  bool get isRunning => _calisiyor;

  /// Ön-plan servisini başlatır. Platform desteklemiyorsa (iOS/test) SESSİZCE geçilir —
  /// bağlantı yine de uygulama öndeyken çalışır; yalnız arka plan garantisi olmaz.
  /// [title]/[text] kalıcı bildirimin metnidir (kullanıcının dilinde, İÇERİKSİZ).
  Future<void> start({
    String title = 'Sablekeep',
    String text = '',
    String channel = 'Session',
  }) async {
    if (_calisiyor) return;
    try {
      await _channel.invokeMethod<bool>('start',
          {'title': title, 'text': text, 'channel': channel, 'media': _media.name});
      _calisiyor = true;
      SafeLog.event('keepalive_started', const {});
    } on PlatformException {
      // İzin reddi / desteklenmeyen platform → uygulama çalışmaya devam eder.
      SafeLog.event('keepalive_unavailable', const {});
    } on MissingPluginException {
      // Test/desktop ortamı — native kanal yok.
    }
  }

  /// Çağrı başlayınca/bitince servis tipini günceller. Servis çalışmıyorsa ya da medya
  /// değişmediyse native katmana gidilmez.
  Future<void> setCallMedia(KeepAliveMedia media) async {
    if (!_calisiyor || media == _media) return;
    _media = media;
    try {
      await _channel.invokeMethod<bool>('update', {'media': media.name});
      SafeLog.event('keepalive_media', {'media': media.name});
    } on PlatformException {
      SafeLog.event('keepalive_media_failed', {'media': media.name});
    } on MissingPluginException {
      // Test/desktop ortamı.
    }
  }

  /// Servisi durdurur ve kalıcı bildirimi kaldırır.
  Future<void> stop() async {
    if (!_calisiyor) return;
    _calisiyor = false;
    _media = KeepAliveMedia.none;
    try {
      await _channel.invokeMethod<bool>('stop');
      SafeLog.event('keepalive_stopped', const {});
    } on PlatformException {
      // Zaten durmuş olabilir — idempotent.
    } on MissingPluginException {
      // Test/desktop ortamı.
    }
  }
}
