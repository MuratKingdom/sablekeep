import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/crypto/group_replay_guard.dart';
import 'package:tokengate_mobile/core/crypto/group_sender_key.dart';
import 'package:tokengate_mobile/core/session/message_codec.dart';

// Faz 6.18 — sender-keys grup E2EE birim testleri.
void main() {
  const p = SealParams(roomId: 'r1', senderId: 'owner', epoch: 1, ts: 1700);
  late SigningKeyPair owner;
  setUpAll(() async {
    owner = await SigningKeyPair.generate();
  });

  group('sealGroup / openGroup', () {
    test('roundtrip: aynı sender key → düz metin geri', () async {
      final sk = await SenderKeyState.generate(1);
      final env = await sealGroup(sk, p, 'grup mesajı', signer: owner);
      expect(env.alg, groupCipherAlg);
      expect(env.epoch, 1);
      expect(await openGroup(sk, env, signerPub: owner.publicKey), 'grup mesajı');
    });

    test('yanlış sender key → DecryptError (fail-closed)', () async {
      final sk = await SenderKeyState.generate(1);
      final other = await SenderKeyState.generate(1);
      final env = await sealGroup(sk, p, 'gizli', signer: owner);
      expect(() => openGroup(other, env, signerPub: owner.publicKey), throwsA(isA<DecryptError>()));
    });

    test('epoch uyuşmazlığı → DecryptError (rotasyon sonrası eski/yeni karışmaz)', () async {
      final e1 = await SenderKeyState.generate(1);
      final env = await sealGroup(e1, p, 'epoch1 mesajı', signer: owner);
      // Aynı ham anahtar ama epoch 2 gibi davranırsa AAD değişir → reddedilir.
      final e2 = SenderKeyState.fromBytes(2, e1.key);
      expect(() => openGroup(e2, env, signerPub: owner.publicKey), throwsA(isA<DecryptError>()));
    });

    test('tamper edilmiş ct → DecryptError', () async {
      final sk = await SenderKeyState.generate(1);
      final env = await sealGroup(sk, p, 'bütünlük', signer: owner);
      final ctBytes = base64.decode(env.ct);
      ctBytes[ctBytes.length - 1] ^= 0xff;
      final tampered = CryptoEnvelope(
        v: env.v,
        roomId: env.roomId,
        senderId: env.senderId,
        epoch: env.epoch,
        alg: env.alg,
        nonce: env.nonce,
        ct: base64.encode(ctBytes),
        ad: env.ad,
        ts: env.ts,
      );
      expect(() => openGroup(sk, tampered, signerPub: owner.publicKey), throwsA(isA<DecryptError>()));
    });

    test('AAD senderId\'ye bağlı: farklı gönderen kimliği reddedilir', () async {
      final sk = await SenderKeyState.generate(1);
      final env = await sealGroup(sk, p, 'kimlik bağlı', signer: owner);
      final spoofed = CryptoEnvelope(
        v: env.v,
        roomId: env.roomId,
        senderId: 'baskasi', // AAD roomId|epoch|senderId|ts → uyuşmaz
        epoch: env.epoch,
        alg: env.alg,
        nonce: env.nonce,
        ct: env.ct,
        ad: env.ad,
        ts: env.ts,
      );
      expect(() => openGroup(sk, spoofed, signerPub: owner.publicKey), throwsA(isA<DecryptError>()));
    });
  });

  // AUDIT_2026-10-05 B2 — sender key odadaki HER üyede vardır. İmza olmadan bir üye, başkasının
  // senderId'siyle geçerli bir zarf üretebiliyordu (oda sahibi dahil). Artık her grup zarfı
  // gönderenin uzun ömürlü Ed25519 kimlik anahtarıyla imzalı; alıcı TrustStore'daki anahtarla doğrular.
  group('gönderen kimlik doğrulaması (imza)', () {
    test('sender key\'i bilen başka üye, owner adına zarf ÜRETEMEZ', () async {
      final sk = await SenderKeyState.generate(1);
      final mallory = await SigningKeyPair.generate();
      // Mallory owner'ın sender key'ine sahip (dağıtım gereği) ve senderId='owner' yazıyor,
      // ama owner'ın imza anahtarına sahip değil → kendi anahtarıyla imzalar.
      final forged = await sealGroup(sk, p, 'ben owner\'ım', signer: mallory);
      expect(() => openGroup(sk, forged, signerPub: owner.publicKey),
          throwsA(isA<DecryptError>()));
    });

    test('doğru gönderen anahtarıyla imzalı zarf açılır', () async {
      final sk = await SenderKeyState.generate(1);
      final env = await sealGroup(sk, p, 'imzalı', signer: owner);
      expect(await openGroup(sk, env, signerPub: owner.publicKey), 'imzalı');
    });

    test('imzasız (eski format) iç yük reddedilir — imzayı düşürerek atlatma yok', () async {
      final sk = await SenderKeyState.generate(1);
      final legacy = await debugSealGroupUnsigned(sk, p, 'imzasız');
      expect(() => openGroup(sk, legacy, signerPub: owner.publicKey),
          throwsA(isA<DecryptError>()));
    });
  });

  group('GroupReplayGuard', () {
    test('aynı (gönderen, epoch, nonce) ikinci kez kabul edilmez', () {
      final g = GroupReplayGuard();
      expect(g.accept('a', 1, 'n1', 100), isTrue);
      expect(g.accept('a', 1, 'n1', 100), isFalse);
    });

    test('farklı gönderen / epoch / nonce bağımsızdır', () {
      final g = GroupReplayGuard();
      expect(g.accept('a', 1, 'n1', 100), isTrue);
      expect(g.accept('b', 1, 'n1', 100), isTrue);
      expect(g.accept('a', 2, 'n1', 100), isTrue);
      expect(g.accept('a', 1, 'n2', 100), isTrue);
    });

    test('bellek sınırlı; pencereden düşen eski zarflar ts tabanıyla yine reddedilir', () {
      final g = GroupReplayGuard(maxPerSender: 3);
      for (var i = 1; i <= 5; i++) {
        expect(g.accept('a', 1, 'n$i', i), isTrue);
      }
      expect(g.trackedFor('a', 1), 3); // sınır aşılmaz
      // n1 (ts=1) pencereden düştü; tekrar oynatılırsa ts tabanının altında kalır → red.
      expect(g.accept('a', 1, 'n1', 1), isFalse);
      // Yeni ts'li yeni nonce hâlâ kabul.
      expect(g.accept('a', 1, 'n6', 6), isTrue);
    });

    test('forget(gönderen) o üyenin durumunu temizler', () {
      final g = GroupReplayGuard();
      g.accept('a', 1, 'n1', 100);
      g.forget('a');
      expect(g.trackedFor('a', 1), 0);
    });
  });

  group('sender key dağıtım codec', () {
    test('encode → decode roundtrip', () {
      final d = decodeMessage(encodeSenderKeyMessage(3, 'a2V5QjY0'));
      expect(d, isA<SenderKeyPayload>());
      expect((d as SenderKeyPayload).epoch, 3);
      expect(d.keyB64, 'a2V5QjY0');
    });

    test('policy maxMembers taşır (guest grup modunu öğrenir)', () {
      final d = decodeMessage(encodePolicyMessage(maxMembers: 50));
      expect((d as PolicyPayload).maxMembers, 50);
    });

    test('şema-dışı sender_key → düz metin (kırılmaz)', () {
      final d = decodeMessage('{"v":1,"kind":"sender_key","epoch":0}');
      expect(d, isA<TextPayload>());
    });
  });

  test('SenderKeyState.fromBytes: geçersiz uzunluk → CryptoError', () {
    expect(() => SenderKeyState.fromBytes(1, Uint8List(16)),
        throwsA(isA<CryptoError>()));
  });

  test('100 üyeli grup: mesaj başına TEK şifreleme (O(1) ölçek kanıtı)', () async {
    // Sender-keys'in özü: gönderen bir kez şifreler, herkes aynı ct'yi açar.
    // 100 alıcı için 100 ayrı seal DEĞİL — tek seal, 100 open.
    final ownerSk = await SenderKeyState.generate(1);
    final env = await sealGroup(ownerSk, p, '100 kişiye tek yayın', signer: owner); // 1 şifreleme
    // 100 "üye" aynı sender key kopyasıyla açar (dağıtım pairwise ile yapıldı varsayımı).
    for (var i = 0; i < 100; i++) {
      final copy = SenderKeyState.fromBytes(ownerSk.epoch, ownerSk.key);
      expect(await openGroup(copy, env, signerPub: owner.publicKey), '100 kişiye tek yayın');
    }
  });
}
