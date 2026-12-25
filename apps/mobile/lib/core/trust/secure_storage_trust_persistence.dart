import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'trust_store.dart';

/// M14 — ÜRETİM trust kalıcılığı: peer gözlemleri (YALNIZ fingerprint/status/lastSeen/identityPub;
/// PeerTrust.toJson) güvenli depoya yazılır — Keychain (iOS) / EncryptedSharedPreferences (Android)
/// via flutter_secure_storage. Böylece key-change (MITM) tespiti app RESTART'ında hayatta kalır
/// (cross-session TOFU). plaintext MESAJ / private key / shared secret ASLA yazılmaz (invariant #1/#2).
///
/// YALNIZ üretim kompozisyon kökünde (app.dart, live mod) kurulur; test/widget yollarında platform
/// kanalları yoktur → TrustStore persistence'sız (session-scoped) varsayılanla kalır.
class SecureStorageTrustPersistence implements TrustPersistence {
  SecureStorageTrustPersistence({FlutterSecureStorage? storage})
      : _storage = storage ??
            // Android: varsayılan şifreli depo (custom cipher). iOS: Keychain, ilk-kilit-açma sonrası.
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  // Namespace: yalnız TokenGate trust kayıtlarını süpür (başka secure-storage anahtarlarına dokunma).
  static const String _prefix = 'tg_trust_v1_';

  final FlutterSecureStorage _storage;

  @override
  Future<Map<String, PeerTrust>> load() async {
    final all = await _storage.readAll();
    final out = <String, PeerTrust>{};
    for (final entry in all.entries) {
      if (!entry.key.startsWith(_prefix)) continue;
      final peerId = entry.key.substring(_prefix.length);
      final trust = _tryDecode(entry.value);
      if (trust != null) out[peerId] = trust;
    }
    return out;
  }

  @override
  Future<void> save(String peerId, PeerTrust trust) async {
    await _storage.write(key: '$_prefix$peerId', value: jsonEncode(trust.toJson()));
  }

  // Bozuk kayıt fail-safe: null döner → o peer en kötü ihtimalle 'first-seen' (unverified) olur,
  // asla sessizce 'verified' sayılmaz.
  PeerTrust? _tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PeerTrust.fromJson(decoded);
    } on FormatException {
      return null;
    }
  }
}
