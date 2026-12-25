import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/webrtc/call_roster.dart';

// MESH ÇAĞRISININ MANTIK ÇEKİRDEĞİ.
//
// İki zor problem burada çözülür:
//  1. GLARE: iki taraf aynı anda teklif ederse iki bağlantı kurulur ve ikisi de bozulur.
//  2. KAPASİTE: mesh yükü katılımcı sayısıyla artar; sınır aşılırsa hiçbiri düzgün çalışmaz.
//
// Her ikisi de merkezî koordinasyon OLMADAN, her cihazın aynı sonuca varacağı
// deterministik kurallarla çözülür.

void main() {
  group('CallRoster — glare (teklif yönü)', () {
    test('memberId sözlük sırasında KÜÇÜK olan taraf teklif eder', () {
      final a = CallRoster(selfMemberId: 'aaa', maxParticipants: 6);
      final b = CallRoster(selfMemberId: 'bbb', maxParticipants: 6);

      expect(a.shouldOfferTo('bbb'), isTrue);
      expect(b.shouldOfferTo('aaa'), isFalse);
    });

    test('KARŞILIKLI TUTARLI: iki cihaz da aynı sonuca varır (tam olarak biri teklif eder)', () {
      // Gerçek UUID benzeri kimliklerle rastgele çiftler.
      const kimlikler = [
        'm_0f2c', 'm_9a1b', 'm_3d7e', 'm_c001', 'm_5555', 'm_ffff', 'm_0001',
      ];

      for (final x in kimlikler) {
        for (final y in kimlikler) {
          if (x == y) continue;
          final rx = CallRoster(selfMemberId: x, maxParticipants: 6);
          final ry = CallRoster(selfMemberId: y, maxParticipants: 6);

          // TAM OLARAK biri teklif etmeli — ikisi de değil, hiçbiri değil.
          final ikisiDe = rx.shouldOfferTo(y) && ry.shouldOfferTo(x);
          final hicbiri = !rx.shouldOfferTo(y) && !ry.shouldOfferTo(x);
          expect(ikisiDe, isFalse, reason: '$x ve $y aynı anda teklif eder (glare)');
          expect(hicbiri, isFalse, reason: '$x ve $y birbirini bekler (kilitlenme)');
        }
      }
    });

    test('peersToOffer yalnız teklif edilecekleri verir', () {
      final r = CallRoster(selfMemberId: 'm_5000', maxParticipants: 6);
      r.add('m_1000'); // bizden küçük → O teklif eder
      r.add('m_9000'); // bizden büyük → BİZ teklif ederiz
      r.add('m_7000'); // bizden büyük → BİZ teklif ederiz

      expect(r.peersToOffer, {'m_9000', 'm_7000'});
    });
  });

  group('CallRoster — kapasite', () {
    test('sesli çağrıda 6. kişiye kadar kabul, 7. REDDEDİLİR', () {
      final r = CallRoster(selfMemberId: 'self', maxParticipants: 6);

      // Kendisi + 5 peer = 6 kişi.
      for (var i = 0; i < 5; i++) {
        expect(r.add('peer$i'), isTrue, reason: '${i + 2}. kişi reddedildi');
      }
      expect(r.participantCount, 6);

      expect(r.add('fazlalik'), isFalse, reason: '7. kişi kabul edildi — sınır delindi');
      expect(r.participantCount, 6);
    });

    test('görüntülü çağrıda sınır 4 (video encoder darboğazı daha erken dolar)', () {
      final r = CallRoster(selfMemberId: 'self', maxParticipants: 4);

      for (var i = 0; i < 3; i++) {
        expect(r.add('peer$i'), isTrue);
      }
      expect(r.add('fazlalik'), isFalse);
      expect(r.participantCount, 4);
    });

    test('kapasite dolu peer SESSİZCE yutulmaz — add false döner (çağıran busy yanıtlar)', () {
      final r = CallRoster(selfMemberId: 'self', maxParticipants: 2);
      r.add('peer1');

      final sonuc = r.add('peer2');

      expect(sonuc, isFalse);
      expect(r.contains('peer2'), isFalse);
    });

    test('biri ayrılınca YER AÇILIR (kalanların çağrısı sürer)', () {
      final r = CallRoster(selfMemberId: 'self', maxParticipants: 3);
      r.add('a');
      r.add('b');
      expect(r.hasRoom, isFalse);

      r.remove('a');

      expect(r.hasRoom, isTrue);
      expect(r.add('c'), isTrue);
      expect(r.peers, {'b', 'c'}, reason: 'ayrılan peer kalanları etkilememeli');
    });
  });

  group('CallRoster — kenar durumlar', () {
    test('kendini ekleyemez', () {
      final r = CallRoster(selfMemberId: 'self', maxParticipants: 6);
      expect(r.add('self'), isFalse);
      expect(r.peers, isEmpty);
    });

    test('aynı peer iki kez eklenince ÇİFTLENMEZ (idempotent)', () {
      final r = CallRoster(selfMemberId: 'self', maxParticipants: 6);
      r.add('a');
      r.add('a');
      expect(r.peers.length, 1);
      expect(r.participantCount, 2);
    });

    test('1:1 mesh’in N=2 özel hali — ayrı kod yolu yok', () {
      final r = CallRoster(selfMemberId: 'aaa', maxParticipants: 6);
      r.add('bbb');

      expect(r.participantCount, 2);
      expect(r.peersToOffer, {'bbb'});
    });
  });

  group('CallLimitsMobile', () {
    test('video sınırı ses sınırından DÜŞÜK', () {
      expect(CallLimitsMobile.maxVideoParticipants,
          lessThan(CallLimitsMobile.maxAudioParticipants));
    });

    test('limitFor medya türüne göre doğru değeri verir', () {
      expect(CallLimitsMobile.limitFor(video: false), CallLimitsMobile.maxAudioParticipants);
      expect(CallLimitsMobile.limitFor(video: true), CallLimitsMobile.maxVideoParticipants);
    });

    // Sunucudaki packages/shared/src/call-limits.ts ile AYNI olmalı. Kayarsa UI
    // kullanıcıya yanlış söz verir; bu test kaymayı yakalar.
    test('paylaşılan sabitlerle PARİTE (ses 6 / video 4)', () {
      expect(CallLimitsMobile.maxAudioParticipants, 6);
      expect(CallLimitsMobile.maxVideoParticipants, 4);
    });
  });
}
