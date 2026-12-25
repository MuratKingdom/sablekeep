import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/notify/local_notifier.dart';
import 'package:tokengate_mobile/core/notify/notification_prompt.dart';
import 'package:tokengate_mobile/core/permissions/app_permissions.dart';
import 'package:tokengate_mobile/features/rooms/waiting_lobby.dart';
import 'package:tokengate_mobile/l10n/app_localizations.dart';

import 'call_permission_flow_test.dart' show FakePermissions;

// 2.6 — bildirim izni oda açılışında SORULMAZ. Kullanıcı oda kurduğunda/katıldığında
// lobide bir kez gerekçe kartı çıkar ("İzin ver" / "Şimdi değil"); "Şimdi değil" 7 gün
// boyunca hatırlanır. Kart yalnız izin SORULABİLİR durumdaysa (denied) görünür —
// native taraf Android 12 ve öncesinde bunu hiç döndürmez (çalışma zamanı izni yok).

/// LocalNotifier.init'in eklentide hangi üyeleri çağırdığını kaydeder.
class _RecordingPlugin implements FlutterLocalNotificationsPlugin {
  final calls = <String>[];
  InitializationSettings? settings;

  @override
  Future<bool?> initialize(InitializationSettings initializationSettings,
      {DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
      DidReceiveBackgroundNotificationResponseCallback?
          onDidReceiveBackgroundNotificationResponse}) async {
    calls.add('initialize');
    settings = initializationSettings;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName.toString());
    return super.noSuchMethod(invocation);
  }
}

void main() {
  final t0 = DateTime.utc(2026, 10, 6, 12);

  NotificationPromptPolicy policy(FakePermissions p, InMemoryNotificationPromptStore s,
          {DateTime? now}) =>
      NotificationPromptPolicy(permissions: p, store: s, now: () => now ?? t0);

  group('NotificationPromptPolicy', () {
    test('izin sorulabilir ve erteleme yok → göster', () async {
      final p = FakePermissions({AppPermission.notifications: PermissionState.denied});
      expect(await policy(p, InMemoryNotificationPromptStore()).shouldShow(), isTrue);
    });

    test('izin verilmiş / kalıcı ret → gösterme', () async {
      final s = InMemoryNotificationPromptStore();
      expect(await policy(FakePermissions({}), s).shouldShow(), isFalse);
      expect(
          await policy(
                  FakePermissions(
                      {AppPermission.notifications: PermissionState.permanentlyDenied}),
                  s)
              .shouldShow(),
          isFalse);
    });

    test('"Şimdi değil" 7 gün susturur, sonra yeniden sorulur', () async {
      final p = FakePermissions({AppPermission.notifications: PermissionState.denied});
      final s = InMemoryNotificationPromptStore();
      await policy(p, s).notNow();
      expect(await policy(p, s, now: t0.add(const Duration(days: 6, hours: 23))).shouldShow(),
          isFalse);
      expect(await policy(p, s, now: t0.add(const Duration(days: 7, minutes: 1))).shouldShow(),
          isTrue);
    });

    test('"İzin ver" sistem sorusunu açar; reddedilirse de 7 gün susar', () async {
      final p = FakePermissions({AppPermission.notifications: PermissionState.denied},
          afterRequest: {AppPermission.notifications: PermissionState.denied});
      final s = InMemoryNotificationPromptStore();
      expect(await policy(p, s).allow(), PermissionState.denied);
      expect(p.requested, [AppPermission.notifications]);
      expect(await policy(p, s, now: t0.add(const Duration(days: 1))).shouldShow(), isFalse);
    });

    test('depo okunamazsa kart gösterilmez (ısrar etmeyen taraf)', () async {
      final p = FakePermissions({AppPermission.notifications: PermissionState.denied});
      expect(await policy(p, _BrokenStore()).shouldShow(), isFalse);
    });
  });

  test('LocalNotifier.init bildirim iznini ARTIK istemez (yalnız initialize)', () async {
    final plugin = _RecordingPlugin();
    await LocalNotifier(plugin: plugin).init();
    expect(plugin.calls, ['initialize']);
    // Durum çubuğu ikonu tek renkli marka ikonu (launcher mipmap'i değil — o, Android'de
    // beyaz bir kare olarak görünürdü).
    expect(plugin.settings!.android!.defaultIcon, '@drawable/ic_stat_sablekeep');
  });

  group('lobi kartı', () {
    Future<void> pumpLobby(WidgetTester tester,
        {required bool show, VoidCallback? onAllow, VoidCallback? onNotNow}) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: WaitingLobby(
          isOwner: false,
          statusLabel: 'Waiting',
          onExit: () {},
          showNotificationPrompt: show,
          onAllowNotifications: onAllow,
          onDismissNotifications: onNotNow,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('kart gösterilir; düğmeler geri çağrıları tetikler', (tester) async {
      var allow = 0, notNow = 0;
      await pumpLobby(tester, show: true, onAllow: () => allow++, onNotNow: () => notNow++);
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(en.notifyPromptBody), findsOneWidget);
      await tester.tap(find.byKey(const Key('notify_prompt_allow')));
      await tester.tap(find.byKey(const Key('notify_prompt_not_now')));
      expect((allow, notNow), (1, 1));
    });

    testWidgets('bayrak kapalıyken kart yok', (tester) async {
      await pumpLobby(tester, show: false);
      expect(find.byKey(const Key('notify_prompt_card')), findsNothing);
    });
  });
}

class _BrokenStore extends InMemoryNotificationPromptStore {
  @override
  Future<int?> readSnoozedUntilMs() async => throw Exception('storage');
}
