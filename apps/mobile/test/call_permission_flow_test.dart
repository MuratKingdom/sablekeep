import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/permissions/app_permissions.dart';
import 'package:tokengate_mobile/features/permissions/permission_sheets.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

// 2.6 — çağrıdan ÖNCE izin: önce kısa gerekçe, sonra sistem sorusu; kalıcı redde
// "Ayarları aç". Reddedilirse çağrı başlamaz/kabul edilmez (sonuç false).

class FakePermissions implements PermissionGateway {
  FakePermissions(this.states, {Map<AppPermission, PermissionState>? afterRequest})
      : afterRequest = afterRequest ?? {};
  final Map<AppPermission, PermissionState> states;
  final Map<AppPermission, PermissionState> afterRequest;
  final requested = <AppPermission>[];
  int settingsOpened = 0;

  @override
  Future<PermissionState> status(AppPermission p) async => states[p] ?? PermissionState.granted;

  @override
  Future<PermissionState> request(AppPermission p) async {
    requested.add(p);
    final r = afterRequest[p] ?? PermissionState.granted;
    states[p] = r;
    return r;
  }

  @override
  Future<bool> openAppSettings() async {
    settingsOpened++;
    return true;
  }
}

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  bool? result;

  Future<void> run(WidgetTester tester, FakePermissions p, {required bool video}) async {
    result = null;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const Key('go'),
            onPressed: () async =>
                result = await ensureCallPermissions(context, p, video: video),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('go')));
    await tester.pumpAndSettle();
  }

  testWidgets('hepsi verilmiş → sayfa yok, istek yok, true', (tester) async {
    final p = FakePermissions({});
    await run(tester, p, video: true);
    expect(result, isTrue);
    expect(find.byKey(const Key('permission_rationale_sheet')), findsNothing);
    expect(p.requested, isEmpty);
  });

  testWidgets('sesli: gerekçe → Devam → yalnız mikrofon istenir → true', (tester) async {
    final p = FakePermissions({AppPermission.microphone: PermissionState.denied});
    await run(tester, p, video: false);
    expect(find.text(_en.permCallTitleVoice), findsOneWidget);
    expect(find.text(_en.permCallBodyVoice), findsOneWidget);
    await tester.tap(find.byKey(const Key('permission_continue')));
    await tester.pumpAndSettle();
    expect(p.requested, [AppPermission.microphone]);
    expect(result, isTrue);
  });

  testWidgets('görüntülü: kamera + mikrofon istenir (verilmemiş olanlar)', (tester) async {
    final p = FakePermissions({
      AppPermission.microphone: PermissionState.denied,
      AppPermission.camera: PermissionState.denied,
    });
    await run(tester, p, video: true);
    expect(find.text(_en.permCallTitleVideo), findsOneWidget);
    await tester.tap(find.byKey(const Key('permission_continue')));
    await tester.pumpAndSettle();
    expect(p.requested, [AppPermission.microphone, AppPermission.camera]);
    expect(result, isTrue);
  });

  testWidgets('"Şimdi değil" → istek yok, false', (tester) async {
    final p = FakePermissions({AppPermission.microphone: PermissionState.denied});
    await run(tester, p, video: false);
    await tester.tap(find.byKey(const Key('permission_not_now')));
    await tester.pumpAndSettle();
    expect(p.requested, isEmpty);
    expect(result, isFalse);
  });

  testWidgets('sistem sorusunda reddedilirse false', (tester) async {
    final p = FakePermissions({AppPermission.microphone: PermissionState.denied},
        afterRequest: {AppPermission.microphone: PermissionState.denied});
    await run(tester, p, video: false);
    await tester.tap(find.byKey(const Key('permission_continue')));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  group('gelen çağrı cevabı', () {
    test('izin verildi ve hâlâ çalıyor → kabul edilir', () async {
      final log = <String>[];
      final r = await answerWithPermission(
        ensure: () async => true,
        stillRinging: () => true,
        accept: () async => log.add('accept'),
        decline: () => log.add('decline'),
      );
      expect(r, AnswerOutcome.accepted);
      expect(log, ['accept']);
    });

    test('izin yok → çağrı nazikçe REDDEDİLİR (kabul edilmez)', () async {
      final log = <String>[];
      final r = await answerWithPermission(
        ensure: () async => false,
        stillRinging: () => true,
        accept: () async => log.add('accept'),
        decline: () => log.add('decline'),
      );
      expect(r, AnswerOutcome.declinedNoPermission);
      expect(log, ['decline']);
    });

    test('izin sayfası açıkken arayan vazgeçti → hiçbir şey yapılmaz', () async {
      final log = <String>[];
      final r = await answerWithPermission(
        ensure: () async => true,
        stillRinging: () => false,
        accept: () async => log.add('accept'),
        decline: () => log.add('decline'),
      );
      expect(r, AnswerOutcome.missed);
      expect(log, isEmpty);
    });
  });

  testWidgets('kalıcı ret → "Ayarları aç" sayfası; dokununca ayarlar açılır, false', (tester) async {
    final p = FakePermissions({
      AppPermission.microphone: PermissionState.granted,
      AppPermission.camera: PermissionState.permanentlyDenied,
    });
    await run(tester, p, video: true);
    expect(find.byKey(const Key('permission_settings_sheet')), findsOneWidget);
    expect(find.text(_en.permSettingsTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('permission_open_settings')));
    await tester.pumpAndSettle();
    expect(p.settingsOpened, 1);
    expect(p.requested, isEmpty);
    expect(result, isFalse);
  });
}
