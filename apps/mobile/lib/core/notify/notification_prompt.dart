import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../permissions/app_permissions.dart';

/// 2.6 — bildirim izni İLK ANLAMLI ANDA sorulur, oda açılışında değil.
///
/// "Anlamlı an" uygulamanın arka plana ilk geçtiği an olurdu; ama o anda sistem sorusu
/// gösterilemez (uygulama arka planda). Bu yüzden kullanıcı oda kurduğunda/katıldığında
/// lobide BİR KEZ gerekçe kartı gösterilir. "Şimdi değil" [snooze] boyunca hatırlanır.
///
/// Android 12 ve öncesinde bildirim izni çalışma zamanı izni değildir; native köprü orada
/// `denied` döndürmez → kart hiç görünmez (yalnız Android 13+).
class NotificationPromptPolicy {
  NotificationPromptPolicy({
    required this.permissions,
    required this.store,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const Duration snooze = Duration(days: 7);

  final PermissionGateway permissions;
  final NotificationPromptStore store;
  final DateTime Function() _now;

  /// Kart gösterilsin mi? İzin SORULABİLİR olmalı ve erteleme dolmuş olmalı.
  /// Depo okunamazsa gösterilmez (ısrar etmeyen taraf).
  Future<bool> shouldShow() async {
    if (await permissions.status(AppPermission.notifications) != PermissionState.denied) {
      return false;
    }
    try {
      final until = await store.readSnoozedUntilMs();
      return until == null || _now().millisecondsSinceEpoch >= until;
    } on Object {
      return false;
    }
  }

  /// "İzin ver": sistem sorusunu açar. Verilmezse de [snooze] boyunca tekrar sorulmaz.
  Future<PermissionState> allow() async {
    final r = await permissions.request(AppPermission.notifications);
    if (r != PermissionState.granted) await notNow();
    return r;
  }

  /// "Şimdi değil": [snooze] boyunca kart gösterilmez.
  Future<void> notNow() async {
    try {
      await store.writeSnoozedUntilMs(_now().add(snooze).millisecondsSinceEpoch);
    } on Object {
      // Yazılamazsa bu oturumda kart zaten kapandı; sonraki odada yeniden sorulabilir.
    }
  }
}

/// Erteleme kaydı (yalnız bir zaman damgası; kimlik/oda bilgisi YOK).
abstract interface class NotificationPromptStore {
  Future<int?> readSnoozedUntilMs();
  Future<void> writeSnoozedUntilMs(int ms);
}

class InMemoryNotificationPromptStore implements NotificationPromptStore {
  int? _value;

  @override
  Future<int?> readSnoozedUntilMs() async => _value;

  @override
  Future<void> writeSnoozedUntilMs(int ms) async => _value = ms;
}

/// Üretim deposu — diğer cihaz kayıtlarıyla aynı güvenli depo (yedeğe girmez).
class SecureStorageNotificationPromptStore implements NotificationPromptStore {
  SecureStorageNotificationPromptStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'tg_notif_prompt_snoozed_until';
  final FlutterSecureStorage _storage;

  @override
  Future<int?> readSnoozedUntilMs() async =>
      int.tryParse(await _storage.read(key: _key) ?? '');

  @override
  Future<void> writeSnoozedUntilMs(int ms) => _storage.write(key: _key, value: '$ms');
}
