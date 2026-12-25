import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/webrtc/peer_session.dart';
import 'package:tokengate_mobile/core/webrtc/rtc_engine.dart';

// PEER İZOLASYONU — mesh'in temel güvencesi.
//
// Grup çağrısında her peer bağımsızdır: biri düşerse diğerleri sürer, birinin ICE'ı
// gecikirse diğeri beklemez, birinin adayları ASLA diğerinin bağlantısına uygulanmaz.
// Tek bir `_engine` + tek `_remoteDescriptionSet` alanıyla bu izolasyon kurulamaz.

void main() {
  group('PeerSession — ICE izolasyonu', () {
    test('uzak açıklama YOKKEN gelen adaylar TAMPONLANIR (düşmez)', () async {
      final motor = FakeRtcEngine();
      final s = PeerSession(peerId: 'B', engine: motor);

      await s.addRemoteCandidate(const RtcIceCandidate('c1'));
      await s.addRemoteCandidate(const RtcIceCandidate('c2'));

      expect(motor.addedRemoteCandidates, isEmpty, reason: 'hazır değilken motora uygulandı');
      expect(s.pendingCandidates.length, 2);
    });

    test('uzak açıklama uygulanınca bekleyenler SIRAYLA motora aktarılır', () async {
      final motor = FakeRtcEngine();
      final s = PeerSession(peerId: 'B', engine: motor);
      await s.addRemoteCandidate(const RtcIceCandidate('c1'));
      await s.addRemoteCandidate(const RtcIceCandidate('c2'));

      await s.flushPendingCandidates();

      expect(motor.addedRemoteCandidates.map((c) => c.candidate).toList(), ['c1', 'c2']);
      expect(s.pendingCandidates.length, 0);
    });

    test('hazır olduktan SONRA gelen aday doğrudan uygulanır (tamponlanmaz)', () async {
      final motor = FakeRtcEngine();
      final s = PeerSession(peerId: 'B', engine: motor);
      await s.flushPendingCandidates();

      await s.addRemoteCandidate(const RtcIceCandidate('c3'));

      expect(motor.addedRemoteCandidates.map((c) => c.candidate).toList(), ['c3']);
      expect(s.pendingCandidates.length, 0);
    });

    test('İKİ PEER birbirinin adaylarını GÖRMEZ (çapraz uygulama yok)', () async {
      final motorB = FakeRtcEngine();
      final motorC = FakeRtcEngine();
      final sB = PeerSession(peerId: 'B', engine: motorB);
      final sC = PeerSession(peerId: 'C', engine: motorC);

      await sB.addRemoteCandidate(const RtcIceCandidate('B_icin'));
      await sC.addRemoteCandidate(const RtcIceCandidate('C_icin'));
      await sB.flushPendingCandidates();
      await sC.flushPendingCandidates();

      expect(motorB.addedRemoteCandidates.map((c) => c.candidate).toList(), ['B_icin']);
      expect(motorC.addedRemoteCandidates.map((c) => c.candidate).toList(), ['C_icin']);
    });
  });

  group('PeerSession — yaşam döngüsü', () {
    test('dispose motoru kapatır ve bekleyen adayları SİLER (ephemeral)', () async {
      final motor = FakeRtcEngine();
      final s = PeerSession(peerId: 'B', engine: motor);
      await s.addRemoteCandidate(const RtcIceCandidate('c1'));

      await s.dispose();

      expect(s.isDisposed, isTrue);
      expect(s.pendingCandidates.length, 0, reason: 'çağrıdan iz kaldı');
      expect(motor.calls, contains('dispose'));
    });

    test('dispose IDEMPOTENT — ikinci çağrı motoru tekrar kapatmaz', () async {
      final motor = FakeRtcEngine();
      final s = PeerSession(peerId: 'B', engine: motor);

      await s.dispose();
      await s.dispose();

      expect(motor.calls.where((c) => c == 'dispose').length, 1);
    });

    test('dispose SONRASI gelen aday YOK SAYILIR (kapanmış bağlantıya uygulanmaz)', () async {
      final motor = FakeRtcEngine();
      final s = PeerSession(peerId: 'B', engine: motor);
      await s.flushPendingCandidates();
      await s.dispose();

      await s.addRemoteCandidate(const RtcIceCandidate('gec_kalan'));

      expect(motor.addedRemoteCandidates, isEmpty);
    });

    test('BİR peer düşünce DİĞERİ etkilenmez (mesh dayanıklılığı)', () async {
      final motorB = FakeRtcEngine();
      final motorC = FakeRtcEngine();
      final sB = PeerSession(peerId: 'B', engine: motorB);
      final sC = PeerSession(peerId: 'C', engine: motorC);
      await sC.flushPendingCandidates();

      await sB.dispose();

      expect(sC.isDisposed, isFalse);
      await sC.addRemoteCandidate(const RtcIceCandidate('hala_calisiyor'));
      expect(motorC.addedRemoteCandidates.length, 1);
      expect(motorC.calls, isNot(contains('dispose')));
    });
  });
}
