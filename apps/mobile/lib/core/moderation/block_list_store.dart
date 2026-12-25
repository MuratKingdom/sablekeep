import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../safe_log.dart';

/// YEREL engelleme listesi (Play UGC). Sunucu kimin kimi engellediğini BİLMEZ.
///
/// Anahtar, peer'ın X25519 `identityPub`'ıdır (base64). Kimlik cihaz başına uzun
/// ömürlüdür (SelfKeyStore) → engellenen kişi sonraki odalarda da tanınır. Hesap
/// olmadığı için bu, "kişiyi" tanımanın tek dürüst yoludur; uygulamayı silip yeniden
/// kuran biri yeni kimlikle gelir (bunu vaat etmiyoruz).
abstract interface class BlockListStore {
  Future<Set<String>> load();
  Future<void> add(String identityPub);
}

/// Test/demo deposu.
class InMemoryBlockListStore implements BlockListStore {
  InMemoryBlockListStore([Set<String> initial = const {}]) : _ids = {...initial};
  final Set<String> _ids;

  @override
  Future<Set<String>> load() async => Set.unmodifiable(_ids);

  @override
  Future<void> add(String identityPub) async => _ids.add(identityPub);
}

/// Üretim deposu — diğer cihaz kayıtlarıyla aynı güvenli depo (yedeğe girmez).
/// Tek anahtar altında JSON dizi tutulur; bozuk kayıt boş liste sayılır (çökme yok).
class SecureStorageBlockListStore implements BlockListStore {
  SecureStorageBlockListStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  static const String _key = 'tg_blocked_identities';
  final FlutterSecureStorage _storage;

  @override
  Future<Set<String>> load() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) throw const FormatException('not a list');
      return Set.unmodifiable(decoded.whereType<String>());
    } on FormatException {
      // İçerik loglanmaz (kimlikler); yalnız olay.
      SafeLog.event('block_list_corrupt');
      return const {};
    }
  }

  @override
  Future<void> add(String identityPub) async {
    final next = {...await load(), identityPub};
    await _storage.write(key: _key, value: jsonEncode(next.toList()));
  }
}
