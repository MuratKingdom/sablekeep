import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/notify/keep_alive.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Faz 6.26 — ÖN-PLAN SERVİSİ (kalıcı bildirim).
//
// Servis oturum boyunca süreci canlı tutar; FCM YOK (Google'a metadata sızmasın).
// Bedeli kalıcı bildirim olduğu için ODADAN ÇIKINCA DURMASI kritik: gizlilik odaklı
// bir üründe "kapattım sandım ama arka planda duruyormuş" kabul edilemez.
// ─────────────────────────────────────────────────────────────────────────────
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kanal = MethodChannel('tokengate/keepalive_test');
  late List<String> cagrilar;
  late List<Object?> argumanlar;

  void kanalKur({bool patlat = false}) {
    cagrilar = [];
    argumanlar = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (call) async {
      cagrilar.add(call.method);
      argumanlar.add(call.arguments);
      if (patlat) {
        throw PlatformException(code: 'denied', message: 'izin yok');
      }
      return true;
    });
  }

  test('start servisi başlatır, stop DURDURUR (bildirim kalıcı kalmaz)', () async {
    kanalKur();
    final k = SessionKeepAlive(channel: kanal);

    await k.start();
    expect(k.isRunning, isTrue);
    expect(cagrilar, ['start']);

    await k.stop();
    expect(k.isRunning, isFalse);
    expect(cagrilar, ['start', 'stop'],
        reason: 'servis durdurulmazsa kalıcı bildirim ekranda asılı kalır');
  });

  test('tekrarlı start tek servis başlatır (bildirim çoğalmaz)', () async {
    kanalKur();
    final k = SessionKeepAlive(channel: kanal);

    await k.start();
    await k.start();
    await k.start();

    expect(cagrilar, ['start']);
  });

  test('başlatılmamışken stop çağrısı native katmanı rahatsız etmez', () async {
    kanalKur();
    final k = SessionKeepAlive(channel: kanal);

    await k.stop();

    expect(cagrilar, isEmpty);
    expect(k.isRunning, isFalse);
  });

  test('platform reddederse uygulama ÇÖKMEZ (arka plan garantisi olmadan sürer)',
      () async {
    kanalKur(patlat: true);
    final k = SessionKeepAlive(channel: kanal);

    await expectLater(k.start(), completes);
    expect(k.isRunning, isFalse,
        reason: 'başlatılamadıysa çalışıyor gibi davranmak yanıltıcı olur');
  });

  test('native kanal YOKKEN (test/desktop) sessizce geçilir', () async {
    // Hiçbir mock kurulmaz → MissingPluginException.
    final k = SessionKeepAlive(channel: const MethodChannel('tokengate/keepalive_yok'));
    await expectLater(k.start(), completes);
    await expectLater(k.stop(), completes);
  });

  // AUDIT_2026-10-05 B5 — çağrı sırasında servis mikrofon/kamera tipine geçmeli; yoksa
  // Android 11+ arka plana geçince mikrofon/kamerayı keser (ses gider, görüntü kararır).
  group('çağrı medyası (foreground service tipi)', () {
    test('start bildirim metnini (kullanıcının dili) native katmana iletir', () async {
      kanalKur();
      final k = SessionKeepAlive(channel: kanal);
      await k.start(title: 'Sablekeep', text: 'Secure session open', channel: 'Session');
      expect(argumanlar.single,
          {'title': 'Sablekeep', 'text': 'Secure session open', 'channel': 'Session', 'media': 'none'});
    });

    test('çağrı başlayınca tip güncellenir, bitince geri döner', () async {
      kanalKur();
      final k = SessionKeepAlive(channel: kanal);
      await k.start(title: 't', text: 'x');
      await k.setCallMedia(KeepAliveMedia.video);
      await k.setCallMedia(KeepAliveMedia.none);
      expect(cagrilar, ['start', 'update', 'update']);
      expect(argumanlar[1], {'media': 'video'});
      expect(argumanlar[2], {'media': 'none'});
    });

    test('aynı medya tekrar bildirilirse native çağrı yapılmaz', () async {
      kanalKur();
      final k = SessionKeepAlive(channel: kanal);
      await k.start(title: 't', text: 'x');
      await k.setCallMedia(KeepAliveMedia.audio);
      await k.setCallMedia(KeepAliveMedia.audio);
      expect(cagrilar, ['start', 'update']);
    });

    test('servis çalışmıyorsa güncelleme gönderilmez', () async {
      kanalKur();
      final k = SessionKeepAlive(channel: kanal);
      await k.setCallMedia(KeepAliveMedia.audio);
      expect(cagrilar, isEmpty);
    });
  });
}
