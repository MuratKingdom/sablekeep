import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/ws/token_gate_socket.dart';

PublicKeyBundle _peerBundle(PeerKeyBundle e) => PublicKeyBundle(
      e.identityPub,
      e.ephPub,
      identitySignPub: e.identitySignPub,
      ephPubSig: e.ephPubSig,
    );

void main() {
  group('Client E2EE (gerçek X25519 + XChaCha20-Poly1305 + Ed25519 auth)', () {
    test('A encrypt → B decrypt = "merhaba"', () async {
      final selfA = await SelfKeys.generate();
      final selfB = await SelfKeys.generate();
      final sa = await E2eeSession.derive(selfA, await selfB.publicBundle());
      final sb = await E2eeSession.derive(selfB, await selfA.publicBundle());

      final env = await sa.seal(
        const SealParams(roomId: 'r', senderId: 'A', epoch: 1, ts: 1000),
        'merhaba',
      );
      // envelope ct opak — plaintext sızmaz
      expect(env.ct.contains('merhaba'), isFalse);
      expect(await sb.open(env), 'merhaba');
    });

    test('yanlış peer key ile decrypt FAIL', () async {
      final selfA = await SelfKeys.generate();
      final selfB = await SelfKeys.generate();
      final selfC = await SelfKeys.generate();
      final sa = await E2eeSession.derive(selfA, await selfB.publicBundle());
      // C, A ile session türetir → A↔B mesajını çözemez.
      final scWrong = await E2eeSession.derive(selfC, await selfA.publicBundle());

      final env = await sa.seal(
          const SealParams(roomId: 'r', senderId: 'A', epoch: 1, ts: 1), 'gizli');
      expect(() => scWrong.open(env), throwsA(isA<DecryptError>()));
    });

    test('nonce replay reddedilir', () async {
      final selfA = await SelfKeys.generate();
      final selfB = await SelfKeys.generate();
      final sa = await E2eeSession.derive(selfA, await selfB.publicBundle());
      final sb = await E2eeSession.derive(selfB, await selfA.publicBundle());
      final env = await sa.seal(
          const SealParams(roomId: 'r', senderId: 'A', epoch: 1, ts: 1), 'x');
      expect(await sb.open(env), 'x');
      expect(() => sb.open(env), throwsA(isA<DecryptError>())); // replay
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // CONTRACT-C3: ephemeral kimlik-doğrulaması (MITM CRITICAL kapanışı).
  // ───────────────────────────────────────────────────────────────────────────
  group('CONTRACT-C3 ephemeral kimlik-doğrulaması', () {
    test('imzasız/geçersiz ephPubSig → derive CryptoError (unauthenticated)', () async {
      final selfA = await SelfKeys.generate();
      final selfB = await SelfKeys.generate();
      final good = await selfB.publicBundle();
      // Relay MITM: ephPub'ı değiştirir ama identitySignPub/ephPubSig'i olduğu gibi bırakır.
      final attackerEph = await ClientKeyPair.generate();
      final forged = PublicKeyBundle(
        good.identityPub,
        attackerEph.publicKey, // DEĞİŞTİRİLMİŞ ephemeral
        identitySignPub: good.identitySignPub,
        ephPubSig: good.ephPubSig, // eski ephPub'ın imzası → eşleşmez
      );
      expect(
        () => E2eeSession.derive(selfA, forged),
        throwsA(isA<CryptoError>()),
      );
    });

    test('boş imza materyali → derive fail-closed (unauthenticated)', () async {
      final selfA = await SelfKeys.generate();
      final selfB = await SelfKeys.generate();
      final b = await selfB.publicBundle();
      final unsigned = PublicKeyBundle(b.identityPub, b.ephPub,
          identitySignPub: '', ephPubSig: '');
      expect(() => E2eeSession.derive(selfA, unsigned), throwsA(isA<CryptoError>()));
    });

    test('all-zero / low-order shared secret reddedilir (libsodium fail-closed)', () async {
      final self = await SelfKeys.generate();
      final attackerSign = await SigningKeyPair.generate();
      // Düşük-mertebe X25519 noktası: 32 sıfır bayt → shared secret all-zero.
      final zeroPub = base64.encode(Uint8List(32));
      final sig = await attackerSign.signEphPub(zeroPub); // GEÇERLİ imza ama düşük-mertebe nokta
      final bundle = PublicKeyBundle(
        'PEER_ID_DIFFERENT',
        zeroPub,
        identitySignPub: attackerSign.publicKey,
        ephPubSig: sig,
      );
      expect(() => E2eeSession.derive(self, bundle), throwsA(isA<CryptoError>()));
    });
  });

  group('Mock WS key_bundle / peer_key_bundle akışı', () {
    test('A↔B key bundle exchange + ciphertext relay → B decrypt', () async {
      final a = MockTokenGateSocket('A');
      final b = MockTokenGateSocket('B');
      MockTokenGateSocket.connect(a, b);

      final aEvents = <ServerEvent>[];
      final bEvents = <ServerEvent>[];
      a.events.listen(aEvents.add);
      b.events.listen(bEvents.add);

      final selfA = await SelfKeys.generate();
      final selfB = await SelfKeys.generate();
      final bundleA = await selfA.publicBundle();
      final bundleB = await selfB.publicBundle();

      // 5-8: key_bundle exchange (CONTRACT-C3: imzalı ephemeral)
      a.sendKeyBundle(
        roomId: 'r',
        identityPub: bundleA.identityPub,
        ephPub: bundleA.ephPub,
        identitySignPub: bundleA.identitySignPub,
        ephPubSig: bundleA.ephPubSig,
      );
      b.sendKeyBundle(
        roomId: 'r',
        identityPub: bundleB.identityPub,
        ephPub: bundleB.ephPub,
        identitySignPub: bundleB.identitySignPub,
        ephPubSig: bundleB.ephPubSig,
      );
      await pumpEventQueue();

      final aPeer = aEvents.whereType<PeerKeyBundle>().single;
      final bPeer = bEvents.whereType<PeerKeyBundle>().single;
      expect(aPeer.identityPub, bundleB.identityPub);
      expect(bPeer.identityPub, bundleA.identityPub);

      // 9-10: session derive (imza doğrulaması dahil)
      final sa = await E2eeSession.derive(selfA, _peerBundle(aPeer));
      final sb = await E2eeSession.derive(selfB, _peerBundle(bPeer));

      // 11-13: A encrypt → relay → B decrypt
      final env = await sa.seal(
          const SealParams(roomId: 'r', senderId: 'A', epoch: 1, ts: 2000), 'selam B');
      a.sendMsg(env);
      await pumpEventQueue();

      final relayed = bEvents.whereType<MsgIn>().single;
      expect(relayed.env.ct, env.ct); // opak, değişmedi
      expect(await sb.open(relayed.env), 'selam B');

      await a.close();
      await b.close();
    });
  });
}
