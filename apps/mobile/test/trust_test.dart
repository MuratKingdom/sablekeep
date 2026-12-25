import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/security/trust_status_ui.dart';

void main() {
  group('Trust status UI mapping', () {
    test('unverified/verified/changed → doğru banner', () {
      expect(trustBanner(TrustStatus.unverified).label, 'Unverified secure session');
      expect(trustBanner(TrustStatus.unverified).isBlocking, isFalse);
      expect(trustBanner(TrustStatus.verified).label, 'Verified secure session');
      expect(trustBanner(TrustStatus.verified).isBlocking, isFalse);
      expect(trustBanner(TrustStatus.changed).label, contains('changed'));
      expect(trustBanner(TrustStatus.changed).isBlocking, isTrue); // bloklayıcı
    });
  });

  group('Fingerprint + safety number', () {
    test('aynı pub → aynı fingerprint; farklı → farklı', () async {
      final a = await ClientKeyPair.generate();
      final b = await ClientKeyPair.generate();
      expect(await fingerprintIdentity(a.publicKey), await fingerprintIdentity(a.publicKey));
      expect(await fingerprintIdentity(a.publicKey), isNot(await fingerprintIdentity(b.publicKey)));
    });

    test('A ve B aynı 60 haneli safety number üretir', () async {
      final a = await ClientKeyPair.generate();
      final b = await ClientKeyPair.generate();
      final fromA = await createSafetyNumber(a.publicKey, b.publicKey, 'room1');
      final fromB = await createSafetyNumber(b.publicKey, a.publicKey, 'room1');
      expect(fromA, fromB);
      expect(fromA.replaceAll(' ', '').length, 60);
      expect(RegExp(r'^\d{60}$').hasMatch(fromA.replaceAll(' ', '')), isTrue);
    });
  });

  group('Key change detection', () {
    test('peer identity değişimi → changed (otomatik trust YOK)', () async {
      final store = TrustStore();
      final p1 = await ClientKeyPair.generate();
      final p2 = await ClientKeyPair.generate();
      final first = await store.observe('peerA', p1.publicKey, 1000);
      expect(first.firstSeen, isTrue);
      expect(first.status, TrustStatus.unverified);

      store.markVerified('peerA', 1100);
      final changed = await store.observe('peerA', p2.publicKey, 2000);
      expect(changed.changed, isTrue);
      expect(changed.status, TrustStatus.changed);
      expect(store.get('peerA')!.status, TrustStatus.changed);
    });
  });

  group('Trust kalıcılık (restart sonrası cross-session key-change tespiti)', () {
    test('persistence adaptörü ile: observe → restore(yeni store) → değişim yakalanır', () async {
      final persistence = InMemoryTrustPersistence();
      final p1 = await ClientKeyPair.generate();
      final p2 = await ClientKeyPair.generate();

      final store1 = TrustStore(persistence: persistence);
      final first = await store1.observe('peerA', p1.publicKey, 1000);
      expect(first.firstSeen, isTrue);
      store1.markVerified('peerA', 1100);
      await pumpEventQueue(); // markVerified persist (fire-and-forget) tamamlansın

      // "Restart": yeni store AYNI kalıcı depodan geri yükler → TOFU devamlılığı.
      final store2 = TrustStore(persistence: persistence);
      await store2.restore();
      expect(store2.get('peerA'), isNotNull);
      expect(store2.get('peerA')!.status, TrustStatus.verified);

      // Restart SONRASI farklı identity → key-change yakalanır (bellek-içi store bunu kaçırırdı).
      final changed = await store2.observe('peerA', p2.publicKey, 2000);
      expect(changed.changed, isTrue);
      expect(changed.status, TrustStatus.changed);
    });

    test('persistence YOK → session-scoped: yeni store restart\'ta boş', () async {
      final store1 = TrustStore();
      final p1 = await ClientKeyPair.generate();
      await store1.observe('peerA', p1.publicKey, 1000);
      final store2 = TrustStore();
      await store2.restore(); // no-op (adaptör yok)
      expect(store2.get('peerA'), isNull);
    });
  });
}
