import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/moderation/block_list_store.dart';

// Engelleme listesi YEREL tutulur (sunucu kim kimi engelledi bilmez). Anahtar, cihaz başına
// uzun ömürlü X25519 identityPub'dır → engellenen kişi sonraki odalarda da tanınır.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('InMemoryBlockListStore', () {
    test('ekle → yükle; tekrar ekleme kümeyi büyütmez', () async {
      final s = InMemoryBlockListStore();
      expect(await s.load(), isEmpty);
      await s.add('PK_A');
      await s.add('PK_A');
      await s.add('PK_B');
      expect(await s.load(), {'PK_A', 'PK_B'});
    });

    test('load dışarıya değiştirilemez kopya verir', () async {
      final s = InMemoryBlockListStore({'PK_A'});
      final loaded = await s.load();
      expect(() => loaded.add('PK_X'), throwsUnsupportedError);
    });
  });

  group('SecureStorageBlockListStore', () {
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
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('add → yeni örnekle load (kalıcı round-trip)', () async {
      await SecureStorageBlockListStore().add('PK_A');
      await SecureStorageBlockListStore().add('PK_B');
      expect(await SecureStorageBlockListStore().load(), {'PK_A', 'PK_B'});
      expect(store.keys, ['tg_blocked_identities']);
    });

    test('bozuk kayıt → boş küme (fail-safe, çökme yok)', () async {
      store['tg_blocked_identities'] = '{not json';
      expect(await SecureStorageBlockListStore().load(), isEmpty);
      store['tg_blocked_identities'] = '{"a":1}';
      expect(await SecureStorageBlockListStore().load(), isEmpty);
    });
  });
}
