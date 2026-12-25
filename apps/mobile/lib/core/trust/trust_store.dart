import 'dart:async';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';

/// Identity doğrulama (MITM'e karşı). Yalnız PUBLIC key + domain separation.
/// private key / shared secret HİÇBİR hesaba girmez.
const String safetyDomain = 'tokengate-safety-v1';
final _hmac = Hmac.sha256();

Future<List<int>> _mac(String purpose, String pub, [String? roomId]) async {
  final parts = [safetyDomain, purpose, pub, if (roomId != null) roomId];
  final mac = await _hmac.calculateMac(
    utf8.encode(parts.join('')),
    secretKey: SecretKey(utf8.encode(safetyDomain)),
  );
  return mac.bytes;
}

/// Tek identity için okunabilir fingerprint (4'lü hex grupları). Oda-bağımsız.
Future<String> fingerprintIdentity(String identityPub) async {
  final bytes = await _mac('fpr', identityPub);
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  final groups = <String>[];
  for (var i = 0; i < hex.length; i += 4) {
    groups.add(hex.substring(i, i + 4 > hex.length ? hex.length : i + 4));
  }
  return groups.join(' ');
}

/// Bir identity için 30 haneli sayısal parmak izi (5-byte chunk → mod 100000 → pad5).
Future<String> _numericFingerprint(String identityPub, [String? roomId]) async {
  final b = await _mac('num', identityPub, roomId);
  final sb = StringBuffer();
  for (var g = 0; g < 6; g++) {
    var n = 0;
    for (var i = 0; i < 5; i++) {
      n = (n << 8) | b[g * 5 + i];
    }
    sb.write((n % 100000).toString().padLeft(5, '0'));
  }
  return sb.toString();
}

/// İki tarafın PUBLIC key'lerinden 60 haneli safety number (sıralı → her iki tarafta AYNI).
Future<String> createSafetyNumber(String selfPub, String peerPub, [String? roomId]) async {
  final a = await _numericFingerprint(selfPub, roomId);
  final b = await _numericFingerprint(peerPub, roomId);
  final ordered = [a, b]..sort();
  final combined = ordered[0] + ordered[1];
  final groups = <String>[];
  for (var i = 0; i < combined.length; i += 5) {
    groups.add(combined.substring(i, i + 5));
  }
  return groups.join(' ');
}

enum TrustStatus { unverified, verified, changed }

class PeerTrust {
  final String peerId;
  final String identityPub;
  final String fingerprint;
  final TrustStatus status;
  final int lastSeen;
  const PeerTrust({
    required this.peerId,
    required this.identityPub,
    required this.fingerprint,
    required this.status,
    required this.lastSeen,
  });
  PeerTrust copyWith({TrustStatus? status, int? lastSeen, String? identityPub, String? fingerprint}) => PeerTrust(
        peerId: peerId,
        identityPub: identityPub ?? this.identityPub,
        fingerprint: fingerprint ?? this.fingerprint,
        status: status ?? this.status,
        lastSeen: lastSeen ?? this.lastSeen,
      );

  // Kalıcı depolama serileştirmesi — YALNIZ fingerprint/status/lastSeen/pub; plaintext MESAJ YOK.
  Map<String, dynamic> toJson() => {
        'peerId': peerId,
        'identityPub': identityPub,
        'fingerprint': fingerprint,
        'status': status.name,
        'lastSeen': lastSeen,
      };

  static PeerTrust fromJson(Map<String, dynamic> j) => PeerTrust(
        peerId: j['peerId'] as String,
        identityPub: j['identityPub'] as String,
        fingerprint: j['fingerprint'] as String,
        status: TrustStatus.values.firstWhere(
          (s) => s.name == j['status'],
          orElse: () => TrustStatus.unverified,
        ),
        lastSeen: (j['lastSeen'] as num).toInt(),
      );
}

/// Trust kalıcılık adaptörü. ÜRETİM: `flutter_secure_storage` ile Keychain (iOS) /
/// EncryptedSharedPreferences (Android) üzerine yazılır → key-change tespiti RESTART'ta
/// hayatta kalır (cross-session TOFU). YALNIZ fingerprint/status/lastSeen saklanır.
abstract interface class TrustPersistence {
  Future<Map<String, PeerTrust>> load();
  Future<void> save(String peerId, PeerTrust trust);
}

/// Bellek-içi adaptör (test/varsayılan). Kalıcılık YOK → trust session-scoped kalır.
/// Bir üretim adaptörü enjekte edilmezse davranış eski (session-scoped) davranıştır.
class InMemoryTrustPersistence implements TrustPersistence {
  final Map<String, Map<String, dynamic>> _store = {};

  @override
  Future<Map<String, PeerTrust>> load() async =>
      _store.map((k, v) => MapEntry(k, PeerTrust.fromJson(v)));

  @override
  Future<void> save(String peerId, PeerTrust trust) async {
    _store[peerId] = trust.toJson();
  }
}

class KeyChangeResult {
  final bool changed;
  final bool firstSeen;
  final String? previousIdentityPub;
  final TrustStatus status;
  const KeyChangeResult({
    required this.changed,
    required this.firstSeen,
    required this.status,
    this.previousIdentityPub,
  });
}

/// CLIENT trust store — plaintext MESAJ TUTMAZ; yalnız fingerprint/status/lastSeen.
///
/// KALICILIK: Bir [TrustPersistence] adaptörü enjekte edilirse (üretim: Keychain /
/// EncryptedSharedPreferences via flutter_secure_storage) gözlemler kalıcı yazılır ve
/// [restore] ile restart sonrası geri yüklenir → cross-session key-change tespiti çalışır.
/// Adaptör verilmezse trust yalnız BELLEKTE (session-scoped) tutulur ve restart'ta kaybolur.
class TrustStore {
  TrustStore({TrustPersistence? persistence}) : _persistence = persistence;

  final Map<String, PeerTrust> _map = {};
  final TrustPersistence? _persistence;

  PeerTrust? get(String peerId) => _map[peerId];
  List<PeerTrust> all() => _map.values.toList();

  /// Kalıcı depodan (varsa) fingerprint/status kayıtlarını yükler — restart sonrası TOFU
  /// devamlılığı. İlk kullanımdan (observe/connect) ÖNCE çağrılmalı.
  Future<void> restore() async {
    final p = _persistence;
    if (p == null) return;
    final loaded = await p.load();
    _map
      ..clear()
      ..addAll(loaded);
  }

  Future<void> _persist(String peerId) async {
    final p = _persistence;
    final t = _map[peerId];
    if (p == null || t == null) return;
    await p.save(peerId, t);
  }

  /// Peer identity gözlemler + KEY CHANGE algılar. Değişimde otomatik trust YOK ('changed').
  Future<KeyChangeResult> observe(String peerId, String identityPub, int now) async {
    final fp = await fingerprintIdentity(identityPub);
    final existing = _map[peerId];
    if (existing == null) {
      _map[peerId] = PeerTrust(peerId: peerId, identityPub: identityPub, fingerprint: fp, status: TrustStatus.unverified, lastSeen: now);
      await _persist(peerId);
      return const KeyChangeResult(changed: false, firstSeen: true, status: TrustStatus.unverified);
    }
    if (existing.identityPub != identityPub) {
      _map[peerId] = existing.copyWith(identityPub: identityPub, fingerprint: fp, status: TrustStatus.changed, lastSeen: now);
      await _persist(peerId);
      return KeyChangeResult(changed: true, firstSeen: false, previousIdentityPub: existing.identityPub, status: TrustStatus.changed);
    }
    _map[peerId] = existing.copyWith(lastSeen: now, fingerprint: fp);
    await _persist(peerId);
    return KeyChangeResult(changed: false, firstSeen: false, status: existing.status);
  }

  bool markVerified(String peerId, int now) {
    final r = _map[peerId];
    if (r == null) return false;
    _map[peerId] = r.copyWith(status: TrustStatus.verified, lastSeen: now);
    unawaited(_persist(peerId));
    return true;
  }
}
