import 'package:flutter/services.dart';

/// Yasal sayfaların kökü (docs/legal → sablekeep.com). Derlemede değiştirilebilir:
/// --dart-define=TG_LEGAL_BASE_URL=https://… (yalnız https açılır).
const String kLegalBaseUrl =
    String.fromEnvironment('TG_LEGAL_BASE_URL', defaultValue: 'https://sablekeep.com');

/// 3.10 — dile göre yasal sayfa adresleri (gizlilik, kullanım şartları, çocuk güvenliği
/// standartları). TR sayfaları /tr altında, Türkçe yollarla; diğer her dil → EN.
class LegalLinks {
  const LegalLinks._(this.privacy, this.terms, this.childSafety);

  final String privacy;
  final String terms;
  final String childSafety;

  static LegalLinks forLanguage(String languageCode, {String base = kLegalBaseUrl}) =>
      languageCode == 'tr'
          ? LegalLinks._('$base/tr/gizlilik', '$base/tr/sartlar', '$base/tr/cocuk-guvenligi')
          : LegalLinks._('$base/privacy', '$base/terms', '$base/child-safety');
}

/// Play mağaza sayfası — in_app_review açamazsa tarayıcı yedeği.
const String kPlayListingUrl =
    'https://play.google.com/store/apps/details?id=com.foxroot.sablekeep';

/// Bir adresi tarayıcıda açar; açılamazsa false.
typedef UrlOpener = Future<bool> Function(String url);

/// Harici köprü (Android ACTION_VIEW / ACTION_SENDTO). Paket eklenmedi; YALNIZ https
/// sayfa ve mailto taslağı açılır.
class ExternalLinks {
  ExternalLinks({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('tokengate/links');

  final MethodChannel _channel;

  Future<bool> open(String url) async {
    if (Uri.tryParse(url)?.scheme != 'https') return false;
    return _invoke('openUrl', {'url': url});
  }

  /// Kullanıcının e-posta uygulamasında hazır bir taslak açar (Android ACTION_SENDTO).
  /// YALNIZ mailto şeması; e-posta uygulaması yoksa false → çağıran panoya kopyalar.
  /// Taslağı kullanıcı görür ve kendisi gönderir; uygulama hiçbir şeyi otomatik yollamaz.
  Future<bool> composeEmail(Uri mailto) async {
    if (mailto.scheme != 'mailto') return false;
    return _invoke('composeEmail', {'uri': mailto.toString()});
  }

  Future<bool> _invoke(String method, Map<String, String> args) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
