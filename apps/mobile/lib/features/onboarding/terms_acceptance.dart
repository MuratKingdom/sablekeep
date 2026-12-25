import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Kabul edilen şartların sürümü. Kullanım şartları veya gizlilik politikası ÖNEMLİ ölçüde
/// değişince artırılır → ilk açılış ekranı herkese yeniden gösterilir.
// 2026-10-06: şartlar güncellendi (çocuk güvenliği standartları, isteğe bağlı hata sayacı)
// → herkes yeniden onaylar (bilinçli).
const String kTermsVersion = '2026-10-06';

/// Şart kabulünün cihazdaki kaydı (yalnız sürüm dizesi; kimlik/zaman damgası YOK).
abstract interface class TermsAcceptanceStore {
  Future<String?> read();
  Future<void> write(String version);
}

/// Üretim deposu — diğer cihaz kayıtlarıyla aynı güvenli depo. Yedeğe girmez
/// (allowBackup=false): uygulama yeniden kurulunca şartlar yeniden sorulur.
class SecureStorageTermsAcceptance implements TermsAcceptanceStore {
  SecureStorageTermsAcceptance({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  static const String _key = 'tg_terms_accepted';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String version) => _storage.write(key: _key, value: version);
}
