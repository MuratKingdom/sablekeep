import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/webrtc/rtc_engine.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ICE ADAY TAMPONU (CONTRACT-ICE-BUFFER)
//
// ÜRETİMDE YAŞANAN HATA: Aranan tarafta WebRTC motoru YALNIZ kullanıcı çağrıyı
// kabul edince kurulur (`accept()` → `_startEngine`). Arayan ise adaylarını teklifin
// hemen ardından yollar. Gerçek ölçüm (gateway logu):
//
//   21:32:48.851  call_offer
//   21:32:48.928  ice_candidate ×2   ← arayanın adayları
//   21:32:48.936  ice_candidate ×2
//   21:32:51.719  call_answer        ← kullanıcı ~3 sn sonra kabul etti
//
// Eski kod `await _engine?.addRemoteCandidate(...)` diyordu: motor yokken aday
// SESSİZCE düşüyordu. Aranan tarafın elinde hiç uzak aday kalmıyor → iceTransportPolicy
// 'relay' olduğu için arayanın relay adresine TURN izni oluşturulamıyor → coturn gelen
// paketleri engelliyor → ICE asla tamamlanmıyor. İnsan her zaman bir an gecikmeyle
// kabul ettiği için çağrı HER SEFERİNDE "bağlanıyor"da kalıyordu.
//
// Bu dosya tamponu çiviler. Tampon kalkarsa çağrı sessizce çalışmaz hâle döner.
// ─────────────────────────────────────────────────────────────────────────────

void main() {
  group('RtcIceCandidate tel biçimi', () {
    test('encode → decode sdpMid ve sdpMLineIndex’i KORUR', () {
      const orijinal = RtcIceCandidate(
        'candidate:1 1 UDP 2130706431 203.0.113.10 49230 typ relay',
        sdpMid: '0',
        sdpMLineIndex: 0,
      );

      final geri = RtcIceCandidate.decodeFromWire(orijinal.encodeForWire());

      expect(geri.candidate, orijinal.candidate);
      expect(geri.sdpMid, '0');
      expect(geri.sdpMLineIndex, 0);
    });

    test('bozuk veri çökertmez (fail-safe)', () {
      expect(() => RtcIceCandidate.decodeFromWire('bu json degil'), returnsNormally);
      expect(() => RtcIceCandidate.decodeFromWire(''), returnsNormally);
    });
  });

  group('IceCandidateBuffer', () {
    test('motor yokken gelen adaylar TUTULUR, düşmez', () {
      final buffer = IceCandidateBuffer();

      buffer.add(const RtcIceCandidate('c1', sdpMid: '0', sdpMLineIndex: 0));
      buffer.add(const RtcIceCandidate('c2', sdpMid: '0', sdpMLineIndex: 0));

      expect(buffer.length, 2);
    });

    test('boşaltınca adaylar SIRAYLA döner ve tampon temizlenir', () {
      final buffer = IceCandidateBuffer();
      buffer.add(const RtcIceCandidate('c1'));
      buffer.add(const RtcIceCandidate('c2'));

      final cikan = buffer.drain();

      expect(cikan.map((c) => c.candidate).toList(), ['c1', 'c2']);
      expect(buffer.length, 0, reason: 'tampon boşaltıldıktan sonra temizlenmeli');
    });

    test('ikinci kez boşaltmak aynı adayları TEKRAR vermez', () {
      final buffer = IceCandidateBuffer();
      buffer.add(const RtcIceCandidate('c1'));

      buffer.drain();

      expect(buffer.drain(), isEmpty);
    });

    test('sınırsız büyümez — üst sınır aşılınca EN ESKİ düşer', () {
      final buffer = IceCandidateBuffer(maxSize: 3);

      for (var i = 1; i <= 5; i++) {
        buffer.add(RtcIceCandidate('c$i'));
      }

      // Bellek koruması: kötü niyetli/bozuk bir peer sonsuz aday yollayamaz.
      expect(buffer.length, 3);
      expect(buffer.drain().map((c) => c.candidate).toList(), ['c3', 'c4', 'c5']);
    });

    test('temizlemek tamponu boşaltır (çağrı sonlanınca iz kalmaz)', () {
      final buffer = IceCandidateBuffer();
      buffer.add(const RtcIceCandidate('c1'));

      buffer.clear();

      expect(buffer.length, 0);
    });
  });
}
