import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'client_crypto_bridge.dart';

/// KALICI KİMLİK (2026-09-01) — uzun ömürlü Ed25519/X25519 kimlik materyali cihazın
/// güvenli deposunda (iOS Keychain / Android EncryptedSharedPreferences) saklanır.
///
/// NEDEN: Kimlik her uygulama açılışında yeniden üretiliyordu. Teslim metni ise
/// "SDP gönderenin UZUN ÖMÜRLÜ kimliğiyle imzalanır" ve "sonraki temaslarda
/// yakalanır" diyordu — iddia kodun önündeydi. Kimlik artık gerçekten uzun ömürlü.
///
/// NE SAKLANIR: yalnız iki adet 32 baytlık TOHUM (identity kx + signing). Bunlardan
/// anahtar çiftleri deterministik olarak yeniden kurulur.
///
/// NE SAKLANMAZ: **ephemeral anahtar**. Her oturumda YENİDEN üretilir — ileri gizlilik
/// (forward secrecy) buna dayanır; kalıcılaştırmak geçmiş oturumları da çözülebilir
/// yapardı. Mesaj, medya, paylaşılan sır ve oturum anahtarı da asla yazılmaz.
///
/// BEDELİ (dürüstçe): cihazda artık uzun ömürlü bir tanımlayıcı var. Cihaza el konulursa
/// "bu cihaz bu kimliğe sahip" çıkarımı yapılabilir. Karşılığında güvenlik numarası
/// doğrulaması anlam kazanır ve kimlik değişimi gerçekten bir sinyal hâline gelir.
abstract class SelfKeyPersistence {
  Future<String?> read();
  Future<void> write(String value);
}

/// ÜRETİM deposu — flutter_secure_storage. Trust kayıtlarıyla aynı platform mekanizması.
class SecureStorageSelfKeys implements SelfKeyPersistence {
  SecureStorageSelfKeys({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  static const String _key = 'tg_selfkeys_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}

/// Kimlik deposunun neden kullanılamadığı (İÇERİKSİZ — kayıt/tohum taşımaz).
enum SelfKeyFailure {
  /// Güvenli depo okunamadı (Keystore hatası, kilitli cihaz, platform istisnası…).
  readFailed,

  /// Kayıt VAR ama çözülemiyor (bozuk JSON, beklenmeyen sürüm, yanlış uzunluk).
  corrupt,

  /// Yeni kimlik üretildi ama kalıcı yazılamadı.
  writeFailed,
}

/// Kimlik yüklenemedi/yazılamadı. Mesajı kayıt içeriğini ya da ham platform hatasını
/// TAŞIMAZ (yalnız tür) — loglara/ekrana güvenle verilebilir.
class SelfKeyStoreException implements Exception {
  const SelfKeyStoreException(this.kind);
  final SelfKeyFailure kind;
  @override
  String toString() => 'SelfKeyStoreException(${kind.name})';
}

/// Tohumları okur, yoksa üretip yazar; her çağrıda TAZE ephemeral ile [SelfKeys] kurar.
///
/// 2026-10 (ship-readiness): "hiç kayıt yok" (ilk kurulum) ile "kayıt okunamadı"
/// ARTIK AYRI. Eskiden okuma hatası yukarı sızıyor (sonsuz spinner), bozuk kayıt ise
/// SESSİZCE yeni kimlikle eziliyordu — kullanıcının konuştuğu herkes bir "güvenlik
/// anahtarı değişti" uyarısı görüyor, doğrulanmış güvenlik numaraları boşa gidiyordu
/// ve kullanıcının bundan haberi olmuyordu. Artık mevcut bir kimlik ASLA kendiliğinden
/// değiştirilmez: hata [SelfKeyStoreException] olarak yükselir; yeni kimlik yalnız
/// kullanıcı açıkça isterse [resetWithNewIdentity] ile yazılır.
class SelfKeyStore {
  const SelfKeyStore(this._persistence);

  static const int _seedLen = 32;
  static const int _version = 1;

  final SelfKeyPersistence _persistence;

  /// Kayıt yoksa (ilk kurulum) yeni kimlik üretip yazar; varsa onu döndürür.
  /// Okuma hatası / bozuk kayıt / yazma hatası → [SelfKeyStoreException].
  Future<SelfKeys> loadOrCreate() async {
    final String? raw;
    try {
      raw = await _persistence.read();
    } on Object {
      throw const SelfKeyStoreException(SelfKeyFailure.readFailed);
    }
    if (raw == null || raw.isEmpty) return _createAndWrite(); // ilk kurulum
    final seeds = _decode(raw);
    if (seeds == null) throw const SelfKeyStoreException(SelfKeyFailure.corrupt);
    return SelfKeys.fromSeeds(idSeed: seeds.$1, signSeed: seeds.$2);
  }

  /// KULLANICI AÇIKÇA ONAYLADIĞINDA: yeni kimlik üretir ve mevcut kaydın (bozuk ya da
  /// okunamayan) yerine yazar. Otomatik hiçbir yoldan çağrılmaz.
  Future<SelfKeys> resetWithNewIdentity() => _createAndWrite();

  Future<SelfKeys> _createAndWrite() async {
    final idSeed = _randomSeed();
    final signSeed = _randomSeed();
    try {
      await _persistence.write(jsonEncode({
        'v': _version,
        'idSeed': base64.encode(idSeed),
        'signSeed': base64.encode(signSeed),
      }));
    } on Object {
      throw const SelfKeyStoreException(SelfKeyFailure.writeFailed);
    }
    return SelfKeys.fromSeeds(idSeed: idSeed, signSeed: signSeed);
  }

  /// Kayıt çözülemiyorsa (bozuk JSON / bilinmeyen sürüm / yanlış uzunluk) null.
  /// null burada "ilk kurulum" DEMEK DEĞİLDİR — çağıran bunu hata sayar.
  (List<int>, List<int>)? _decode(String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map || map['v'] != _version) return null;
      final id = base64.decode(map['idSeed'] as String);
      final sign = base64.decode(map['signSeed'] as String);
      if (id.length != _seedLen || sign.length != _seedLen) return null;
      return (id, sign);
    } on Object {
      return null;
    }
  }

  static List<int> _randomSeed() {
    final rnd = Random.secure(); // platform CSPRNG
    return List<int>.generate(_seedLen, (_) => rnd.nextInt(256));
  }
}
