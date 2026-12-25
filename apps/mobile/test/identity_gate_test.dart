import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/crypto/self_key_store.dart';
import 'package:tokengate_mobile/features/identity/identity_gate.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// Kimlik deposu okunamazsa uygulama sonsuz spinner'da KALMAZ: hata ekranı "Tekrar dene"
// (birincil) ve "Yeni kimlikle başla" (ikincil, açık onaylı) sunar. Yeni kimlik YALNIZ
// kullanıcı onaylarsa yazılır.

final _en = lookupAppLocalizations(const Locale('en'));

Widget _host(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: child,
    );

void main() {
  late SelfKeys keys;
  late SelfKeys otherKeys;
  setUpAll(() async {
    keys = await SelfKeys.generate();
    otherKeys = await SelfKeys.generate();
  });

  Widget gate({
    required Future<SelfKeys> Function() load,
    Future<SelfKeys> Function()? reset,
    void Function(SelfKeys)? onReady,
  }) =>
      IdentityGate(
        load: load,
        reset: reset ?? () async => otherKeys,
        onReady: onReady,
        builder: (context, self) =>
            Text('home:${self.identitySignPub}', key: const Key('home_ready')),
      );

  testWidgets('başarılı yükleme → içerik (onReady bir kez)', (tester) async {
    final ready = <SelfKeys>[];
    await tester.pumpWidget(_host(gate(load: () async => keys, onReady: ready.add)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home_ready')), findsOneWidget);
    expect(ready, [keys]);
  });

  testWidgets('okuma hatası → hata ekranı (spinner DEĞİL): Tekrar dene + Yeni kimlik',
      (tester) async {
    await tester.pumpWidget(_host(gate(
        load: () async =>
            throw const SelfKeyStoreException(SelfKeyFailure.readFailed))));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('identity_error')), findsOneWidget);
    expect(find.text(_en.identityErrorTitle), findsOneWidget);
    expect(find.byKey(const Key('identity_retry')), findsOneWidget);
    expect(find.byKey(const Key('identity_reset')), findsOneWidget);
    expect(find.byKey(const Key('home_ready')), findsNothing);
  });

  testWidgets('ham platform istisnası da hata ekranına düşer (sızmaz)', (tester) async {
    await tester.pumpWidget(
        _host(gate(load: () async => throw PlatformException(code: 'keystore'))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('identity_error')), findsOneWidget);
  });

  testWidgets('Tekrar dene başarılı olursa içeriğe geçer; reset ÇAĞRILMAZ', (tester) async {
    var attempts = 0;
    var resets = 0;
    await tester.pumpWidget(_host(gate(
      load: () async {
        attempts++;
        if (attempts == 1) throw const SelfKeyStoreException(SelfKeyFailure.readFailed);
        return keys;
      },
      reset: () async {
        resets++;
        return otherKeys;
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('identity_retry')));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(resets, 0);
    expect(find.text('home:${keys.identitySignPub}'), findsOneWidget);
  });

  testWidgets('Yeni kimlik: önce sonuçları anlatan onay; Vazgeç → hiçbir şey yazılmaz',
      (tester) async {
    var resets = 0;
    await tester.pumpWidget(_host(gate(
      load: () async => throw const SelfKeyStoreException(SelfKeyFailure.corrupt),
      reset: () async {
        resets++;
        return otherKeys;
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('identity_reset')));
    await tester.pumpAndSettle();

    expect(find.text(_en.identityResetTitle), findsOneWidget);
    expect(find.text(_en.identityResetBody), findsOneWidget);
    await tester.tap(find.byKey(const Key('identity_reset_cancel')));
    await tester.pumpAndSettle();
    expect(resets, 0);
    expect(find.byKey(const Key('identity_error')), findsOneWidget);
  });

  testWidgets('Yeni kimlik onaylanınca reset çağrılır ve içeriğe geçilir', (tester) async {
    var resets = 0;
    await tester.pumpWidget(_host(gate(
      load: () async => throw const SelfKeyStoreException(SelfKeyFailure.corrupt),
      reset: () async {
        resets++;
        return otherKeys;
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('identity_reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('identity_reset_confirm')));
    await tester.pumpAndSettle();

    expect(resets, 1);
    expect(find.text('home:${otherKeys.identitySignPub}'), findsOneWidget);
  });

  testWidgets('reset de başarısızsa hata ekranında kalınır + dürüst mesaj', (tester) async {
    await tester.pumpWidget(_host(gate(
      load: () async => throw const SelfKeyStoreException(SelfKeyFailure.readFailed),
      reset: () async => throw const SelfKeyStoreException(SelfKeyFailure.writeFailed),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('identity_reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('identity_reset_confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('identity_error')), findsOneWidget);
    expect(find.text(_en.identityResetFailed), findsOneWidget);
  });

  testWidgets('TR: hata ekranı Türkçe', (tester) async {
    final tr = lookupAppLocalizations(const Locale('tr'));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr'),
      home: gate(
          load: () async => throw const SelfKeyStoreException(SelfKeyFailure.readFailed)),
    ));
    await tester.pumpAndSettle();
    expect(find.text(tr.identityErrorTitle), findsOneWidget);
    expect(find.text(tr.commonRetry), findsOneWidget);
  });
}
