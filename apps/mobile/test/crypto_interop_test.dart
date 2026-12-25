import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';

// ─────────────────────────────────────────────────────────────────────────────
// TG-WIRE-V1 Flutter ↔ TypeScript interop. Vektörler: docs/CRYPTO_INTEROP_TEST_VECTORS.md
// TEST-ONLY private key'ler — gerçek secret DEĞİL, sabit seed'lerden türetilmiş fixture.
// TS karşılığı: packages/client-crypto/test/interop.test.ts (aynı vektörler).
// ─────────────────────────────────────────────────────────────────────────────
class _V {
  static const idAPub = 'CtzXZktRIuPV1jxYViYfDHpfZPzCNHoh0BE6vauO2UA=';
  static const idBPub = '3qvioHwN+tPj9Ob6OCTBAp98Q0RMXxa8ZPQcgtSjfnY=';
  static const ephAPub = 'Ptq7A42FE01qIPkkrKQaAqDXr/UDNj+HNWr5RDTXRnA=';
  static const ephASec = 'ZZeiqngL69LnkD02uddrrTHf3HVUtI73pPL6L5t7jS0=';
  static const ephBPub = 'oJv4n4UGHu8+fjzWVGmShAuUHUOnYeYcabr6RD025gg=';
  static const ephBSec = 'zaRhb4s4QMKEOOvu+PNgklMUc5HaWCwIgfRzXrN3MJE=';
  static const roomId = 'room-interop-1';
  static const epoch = 1;
  static const senderId = 'A';
  static const ts = 1700000000000;
  static const plaintext = 'merhaba';
  static const nonceB64 = 'AwoRGB8mLTQ7QklQV15lbHN6gYiPlp2k';
  static const expectedEnvelope = <String, dynamic>{
    'v': 1,
    'roomId': 'room-interop-1',
    'senderId': 'A',
    'epoch': 1,
    'alg': 'x25519-xchacha20poly1305',
    'ephPub': 'Ptq7A42FE01qIPkkrKQaAqDXr/UDNj+HNWr5RDTXRnA=',
    'nonce': 'AwoRGB8mLTQ7QklQV15lbHN6gYiPlp2k',
    'ct': '3+KP2wJHvPrM/0hCf8IbwoJAEWaIqvM=',
    'ad': 'cm9vbS1pbnRlcm9wLTF8MXxBfDE3MDAwMDAwMDAwMDA=',
    'ts': 1700000000000,
  };
}

// CONTRACT-C3: derive artık imzalı ephemeral ister. Ed25519 signing key'leri fixture-local
// üretilir (KDF/envelope vektörlerini ETKİLEMEZ — imza envelope'a girmez, yalnız ephemeral'ı
// kimlik-doğrular). Böylece TG-WIRE-V1 envelope interop'u aynen korunur.
Future<SelfKeys> _self(String identityPub, ClientKeyPair eph) async {
  final sign = await SigningKeyPair.generate();
  return SelfKeys(
    identityPub: identityPub,
    eph: eph,
    identitySignPub: sign.publicKey,
    sign: sign,
  );
}

Future<PublicKeyBundle> _signedBundle(String identityPub, String ephPub) async {
  final sign = await SigningKeyPair.generate();
  final sig = await sign.signEphPub(ephPub);
  return PublicKeyBundle(identityPub, ephPub,
      identitySignPub: sign.publicKey, ephPubSig: sig);
}

Future<E2eeSession> _sessionA() async {
  final ephA = await ClientKeyPair.fromPrivateKey(base64.decode(_V.ephASec));
  return E2eeSession.derive(
    await _self(_V.idAPub, ephA),
    await _signedBundle(_V.idBPub, _V.ephBPub),
  );
}

Future<E2eeSession> _sessionB() async {
  final ephB = await ClientKeyPair.fromPrivateKey(base64.decode(_V.ephBSec));
  return E2eeSession.derive(
    await _self(_V.idBPub, ephB),
    await _signedBundle(_V.idAPub, _V.ephAPub),
  );
}

CryptoEnvelope _expectedEnv() => CryptoEnvelope.fromJson(Map<String, dynamic>.from(_V.expectedEnvelope));

void main() {
  group('TG-WIRE-V1 interop (Flutter ↔ TS)', () {
    test('fixture private key → libsodium ile aynı public key türetir', () async {
      final ephA = await ClientKeyPair.fromPrivateKey(base64.decode(_V.ephASec));
      final ephB = await ClientKeyPair.fromPrivateKey(base64.decode(_V.ephBSec));
      // X25519 (RFC 7748) import uyumu — aksi halde tüm interop çöker.
      expect(ephA.publicKey, _V.ephAPub);
      expect(ephB.publicKey, _V.ephBPub);
    });

    test('1+2. aynı vektörden envelope üretir ve beklenen ile birebir uyuşur', () async {
      final sa = await _sessionA();
      final env = await sa.seal(
        const SealParams(
          roomId: _V.roomId,
          senderId: _V.senderId,
          epoch: _V.epoch,
          ts: _V.ts,
          ephPub: _V.ephAPub,
        ),
        _V.plaintext,
        fixedNonce: base64.decode(_V.nonceB64),
      );
      expect(env.toJson(), _V.expectedEnvelope);
    });

    test('3. TS-üretimi fixture envelope\'u B açabilir → "merhaba"', () async {
      final sb = await _sessionB();
      expect(await sb.open(_expectedEnv()), _V.plaintext);
    });

    test('4. yanlış AD (senderId tamper) → FAIL', () async {
      final sb = await _sessionB();
      final tampered = CryptoEnvelope.fromJson({
        ..._V.expectedEnvelope,
        'senderId': 'EVE',
      });
      expect(() => sb.open(tampered), throwsA(isA<DecryptError>()));
    });

    test('5. yanlış peer key → FAIL', () async {
      // B, A yerine taze yabancı ephemeral ile session türetirse çözemez.
      final stranger = await ClientKeyPair.generate();
      final ephB = await ClientKeyPair.fromPrivateKey(base64.decode(_V.ephBSec));
      final sbWrong = await E2eeSession.derive(
        await _self(_V.idBPub, ephB),
        await _signedBundle(_V.idAPub, stranger.publicKey),
      );
      expect(() => sbWrong.open(_expectedEnv()), throwsA(isA<DecryptError>()));
    });

    test('6. tamper edilmiş ct → FAIL', () async {
      final sb = await _sessionB();
      final ctBytes = base64.decode(_V.expectedEnvelope['ct'] as String);
      ctBytes[ctBytes.length - 1] ^= 0x01; // mac son byte
      final tampered = CryptoEnvelope.fromJson({
        ..._V.expectedEnvelope,
        'ct': base64.encode(ctBytes),
      });
      expect(() => sb.open(tampered), throwsA(isA<DecryptError>()));
    });

    test('replay guard: aynı envelope ikinci open → FAIL', () async {
      final sb = await _sessionB();
      expect(await sb.open(_expectedEnv()), _V.plaintext);
      expect(() => sb.open(_expectedEnv()), throwsA(isA<DecryptError>()));
    });

    test('7. ct plaintext SIZDIRMAZ (no-secret)', () {
      final ct = _V.expectedEnvelope['ct'] as String;
      expect(ct.contains(_V.plaintext), isFalse);
      expect(utf8.decode(base64.decode(ct), allowMalformed: true).contains(_V.plaintext), isFalse);
    });
  });
}
