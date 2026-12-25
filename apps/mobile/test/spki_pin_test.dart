import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/security/spki_pin.dart';

// SEC-GAP #3 — SPKI çıkarımı sentetik DER sertifikalarıyla doğrulanır (openssl'e
// bağımlılık yok): bilinen SPKI TLV'si bilinen konuma gömülür, parser tam o baytları
// döndürmeli. Pin seti FAIL-CLOSED'dur: bozuk DER / eşleşmeyen pin / boş set → RED.

Uint8List _tlv(int tag, List<int> content) {
  final len = content.length;
  final header = len < 0x80
      ? [tag, len]
      : len <= 0xff
          ? [tag, 0x81, len]
          : [tag, 0x82, len >> 8, len & 0xff];
  return Uint8List.fromList([...header, ...content]);
}

// Sentetik X.509: SEQUENCE{ tbs SEQUENCE{ [version?] serial sigalg issuer validity subject SPKI } sigalg sig }
Uint8List _syntheticCert(Uint8List spki, {bool withVersion = true, List<int>? tbsTrailer}) {
  final version = _tlv(0xA0, _tlv(0x02, [0x02])); // [0]{ INTEGER 2 } (v3)
  final serial = _tlv(0x02, [0x01]);
  final sigalg = _tlv(0x30, []);
  final issuer = _tlv(0x30, []);
  final validity = _tlv(0x30, []);
  final subject = _tlv(0x30, []);
  final tbsContent = <int>[
    if (withVersion) ...version,
    ...serial,
    ...sigalg,
    ...issuer,
    ...validity,
    ...subject,
    ...spki,
    ...?tbsTrailer,
  ];
  final tbs = _tlv(0x30, tbsContent);
  final sig = _tlv(0x03, [0x00]);
  return _tlv(0x30, [...tbs, ...sigalg, ...sig]);
}

// Gerçekçi boyutlu sahte SPKI: SEQUENCE{ SEQUENCE{OID} BITSTRING }
final Uint8List _spki = _tlv(0x30, [
  ..._tlv(0x30, _tlv(0x06, [0x2b, 0x65, 0x70])), // OID 1.3.101.112 (Ed25519)
  ..._tlv(0x03, [0x00, ...List.filled(32, 0xab)]),
]);

String _expectedPin(Uint8List spki) =>
    base64Encode(const DartSha256().hashSync(spki).bytes);

void main() {
  group('extractSpkiDer — minimal DER yürüyüşü', () {
    test('version alanı OLAN sertifikadan SPKI TLV\'sini tam çıkarır', () {
      final cert = _syntheticCert(_spki, withVersion: true);
      expect(extractSpkiDer(cert), equals(_spki));
    });

    test('version alanı OLMAYAN (v1) sertifikadan da doğru çıkarır', () {
      final cert = _syntheticCert(_spki, withVersion: false);
      expect(extractSpkiDer(cert), equals(_spki));
    });

    test('SPKI sonrası ek alanlar (extensions) çıkarımı bozmaz', () {
      final trailer = _tlv(0xA3, [0x01]); // [3] extensions taklidi
      final cert = _syntheticCert(_spki, tbsTrailer: trailer);
      expect(extractSpkiDer(cert), equals(_spki));
    });

    test('bozuk/kesik DER → null (fail-closed girdisi)', () {
      expect(extractSpkiDer(Uint8List.fromList([0x30, 0x05, 0x01])), isNull);
      expect(extractSpkiDer(Uint8List(0)), isNull);
      expect(extractSpkiDer(Uint8List.fromList([0x02, 0x01, 0x01])), isNull); // SEQUENCE değil
      // indefinite length DER'de yasak
      expect(extractSpkiDer(Uint8List.fromList([0x30, 0x80, 0x00, 0x00])), isNull);
    });

    test('uzun-form length (>127 bayt içerik) doğru okunur', () {
      final bigSpki = _tlv(0x30, List.filled(200, 0x55));
      final cert = _syntheticCert(Uint8List.fromList(bigSpki));
      expect(extractSpkiDer(cert), equals(bigSpki));
    });
  });

  group('spkiSha256Base64 + SpkiPinSet — fail-closed pin kontrolü', () {
    test('pin = SPKI TLV\'sinin SHA-256\'sı (base64)', () {
      final cert = _syntheticCert(_spki);
      expect(spkiSha256Base64(cert), equals(_expectedPin(_spki)));
    });

    test('doğru pin kabul, yanlış pin RED', () {
      final cert = _syntheticCert(_spki);
      final good = SpkiPinSet({_expectedPin(_spki)});
      final bad = SpkiPinSet({base64Encode(List.filled(32, 0))});
      expect(good.checkDer(cert), isTrue);
      expect(bad.checkDer(cert), isFalse);
    });

    test('çoklu pin (yedek pin) — herhangi biri eşleşirse kabul', () {
      final cert = _syntheticCert(_spki);
      final set = SpkiPinSet({base64Encode(List.filled(32, 0)), _expectedPin(_spki)});
      expect(set.checkDer(cert), isTrue);
    });

    test('bozuk DER → RED (fail-closed)', () {
      final set = SpkiPinSet({_expectedPin(_spki)});
      expect(set.checkDer(Uint8List.fromList([0x00, 0x01])), isFalse);
    });

    test('boş pin seti → DAİMA RED + pinned client kurulamaz', () {
      final cert = _syntheticCert(_spki);
      expect(const SpkiPinSet({}).checkDer(cert), isFalse);
      expect(() => buildPinnedHttpClient(const SpkiPinSet({})), throwsArgumentError);
    });

    test('parse: virgülle ayrılmış dart-define biçimi (boşluk/boş girdi ayıklanır)', () {
      final set = SpkiPinSet.parse(' pinA , ,pinB,');
      expect(set.pins, equals({'pinA', 'pinB'}));
      expect(SpkiPinSet.parse('').isEmpty, isTrue);
    });
  });

  group('buildPinnedHttpClient', () {
    test('pin setiyle kurulur (OS kök deposu kapalı context ile)', () {
      final client = buildPinnedHttpClient(SpkiPinSet({_expectedPin(_spki)}));
      expect(client, isNotNull);
      client.close(force: true);
    });
  });
}
