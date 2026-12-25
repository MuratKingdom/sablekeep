import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/core/webrtc/call_auth.dart';

import 'support/call_auth_fixture.dart';

/// CONTRACT-SDP-AUTH — teslim denetimi (2026-08-22) iddia 3'ün kapanışı.
///
/// Denetimde bulunan açık: çağrı medyası DTLS-SRTP ile şifreliydi ama DTLS parmak izini
/// taşıyan SDP imzasızdı. Gateway'i işleten taraf `a=fingerprint` satırını değiştirip
/// iki peer'ın arasına girebilir (aktif MITM) ve çağrıyı DÜZ duyabilirdi.
///
/// Bu testler saldırının her varyantını ayrı ayrı kapatır. Hepsi fail-closed'dır:
/// doğrulama başarısızsa çağrı KURULMAZ — "uyar ama devam et" YOK, çünkü saldırgan
/// imzayı düşürerek korumayı kapatabilirdi.
void main() {
  const roomId = 'oda-1';
  const sdp = 'v=0\r\na=fingerprint:sha-256 AA:BB:CC\r\n';

  late CallAuthFixture f;

  setUp(() async {
    f = await CallAuthFixture.create(['a', 'b', 'c']);
  });

  Future<String> imzala(String from, String to, SdpKind kind, String s) =>
      f.authFor(from).sign(roomId: roomId, to: to, kind: kind, sdp: s);

  Future<bool> dogrula(String self, String from, SdpKind kind, String s, String sig) =>
      f.authFor(self).verify(
          roomId: roomId, from: from, kind: kind, sdp: s, sdpSig: sig);

  test('DÜRÜST YOL: a imzalar, b doğrular', () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    expect(await dogrula('b', 'a', SdpKind.offer, sdp, sig), isTrue);
  });

  test('MITM: gateway a=fingerprint satırını değiştirirse imza TUTMAZ', () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    // Saldırganın kendi DTLS parmak izi — çağrıyı kendi üzerinden kurmak için.
    const kurcalanmis = 'v=0\r\na=fingerprint:sha-256 FF:EE:DD\r\n';
    expect(await dogrula('b', 'a', SdpKind.offer, kurcalanmis, sig), isFalse);
  });

  test('İMZASIZ SDP reddedilir (gateway alanı düşürdü)', () async {
    expect(await dogrula('b', 'a', SdpKind.offer, sdp, ''), isFalse);
  });

  test('ÇÖP imza reddedilir, istisna atmaz', () async {
    expect(await dogrula('b', 'a', SdpKind.offer, sdp, 'bu-base64-degil!!'), isFalse);
  });

  test('KİMLİK DEĞİŞİMİ: peer anahtarı değiştiyse çağrı doğrulanmaz', () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    await f.corruptPeerKeyFor('b', 'a'); // TrustStore'da 'changed' olur
    expect(await dogrula('b', 'a', SdpKind.offer, sdp, sig), isFalse);
  });

  test('BİLİNMEYEN PEER: anahtarı hiç görülmemiş peer doğrulanamaz', () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    final yalniz = TrustRootedCallAuthenticator(
      signer: f.keys['b']!,
      selfMemberId: 'b',
      trustStore: TrustStore(), // boş — key_bundle hiç gelmemiş
    );
    expect(
      await yalniz.verify(
          roomId: roomId, from: 'a', kind: SdpKind.offer, sdp: sdp, sdpSig: sig),
      isFalse,
    );
  });

  test('ROL DEĞİŞTİRME: offer imzası answer yerine geçmez', () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    expect(await dogrula('b', 'a', SdpKind.answer, sdp, sig), isFalse);
  });

  test('ODA DEĞİŞTİRME: başka odada üretilen imza bu odaya taşınamaz', () async {
    final sig = await f
        .authFor('a')
        .sign(roomId: 'baska-oda', to: 'b', kind: SdpKind.offer, sdp: sdp);
    expect(await dogrula('b', 'a', SdpKind.offer, sdp, sig), isFalse);
  });

  test('YANSITMA: a→b teklifi c\'ye yansıtılamaz', () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    expect(await dogrula('c', 'a', SdpKind.offer, sdp, sig), isFalse);
  });

  test('GÖNDEREN DEĞİŞTİRME: gateway teklifi başkasından gelmiş gibi etiketleyemez',
      () async {
    final sig = await imzala('a', 'b', SdpKind.offer, sdp);
    // Gateway 'from'u c yaparsa, doğrulama c'nin anahtarıyla yapılır ve düşer.
    expect(await dogrula('b', 'c', SdpKind.offer, sdp, sig), isFalse);
  });

  test('DOMAIN AYRIMI: ephPub imzası SDP imzası yerine geçemez', () async {
    // ephPub imzası ham anahtar baytları üzerinedir; SDP yükü domain etiketiyle başlar.
    final eph = await ClientKeyPair.generate();
    final ephSig = await f.keys['a']!.signEphPub(eph.publicKey);
    expect(await dogrula('b', 'a', SdpKind.offer, sdp, ephSig), isFalse);
  });

  test('YÜK domain etiketiyle başlar ve tüm bağlamı içerir', () {
    final yuk = buildSdpAuthPayload(
        roomId: roomId, from: 'a', to: 'b', kind: SdpKind.offer, sdp: sdp);
    expect(yuk, startsWith(sdpAuthDomain));
    expect(yuk, contains(roomId));
    expect(yuk, contains('offer'));
    expect(yuk, endsWith(sdp));
  });
}
