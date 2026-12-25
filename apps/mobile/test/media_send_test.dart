import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/crypto/media_envelope.dart';
import 'package:tokengate_mobile/core/crypto/media_seal.dart';
import 'package:tokengate_mobile/core/session/session_controller.dart' hide ChatMessage;
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/features/chat/message_bubble.dart';
import 'package:tokengate_mobile/features/chat/zero_trace_chat_screen.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Faz 6.13 — view-once GÖNDERME birim testleri: seal/unseal roundtrip, tamper
// reddi, ad (mediaId) bağı, media envelope şema doğrulaması, chat medya kartları.
// ─────────────────────────────────────────────────────────────────────────────

Uint8List _jpeg(List<int> payload) =>
    Uint8List.fromList([0xff, 0xd8, 0xff, 0xda, ...payload]); // SOI + SOS + veri

void main() {
  group('media seal/unseal', () {
    test('roundtrip: seal → unseal aynı (strip edilmiş) baytları döner', () async {
      final plain = _jpeg([1, 2, 3, 4, 5]);
      final sealed = await sealMedia(plain, 'image/jpeg', ad: utf8.encode('m1'));
      final out = await unsealMedia(sealed.blob, sealed.mediaKeyB64, ad: utf8.encode('m1'));
      expect(out, stripExif(plain, 'image/jpeg'));
    });

    test('yanlış anahtar → MediaError (fail-closed)', () async {
      final sealed = await sealMedia(_jpeg([9]), 'image/jpeg');
      final wrongKey = await generateMediaKey();
      expect(
        () => unsealMedia(sealed.blob, wrongKey),
        throwsA(isA<MediaError>()),
      );
    });

    test('ad (mediaId) uyuşmazlığı → MediaError (blob başka kimlikle açılamaz)', () async {
      final sealed = await sealMedia(_jpeg([7]), 'image/jpeg', ad: utf8.encode('media-A'));
      expect(
        () => unsealMedia(sealed.blob, sealed.mediaKeyB64, ad: utf8.encode('media-B')),
        throwsA(isA<MediaError>()),
      );
    });

    test('tamper edilmiş blob → MediaError', () async {
      final sealed = await sealMedia(_jpeg([5, 5]), 'image/jpeg');
      final tampered = Uint8List.fromList(sealed.blob);
      tampered[tampered.length - 1] ^= 0xff;
      expect(
        () => unsealMedia(tampered, sealed.mediaKeyB64),
        throwsA(isA<MediaError>()),
      );
    });
  });

  group('media envelope (TS {mk, meta} profili)', () {
    Future<(E2eeSession, E2eeSession)> sessions() async {
      final a = await SelfKeys.generate();
      final b = await SelfKeys.generate();
      final sa = await E2eeSession.derive(a, await b.publicBundle());
      final sb = await E2eeSession.derive(b, await a.publicBundle());
      return (sa, sb);
    }

    const params = SealParams(roomId: 'r1', senderId: 'owner', epoch: 1, ts: 1700);

    test('roundtrip: create → open aynı payload', () async {
      final (sa, sb) = await sessions();
      final env = await createMediaEnvelope(
        sa,
        params,
        const MediaEnvelopePayload(
          mediaKey: 'a2V5S2V5S2V5',
          mediaId: 'm-42',
          mimeType: 'image/png',
          sizeBytes: 1234,
          viewOnce: true,
          ttlSec: 300,
        ),
      );
      final out = await openMediaEnvelope(sb, env);
      expect(out.mediaKey, 'a2V5S2V5S2V5');
      expect(out.mediaId, 'm-42');
      expect(out.mimeType, 'image/png');
      expect(out.sizeBytes, 1234);
      expect(out.viewOnce, isTrue);
      expect(out.ttlSec, 300);
    });

    test('şema-dışı payload → DecryptError (view-once bypass reddi)', () async {
      final (sa, sb) = await sessions();
      // Elle bozuk payload: meta.viewOnce eksik.
      final env = await sa.seal(
        params,
        jsonEncode({
          'mk': 'key',
          'meta': {'mediaId': 'm', 'mimeType': 'image/png', 'sizeBytes': 1, 'ttlSec': 300},
        }),
      );
      expect(() => openMediaEnvelope(sb, env), throwsA(isA<DecryptError>()));
    });
  });

  group('chat medya kartları (widget)', () {
    testWidgets('gelen view-once kart + Aç butonu; giden kart durum gösterir', (tester) async {
      IncomingMedia? opened;
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: ZeroTraceChatScreen(
          messages: const [],
          trustStatus: TrustStatus.verified,
          onSend: (_) {},
          onOpenSafetyNumber: () {},
          incomingMedia: const [
            IncomingMedia('m-1', 'blob/x', 'peer',
                ts: 1600, mediaKeyB64: 'k', mimeType: 'image/jpeg'),
          ],
          outgoingMedia: const [OutgoingMedia('m-2', OutgoingMediaStatus.opened, 1700)],
          onOpenMedia: (m) => opened = m,
          onAttach: () {},
        ),
      ));
      expect(find.text('Tek görüntülemelik medya'), findsNWidgets(2)); // gelen + giden kart
      expect(find.text('Görüntülendi'), findsOneWidget); // giden durum
      expect(find.byKey(const Key('attach_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('open_media_m-1')));
      expect(opened?.mediaId, 'm-1');
    });

    // CIHAZ TESTI BULGUSU (2026-08-24): "medya iletildiginde surekli altta kaliyor".
    //
    // Sebep: liste uc koleksiyonu ZAMANA GORE BIRLESTIRMIYOR, arka arkaya ekliyordu
    // (incomingMedia + outgoingMedia + messages). reverse:true oldugu icin index 0
    // en ALTTA render edilir -> medya ne zaman gonderilirse gonderilsin daima en altta
    // kaliyor, sonradan gelen metin mesajlari onun USTUNDE birikiyordu. Sohbet akisi
    // bozuluyor ve view-once medya gorunur alandan cikip acilmadan suresi doluyordu.
    //
    // Bu test siralamanin ts'e gore oldugunu ekrandaki GERCEK dikey konumla dogrular.
    testWidgets('SIRALAMA: medya ve mesajlar ts karisimina gore kronolojik dizilir',
        (tester) async {
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: ZeroTraceChatScreen(
          // ts: 100 (eski)  -> en USTTE
          // ts: 200 (medya) -> ORTADA
          // ts: 300 (yeni)  -> en ALTTA
          messages: const [
            ChatMessage('ESKI MESAJ', true, ts: 100),
            ChatMessage('YENI MESAJ', true, ts: 300),
          ],
          trustStatus: TrustStatus.verified,
          onSend: (_) {},
          onOpenSafetyNumber: () {},
          incomingMedia: const [
            IncomingMedia('m-ara', 'blob/x', 'peer',
                mediaKeyB64: 'k', mimeType: 'image/jpeg', ts: 200),
          ],
          outgoingMedia: const [],
          onOpenMedia: (_) {},
          onAttach: () {},
        ),
      ));

      final eski = tester.getCenter(find.text('ESKI MESAJ')).dy;
      final medya = tester.getCenter(find.byKey(const Key('open_media_m-ara'))).dy;
      final yeni = tester.getCenter(find.text('YENI MESAJ')).dy;

      expect(eski, lessThan(medya),
          reason: 'eski mesaj medyanin USTUNDE olmali (ts 100 < 200)');
      expect(medya, lessThan(yeni),
          reason: 'medya yeni mesajin USTUNDE olmali (ts 200 < 300) - '
              'medya hep en alta itiliyorsa bu kirilir');
    });

    testWidgets('media key çözülmemişse Aç butonu devre dışı', (tester) async {
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: ZeroTraceChatScreen(
          messages: const [],
          trustStatus: TrustStatus.unverified,
          onSend: (_) {},
          onOpenSafetyNumber: () {},
          incomingMedia: const [
            IncomingMedia('m-3', 'blob/y', 'peer', ts: 1600), // key yok
          ],
          onOpenMedia: (_) => fail('key olmadan açılamaz'),
        ),
      ));
      final btn = tester.widget<FilledButton>(find.byKey(const Key('open_media_m-3')));
      expect(btn.onPressed, isNull);
    });
  });
}
