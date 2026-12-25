import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/review/review_policy.dart';
import 'package:tokengate_mobile/core/review/review_prompter.dart';

// 4.15 — değerlendirme isteği YALNIZ başarılı bir oturumdan sonra: oda normal kapandı
// ('ended') VE ≥3 mesaj ya da ≥60 sn çağrı; 90 günde en fazla bir; ilk oturumda asla.

class FakeReviewPrompter implements ReviewPrompter {
  bool available = true;
  int requests = 0;
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<void> requestReview() async => requests++;
  @override
  Future<bool> openStoreListing() async => true;
}

void main() {
  late FakeReviewPrompter prompter;
  late InMemoryReviewStateStore store;
  var now = DateTime.utc(2026, 10, 6, 12);

  ReviewPolicy policy() => ReviewPolicy(prompter: prompter, store: store, now: () => now);

  const good = SessionOutcome(closeReason: 'ended', messageCount: 3);

  setUp(() {
    prompter = FakeReviewPrompter();
    store = InMemoryReviewStateStore();
    now = DateTime.utc(2026, 10, 6, 12);
  });

  test('ilk oturum (hiç tamamlanmış oda yok) → asla sorulmaz', () async {
    expect(await policy().onSessionClosed(good), isFalse);
    expect(prompter.requests, 0);
    expect(await store.readCompletedSessions(), 1);
  });

  test('ikinci başarılı oturum → sorulur ve zaman kaydedilir', () async {
    await store.writeCompletedSessions(1);
    expect(await policy().onSessionClosed(good), isTrue);
    expect(prompter.requests, 1);
    expect(await store.readLastAskedMs(), now.millisecondsSinceEpoch);
  });

  test('başarı ölçütü: ≥3 mesaj YA DA ≥60 sn çağrı; normal kapanış şart', () {
    expect(ReviewPolicy.isSuccessful(good), isTrue);
    expect(ReviewPolicy.isSuccessful(const SessionOutcome(closeReason: 'ended', messageCount: 2)),
        isFalse);
    expect(
        ReviewPolicy.isSuccessful(const SessionOutcome(
            closeReason: 'ended', messageCount: 0, longestCall: Duration(seconds: 60))),
        isTrue);
    expect(
        ReviewPolicy.isSuccessful(const SessionOutcome(
            closeReason: 'ended', messageCount: 0, longestCall: Duration(seconds: 59))),
        isFalse);
    for (final reason in ['wiped', 'removed', 'expired', 'unknown']) {
      expect(ReviewPolicy.isSuccessful(SessionOutcome(closeReason: reason, messageCount: 50)),
          isFalse,
          reason: reason);
    }
  });

  test('başarısız oturum → sorulmaz', () async {
    await store.writeCompletedSessions(3);
    expect(
        await policy().onSessionClosed(
            const SessionOutcome(closeReason: 'ended', messageCount: 1)),
        isFalse);
    expect(prompter.requests, 0);
  });

  test('90 gün dolmadan tekrar sorulmaz; dolunca sorulur', () async {
    await store.writeCompletedSessions(5);
    expect(await policy().onSessionClosed(good), isTrue);
    now = now.add(const Duration(days: 89));
    expect(await policy().onSessionClosed(good), isFalse);
    now = now.add(const Duration(days: 2));
    expect(await policy().onSessionClosed(good), isTrue);
    expect(prompter.requests, 2);
  });

  test('Play değerlendirmesi kullanılamıyorsa sorulmaz, zaman yazılmaz', () async {
    await store.writeCompletedSessions(2);
    prompter.available = false;
    expect(await policy().onSessionClosed(good), isFalse);
    expect(await store.readLastAskedMs(), isNull);
  });

  test('depo hatası → sorulmaz (sessizce)', () async {
    final p = ReviewPolicy(prompter: prompter, store: _BrokenStore(), now: () => now);
    expect(await p.onSessionClosed(good), isFalse);
    expect(prompter.requests, 0);
  });
}

class _BrokenStore extends InMemoryReviewStateStore {
  @override
  Future<int> readCompletedSessions() async => throw Exception('storage');
}
