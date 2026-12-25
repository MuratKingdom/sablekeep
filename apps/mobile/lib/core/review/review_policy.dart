import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../safe_log.dart';
import 'review_prompter.dart';

/// Bir oda oturumunun kapanış özeti (içeriksiz: yalnız sayılar ve kapanış nedeni).
class SessionOutcome {
  const SessionOutcome({
    required this.closeReason,
    required this.messageCount,
    this.longestCall = Duration.zero,
  });

  /// Sunucunun room_closed nedeni ('ended' = normal kapanış).
  final String closeReason;

  /// Odada görülen mesaj sayısı (gönderilen + alınan).
  final int messageCount;

  /// Odada tamamlanan en uzun çağrı.
  final Duration longestCall;
}

/// 4.15 — mağaza değerlendirmesi NE ZAMAN istenir.
///
///  - YALNIZ başarılı bir oturumdan sonra: oda NORMAL kapandı ('ended') VE en az 3 mesaj
///    ya da en az 60 sn'lik bir çağrı.
///  - 90 günde en fazla bir kez (zaman damgası güvenli depoda).
///  - İlk oturumda ASLA (kullanıcı ürünü bir kez denemeden sorulmaz).
///  - Aktif oda sırasında ASLA: çağıran bunu yalnız oda kapandıktan sonra (özet ekranı)
///    çağırır.
/// Depo/Play hatası sessizce "sorma" demektir.
class ReviewPolicy {
  ReviewPolicy({
    required this.prompter,
    required this.store,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const int minMessages = 3;
  static const Duration minCall = Duration(seconds: 60);
  static const Duration cooldown = Duration(days: 90);

  final ReviewPrompter prompter;
  final ReviewStateStore store;
  final DateTime Function() _now;

  static bool isSuccessful(SessionOutcome o) =>
      o.closeReason == 'ended' &&
      (o.messageCount >= minMessages || o.longestCall >= minCall);

  /// Oda kapandı. Sorulduysa true.
  Future<bool> onSessionClosed(SessionOutcome outcome) async {
    try {
      final previous = await store.readCompletedSessions();
      await store.writeCompletedSessions(previous + 1);
      if (previous == 0) return false; // ilk oturum
      if (!isSuccessful(outcome)) return false;
      final last = await store.readLastAskedMs();
      final now = _now();
      if (last != null &&
          now.difference(DateTime.fromMillisecondsSinceEpoch(last, isUtc: true)) < cooldown) {
        return false;
      }
      if (!await prompter.isAvailable()) return false;
      await store.writeLastAskedMs(now.millisecondsSinceEpoch);
      await prompter.requestReview();
      SafeLog.event('review_requested', const {});
      return true;
    } on Object catch (e) {
      SafeLog.event('review_policy_failed', {'type': e.runtimeType.toString()});
      return false;
    }
  }
}

/// Yalnız iki sayı: son sorma zamanı ve tamamlanan oda sayısı (kimlik/oda bilgisi YOK).
abstract interface class ReviewStateStore {
  Future<int?> readLastAskedMs();
  Future<void> writeLastAskedMs(int ms);
  Future<int> readCompletedSessions();
  Future<void> writeCompletedSessions(int count);
}

class InMemoryReviewStateStore implements ReviewStateStore {
  int? _lastAsked;
  int _sessions = 0;

  @override
  Future<int?> readLastAskedMs() async => _lastAsked;
  @override
  Future<void> writeLastAskedMs(int ms) async => _lastAsked = ms;
  @override
  Future<int> readCompletedSessions() async => _sessions;
  @override
  Future<void> writeCompletedSessions(int count) async => _sessions = count;
}

class SecureStorageReviewStateStore implements ReviewStateStore {
  SecureStorageReviewStateStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _lastKey = 'tg_review_last_asked';
  static const String _sessionsKey = 'tg_review_sessions';
  final FlutterSecureStorage _storage;

  @override
  Future<int?> readLastAskedMs() async => int.tryParse(await _storage.read(key: _lastKey) ?? '');

  @override
  Future<void> writeLastAskedMs(int ms) => _storage.write(key: _lastKey, value: '$ms');

  @override
  Future<int> readCompletedSessions() async =>
      int.tryParse(await _storage.read(key: _sessionsKey) ?? '') ?? 0;

  @override
  Future<void> writeCompletedSessions(int count) =>
      _storage.write(key: _sessionsKey, value: '$count');
}
