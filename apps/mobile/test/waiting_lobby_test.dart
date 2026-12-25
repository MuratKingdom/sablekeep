import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/app.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

final _tr = lookupAppLocalizations(const Locale('tr'));

void main() {
  testWidgets('Owner lobby: davet token + kopyala butonu gösterir', (tester) async {
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      home: WaitingLobby(
        isOwner: true,
        shareToken: 'tg_ABCDEF123456',
        statusLabel: 'Misafir bekleniyor…',
        onExit: () {},
      ),
    ));
    expect(find.byKey(const Key('token_value')), findsOneWidget);
    expect(find.text('tg_ABCDEF123456'), findsOneWidget);
    expect(find.byKey(const Key('copy_token_button')), findsOneWidget);
    expect(find.text('Misafir bekleniyor…'), findsOneWidget);
    expect(find.byKey(const Key('lobby_cancel')), findsOneWidget);
  });

  testWidgets('Owner lobby: kopyala → clipboard token + snackbar', (tester) async {
    final messenger = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') messenger.add(call);
        return null;
      },
    );
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      home: WaitingLobby(
        isOwner: true,
        shareToken: 'tg_COPYME',
        statusLabel: 'Misafir bekleniyor…',
        onExit: () {},
      ),
    ));
    await tester.tap(find.byKey(const Key('copy_token_button')));
    await tester.pump();
    expect(messenger.single.arguments['text'], 'tg_COPYME');
    expect(find.text('Davet kodu kopyalandı'), findsOneWidget);
  });

  testWidgets('Owner lobby: onShare yoksa "Daveti paylaş" butonu YOK', (tester) async {
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'),
      home: WaitingLobby(
        isOwner: true,
        shareToken: 'tg_NOSHARE',
        statusLabel: 'Misafir bekleniyor…',
        onExit: () {},
      ),
    ));
    expect(find.byKey(const Key('share_invite_button')), findsNothing);
    expect(find.byKey(const Key('copy_token_button')), findsOneWidget);
  });

  testWidgets('Owner lobby: onShare verilince "Daveti paylaş" görünür ve çağrılır', (tester) async {
    var shared = 0;
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'),
      home: WaitingLobby(
        isOwner: true,
        shareToken: 'tg_SHARE',
        statusLabel: 'Misafir bekleniyor…',
        onExit: () {},
        onShare: () => shared++,
      ),
    ));
    expect(find.text('Daveti paylaş'), findsOneWidget);
    expect(find.byKey(const Key('copy_token_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('share_invite_button')));
    expect(shared, 1);
  });

  testWidgets('Guest lobby: token YOK, durum + iptal gösterir', (tester) async {
    var exited = false;
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('tr'), 
      home: WaitingLobby(
        isOwner: false,
        statusLabel: 'Oda sahibinin onayı bekleniyor…',
        onExit: () => exited = true,
      ),
    ));
    expect(find.byKey(const Key('token_value')), findsNothing);
    expect(find.text('Oda sahibinin onayı bekleniyor…'), findsOneWidget);
    await tester.tap(find.byKey(const Key('lobby_cancel')));
    expect(exited, isTrue);
  });

  test('friendlyError: içeriksiz kod → dost mesaj (secret sızmaz)', () {
    expect(friendlyError(_tr, 'invalid_token'), contains('geçersiz'));
    expect(friendlyError(_tr, 'rate_limited'), contains('deneme'));
    expect(friendlyError(_tr, 'connection_lost'), contains('koptu'));
    expect(friendlyError(_tr, 'unknown_code_xyz'), contains('sorun'));
    // Kod string'i kullanıcıya sızmamalı (dev "code" dökümü yok).
    expect(friendlyError(_tr, 'invalid_token'), isNot(contains('invalid_token')));
  });

  // DECISION_2026-08-16_NO_TIME_LIMITS — token'da süre alanı YOKTUR; sunucu
  // `expired_token` ÜRETMEZ. "Süresi doldu" demek kullanıcıyı imkânsız bir sebebe
  // yönlendirir: bekleyince düzeleceğini sanır, oysa yeni davet istemesi gerekir.
  // Cihaz testinde canlıda görüldü (2026-09-01).
  test('friendlyError: token hatasında SÜRE gerekçesi geçmez', () {
    for (final kod in ['invalid_token', 'forbidden']) {
      final mesaj = friendlyError(_tr, kod);
      expect(mesaj, isNot(contains('süresi')),
          reason: '$kod mesajı süre gerekçesi veriyor — token\'da süre yok');
      expect(mesaj, isNot(contains('doldu')),
          reason: '$kod mesajı süre gerekçesi veriyor — token\'da süre yok');
      // Gerçek sebepler kullanıcıya söylenmeli.
      expect(mesaj, contains('kullanılmış'));
      expect(mesaj, contains('iptal'));
    }
  });
}
