/// 3.12 — uygulama sürümü (semver). Paket eklenmedi: build betiği
/// `--dart-define=TG_APP_VERSION=1.0.0+18` geçer; verilmezse pubspec'teki semver.
/// Ayarlar ekranında ve (açıksa) içeriksiz hata sayacında kullanılır.
const String kAppVersion = String.fromEnvironment('TG_APP_VERSION', defaultValue: '1.0.0');
