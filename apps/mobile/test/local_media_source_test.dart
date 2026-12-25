import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/webrtc/local_media_source.dart';

// MESH'İN ÖN KOŞULU: kamera/mikrofon TEK KEZ açılır.
//
// Grup çağrısında peer başına bir PeerConnection kurulur. Her biri kendi getUserMedia'sını
// çağırsaydı kamera N kez açılmaya çalışılırdı — Android'de kamera ÖZEL kaynaktır, ikinci
// açılış başarısız olur ve görüntülü grup çağrısı hiç kurulamaz.

class _SahteAkis {
  _SahteAkis(this.id, this.video);
  final int id;
  final bool video;
}

class _Fabrika {
  int acilis = 0;
  int kapanis = 0;
  final List<bool> videoTalepleri = [];

  Future<_SahteAkis> ac({required bool video}) async {
    acilis++;
    videoTalepleri.add(video);
    return _SahteAkis(acilis, video);
  }

  Future<void> kapat(_SahteAkis s) async {
    kapanis++;
  }
}

LocalMediaSource<_SahteAkis> _kaynak(_Fabrika f) =>
    LocalMediaSource<_SahteAkis>(open: f.ac, close: f.kapat);

void main() {
  group('LocalMediaSource', () {
    test('BEŞ peer aynı akışı paylaşır — kamera YALNIZ BİR KEZ açılır', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);

      final akislar = <_SahteAkis>[];
      for (var i = 0; i < 5; i++) {
        akislar.add(await kaynak.acquire(video: true));
      }

      expect(f.acilis, 1, reason: 'kamera birden fazla kez açılmaya çalışıldı');
      expect(akislar.every((a) => identical(a, akislar.first)), isTrue);
      expect(kaynak.refCount, 5);
    });

    test('eşzamanlı acquire çağrıları da TEK açılışı paylaşır', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);

      await Future.wait([
        kaynak.acquire(video: false),
        kaynak.acquire(video: false),
        kaynak.acquire(video: false),
      ]);

      expect(f.acilis, 1);
      expect(kaynak.refCount, 3);
    });

    test('SON kullanan bırakınca kaynak gerçekten kapanır (kamera ışığı sönmeli)', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);
      await kaynak.acquire(video: true);
      await kaynak.acquire(video: true);

      await kaynak.release();
      expect(f.kapanis, 0, reason: 'hâlâ kullanan varken kapandı');
      expect(kaynak.isOpen, isTrue);

      await kaynak.release();
      expect(f.kapanis, 1, reason: 'son kullanan bırakınca kapanmadı');
      expect(kaynak.isOpen, isFalse);
    });

    test('fazladan release güvenlidir (idempotent)', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);
      await kaynak.acquire(video: false);
      await kaynak.release();

      await kaynak.release();
      await kaynak.release();

      expect(kaynak.refCount, 0);
      expect(f.kapanis, 1, reason: 'fazladan release ikinci kez kapattı');
    });

    test('KİMSE TUTMUYORKEN sesliden videoya yükseltilir (yeniden açılır)', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);

      await kaynak.acquire(video: false);
      expect(kaynak.hasVideo, isFalse);
      await kaynak.release(); // tutan kalmadı → yükseltme güvenli

      await kaynak.acquire(video: true);

      expect(kaynak.hasVideo, isTrue);
      expect(f.videoTalepleri, [false, true]);
      expect(f.kapanis, 1, reason: 'eski sesli akış kapatılmadan yenisi açıldı');
    });

    test('TUTAN VARKEN yükseltme REDDEDİLİR (canlı track sessizce öldürülmez)',
        () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);

      // Bir motor sesli akışı almış ve peer bağlantısına eklemiş durumda.
      await kaynak.acquire(video: false);

      // İkinci motor video isterse eski akışı kapatmak, ilk motorun CANLI
      // gönderim track'ini durdurmak demektir — bu sessizce olmamalı.
      await expectLater(
        kaynak.acquire(video: true),
        throwsA(isA<StateError>()),
      );

      expect(f.kapanis, 0, reason: 'canlı akış kapatıldı — peer medyası kesilirdi');
      expect(kaynak.isOpen, isTrue, reason: 'mevcut akış korunmalı');
      expect(kaynak.hasVideo, isFalse);
      expect(kaynak.refCount, 1, reason: 'başarısız acquire sayacı bozmamalı');
    });

    test('VİDEO açıkken ses istenirse yeniden açılmaz (mevcut akış yeterli)', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);
      await kaynak.acquire(video: true);

      await kaynak.acquire(video: false);

      expect(f.acilis, 1, reason: 'gereksiz yere yeniden açıldı');
      expect(kaynak.hasVideo, isTrue);
    });

    test('disposeAll sayaç ne olursa olsun kapatır (çağrı toptan bitti)', () async {
      final f = _Fabrika();
      final kaynak = _kaynak(f);
      await kaynak.acquire(video: true);
      await kaynak.acquire(video: true);
      await kaynak.acquire(video: true);

      await kaynak.disposeAll();

      expect(kaynak.refCount, 0);
      expect(kaynak.isOpen, isFalse);
      expect(f.kapanis, 1);
    });
  });
}
