import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/api/token_gate_api.dart';
import 'package:tokengate_mobile/core/deeplink/deep_link.dart';
import 'package:tokengate_mobile/core/session/message_codec.dart';
import 'package:tokengate_mobile/features/rooms/create_room_screen.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/ui/countdown.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Mesaj codec'i, deep link doğrulaması, geri sayım biçimi ve oda kurma politikası.
// DECISION_2026-08-16_NO_TIME_LIMITS.md — oda/davet SÜRESİ kaldırıldı; yerine
// elle girilen kişi sayısı geldi. Süreli MESAJ özelliği korundu.
// ─────────────────────────────────────────────────────────────────────────────

void main() {
  group('message codec v2', () {
    test('text roundtrip (ttl ile ve ttl\'siz)', () {
      final t1 = decodeMessage(encodeTextMessage('merhaba', ttlSec: 30));
      expect(t1, isA<TextPayload>());
      expect((t1 as TextPayload).body, 'merhaba');
      expect(t1.ttlSec, 30);

      final t2 = decodeMessage(encodeTextMessage('kalıcı'));
      expect((t2 as TextPayload).ttlSec, isNull);
    });

    test('policy roundtrip (mesaj TTL + kapasite)', () {
      final p = decodeMessage(encodePolicyMessage(msgTtlSec: 60, maxMembers: 8));
      expect(p, isA<PolicyPayload>());
      expect((p as PolicyPayload).msgTtlSec, 60);
      expect(p.maxMembers, 8);
    });

    test('eski istemcinin roomExpiresAtMs alanı YOK SAYILIR (oda süresi kalktı)', () {
      // Eski sürüm bu alanı gönderebilir; yeni codec onu okumaz, kırılmaz.
      const legacy = '{"v":1,"kind":"policy","msgTtlSec":45,"roomExpiresAtMs":1700000}';
      final p = decodeMessage(legacy);
      expect(p, isA<PolicyPayload>());
      expect((p as PolicyPayload).msgTtlSec, 45);
    });

    test('geriye uyum: JSON olmayan plaintext düz metin sayılır', () {
      final d = decodeMessage('eski istemciden düz mesaj');
      expect((d as TextPayload).body, 'eski istemciden düz mesaj');
      expect(d.ttlSec, isNull);
    });

    test('şema-dışı JSON düz metin sayılır (kırılmaz)', () {
      final d = decodeMessage('{"v":9,"kind":"unknown"}');
      expect(d, isA<TextPayload>());
    });
  });

  group('deep link parse (sıkı doğrulama)', () {
    test('kanonik sablekeep şeması → token', () {
      expect(parseJoinToken('sablekeep://join?t=tg_${'a' * 64}'),
          'tg_${'a' * 64}');
    });

    test('marka öncesi tokengate şeması GERİYE-UYUM için hâlâ kabul edilir', () {
      // Dolaşımdaki eski QR/davet linkleri kırılmasın diye açık tutuluyor.
      expect(parseJoinToken('tokengate://join?t=tg_${'a' * 64}'),
          'tg_${'a' * 64}');
    });

    test('kanonik şema sabiti sablekeep', () {
      expect(kJoinLinkScheme, 'sablekeep');
      expect(kAcceptedJoinLinkSchemes, containsAll(['sablekeep', 'tokengate']));
    });

    test('şema/host/format dışı linkler REDDEDİLİR', () {
      expect(parseJoinToken('https://evil.com/join?t=tg_${'a' * 64}'), isNull);
      // Kabul listesinde OLMAYAN şema — benzer isim de olsa reddedilir.
      expect(parseJoinToken('sablekeeper://join?t=tg_${'a' * 64}'), isNull);
      expect(parseJoinToken('sablekeep://evil?t=tg_${'a' * 64}'), isNull);
      expect(parseJoinToken('tokengate://evil?t=tg_${'a' * 64}'), isNull);
      expect(parseJoinToken('sablekeep://join?t=NOT_A_TOKEN'), isNull);
      expect(parseJoinToken('sablekeep://join?t=tg_short'), isNull);
      expect(parseJoinToken('sablekeep://join'), isNull);
      expect(parseJoinToken(null), isNull);
      // Injection denemesi: token içinde path/şema karakterleri yok.
      expect(parseJoinToken('sablekeep://join?t=tg_abc/../etc'), isNull);
    });
  });

  group('geri sayım biçimi', () {
    test('formatRemaining mm:ss ve h:mm:ss', () {
      expect(formatRemaining(const Duration(seconds: 90)), '01:30');
      expect(formatRemaining(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
      expect(formatRemaining(const Duration(seconds: -5)), '00:00');
    });
  });

  group('CreateRoomScreen — elle kişi sayısı, süre seçici YOK', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      void Function(RoomPolicySelection) onPolicy,
    ) async {
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: CreateRoomScreen(
          api: MockTokenGateApi(),
          ownerPublicKey: () async => 'pk',
          onCreated: (_, policy) => onPolicy(policy),
        ),
      ));
    }

    testWidgets('oda süresi ve davet süresi seçicileri KALDIRILDI', (tester) async {
      await pumpScreen(tester, (_) {});
      expect(find.text('Oda süresi'), findsNothing);
      expect(find.text('Davet linki geçerliliği'), findsNothing);
      // Süreli MESAJ korunur.
      expect(find.text('Süreli mesajlar'), findsOneWidget);
    });

    testWidgets('elle girilen kişi sayısı onCreated politikasına yansır', (tester) async {
      RoomPolicySelection? got;
      await pumpScreen(tester, (p) => got = p);

      await tester.enterText(find.byKey(const Key('max_members_field')), '7');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('create_button')));
      await tester.tap(find.byKey(const Key('create_button')));
      await tester.pumpAndSettle();

      expect(got, isNotNull);
      expect(got!.maxMembers, 7);
    });

    // Sunucu sınırı ROOM_MAX_MEMBERS=100 (apps/api rooms/dto.ts). İstemci aynı sınırı
    // ÖNCEDEN uygular: aksi halde kullanıcı jenerik bir sunucu hatası görürdü.
    testWidgets('100 kişi kabul edilir (sunucu üst sınırı)', (tester) async {
      RoomPolicySelection? got;
      await pumpScreen(tester, (p) => got = p);

      await tester.enterText(find.byKey(const Key('max_members_field')), '100');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('create_button')));
      await tester.tap(find.byKey(const Key('create_button')));
      await tester.pumpAndSettle();

      expect(got!.maxMembers, 100);
    });

    testWidgets('100 üzeri değer açık mesajla REDDEDİLİR, oda oluşturulmaz', (tester) async {
      RoomPolicySelection? got;
      await pumpScreen(tester, (p) => got = p);

      await tester.enterText(find.byKey(const Key('max_members_field')), '101');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('create_button')));
      await tester.tap(find.byKey(const Key('create_button')));
      await tester.pumpAndSettle();

      expect(got, isNull);
      expect(find.textContaining('en fazla 100 kişi'), findsOneWidget);
    });

    testWidgets('2\'den küçük değer REDDEDİLİR ve oda oluşturulmaz', (tester) async {
      RoomPolicySelection? got;
      await pumpScreen(tester, (p) => got = p);

      await tester.enterText(find.byKey(const Key('max_members_field')), '1');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('create_button')));
      await tester.tap(find.byKey(const Key('create_button')));
      await tester.pumpAndSettle();

      expect(got, isNull, reason: 'geçersiz kapasitede oda açılmamalı');
      expect(find.textContaining('En az 2 kişi'), findsOneWidget);
    });

    testWidgets('sayı olmayan giriş REDDEDİLİR', (tester) async {
      RoomPolicySelection? got;
      await pumpScreen(tester, (p) => got = p);

      await tester.enterText(find.byKey(const Key('max_members_field')), 'abc');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('create_button')));
      await tester.tap(find.byKey(const Key('create_button')));
      await tester.pumpAndSettle();

      expect(got, isNull);
    });

    testWidgets('süreli mesaj seçimi politikaya taşınır', (tester) async {
      RoomPolicySelection? got;
      await pumpScreen(tester, (p) => got = p);

      // Anahtar dilden bağımsız (G1): etiket metni yerel ayara göre değişir.
      Key ttlKey(int sec) => Key('ttl_$sec');
      await tester.ensureVisible(find.byKey(ttlKey(30)));
      await tester.tap(find.byKey(ttlKey(30)));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('create_button')));
      await tester.tap(find.byKey(const Key('create_button')));
      await tester.pumpAndSettle();

      expect(got!.messageTtlSec, 30);
      expect(got!.maxMembers, 2, reason: 'varsayılan birebir');
    });
  });

  group('WaitingLobby — token geri sayımı KALDIRILDI, QR korundu', () {
    testWidgets('token kartında geri sayım chip\'i GÖSTERİLMEZ', (tester) async {
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: WaitingLobby(
          isOwner: true,
          shareToken: 'tg_ABC',
          statusLabel: 'Misafir bekleniyor…',
          onExit: () {},
        ),
      ));
      expect(find.byKey(const Key('token_countdown')), findsNothing);
      expect(find.byKey(const Key('invite_qr')), findsNothing);
    });

    testWidgets('shareQr verilse BİLE QR render edilmez (QR kaldırıldı)',
        (tester) async {
      await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
        home: WaitingLobby(
          isOwner: true,
          shareToken: 'tg_${'a' * 64}',
          shareQr: 'tokengate://join?t=tg_${'a' * 64}',
          statusLabel: 'Misafir bekleniyor…',
          onExit: () {},
        ),
      ));
      expect(find.byKey(const Key('invite_qr')), findsNothing);
      expect(find.text('Kamerayla taratın — uygulama otomatik katılır'),
          findsNothing);
      // Token hâlâ gösterilir — davet yolu token'dır.
      expect(find.byKey(const Key('token_value')), findsOneWidget);
    });
  });
}
