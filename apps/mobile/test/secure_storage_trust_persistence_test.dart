import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/core/trust/secure_storage_trust_persistence.dart';

// M14 — SecureStorageTrustPersistence saf mantığı: platform kanalı in-memory mock'lanır (cihaz
// gerekmez). Prefix izolasyonu + save→load round-trip + bozuk kayıt fail-safe doğrulanır.
// (Gerçek Keychain/EncryptedSharedPreferences kalıcılığı ancak cihazda doğrulanır — kapsam dışı.)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> store;

  setUp(() {
    store = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
      switch (call.method) {
        case 'write':
          store[args['key'] as String] = args['value'] as String;
          return null;
        case 'read':
          return store[args['key'] as String];
        case 'readAll':
          return Map<String, String>.from(store);
        case 'delete':
          store.remove(args['key'] as String);
          return null;
        case 'containsKey':
          return store.containsKey(args['key'] as String);
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('save→load round-trip: fingerprint/status/lastSeen/pub geri yüklenir', () async {
    final p = SecureStorageTrustPersistence();
    const trust = PeerTrust(
      peerId: 'm-a',
      identityPub: 'ISA_PUB',
      fingerprint: 'ab12 cd34',
      status: TrustStatus.verified,
      lastSeen: 123456,
    );

    await p.save('m-a', trust);
    final loaded = await p.load();

    expect(loaded.containsKey('m-a'), isTrue);
    expect(loaded['m-a']!.status, TrustStatus.verified);
    expect(loaded['m-a']!.identityPub, 'ISA_PUB');
    expect(loaded['m-a']!.fingerprint, 'ab12 cd34');
    expect(loaded['m-a']!.lastSeen, 123456);
    // Kalıcı yazımda plaintext mesaj / secret YOK — yalnız beklenen alanlar.
    expect(store.length, 1);
    expect(store.keys.single.startsWith('tg_trust_v1_'), isTrue);
  });

  test('load prefix izolasyonu: TokenGate dışı secure-storage anahtarları yok sayılır', () async {
    store['other_plugin_key'] = 'garbage';
    store['auth_token'] = 'xyz';

    final loaded = await SecureStorageTrustPersistence().load();

    expect(loaded, isEmpty);
  });

  test('bozuk kayıt fail-safe: geçersiz JSON atlanır (crash yok, first-seen\'e döner)', () async {
    store['tg_trust_v1_m-x'] = 'not-json{';

    final loaded = await SecureStorageTrustPersistence().load();

    expect(loaded.containsKey('m-x'), isFalse);
  });

  test('değişen status kaydı üzerine yazılır (son gözlem kazanır)', () async {
    final p = SecureStorageTrustPersistence();
    await p.save('m-a',
        const PeerTrust(peerId: 'm-a', identityPub: 'K1', fingerprint: 'f1', status: TrustStatus.unverified, lastSeen: 1));
    await p.save('m-a',
        const PeerTrust(peerId: 'm-a', identityPub: 'K2', fingerprint: 'f2', status: TrustStatus.changed, lastSeen: 2));

    final loaded = await p.load();
    expect(loaded['m-a']!.status, TrustStatus.changed);
    expect(loaded['m-a']!.identityPub, 'K2');
  });
}
