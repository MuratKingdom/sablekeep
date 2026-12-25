import 'package:flutter/services.dart';
import '../safe_log.dart';

/// Faz 6.15 — süreli davet linki: `sablekeep://join?t=tg_...` (TOKEN_LIFECYCLE §7).
///
/// GÜVENLİK:
///  - Link/token ASLA loglanmaz (yalnız içeriksiz "deeplink_join" olayı).
///  - SIKI doğrulama: yalnız BİLİNEN şema + `join` host'u + `tg_` prefix'li,
///    URL-safe, makul uzunlukta token kabul edilir. Şema-dışı link YOK SAYILIR
///    (deep link injection'a karşı fail-closed; bkz. güvenlik kuralları).
final RegExp _tokenPattern = RegExp(r'^tg_[A-Za-z0-9_-]{16,128}$');

/// Üretilen linklerde kullanılan kanonik şema (marka: Sablekeep).
const String kJoinLinkScheme = 'sablekeep';

/// Kabul edilen şemalar. `tokengate` yalnız GERİYE-UYUM içindir: marka geçişi
/// öncesi dağıtılmış QR/davet linkleri kırılmasın diye açık tutuluyor. Liste
/// kapalıdır — buraya eklenmeyen hiçbir şema kabul edilmez.
const Set<String> kAcceptedJoinLinkSchemes = {kJoinLinkScheme, 'tokengate'};

/// Paylaşılan davet linkinin kökü. `sablekeep://` WhatsApp/SMS/e-postada tıklanabilir
/// görünmez; paylaşım https üzerinden yapılır ve Android App Links uygulamayı açar.
/// Derlemede değiştirilebilir: `--dart-define=TG_INVITE_BASE_URL=https://join.example.com`.
const String kInviteLinkBase =
    String.fromEnvironment('TG_INVITE_BASE_URL', defaultValue: 'https://join.sablekeep.com');

/// [kInviteLinkBase]'in host'u — yalnız bu host'tan gelen https davetleri kabul edilir.
final Set<String> kInviteLinkHosts = {Uri.parse(kInviteLinkBase).host};

/// Paylaşılabilir davet linki: `https://<host>/#t=<kod>`. Kod URL PARÇASINDADIR — tarayıcı
/// parçayı sunucuya göndermez; davet kodu web sunucusuna (ve onun önündeki hiçbir
/// katmana) ulaşmaz. Uygulama kurulu değilse statik sayfa kodu tarayıcıda okur.
String buildInviteLink(String token, {String base = kInviteLinkBase}) {
  final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return '$root/#t=$token';
}

/// Linkten davet token'ını çıkarır; geçersiz/şema-dışı → null (sessiz red).
///
/// Kabul edilenler (kapalı liste):
///  - `https://<inviteHosts içindeki host>/#t=tg_...` (paylaşılan davet; YALNIZ parça)
///  - `sablekeep://join?t=tg_...` ve geriye-uyum `tokengate://join?t=tg_...`
String? parseJoinToken(String? link, {Set<String>? inviteHosts}) {
  if (link == null || link.isEmpty) return null;
  final uri = Uri.tryParse(link);
  if (uri == null) return null;
  final String? t;
  if (uri.scheme == 'https') {
    // Host TAM eşleşmeli: join.sablekeep.com.evil.io gibi linkler kod sokamaz.
    if (!(inviteHosts ?? kInviteLinkHosts).contains(uri.host)) return null;
    t = Uri.splitQueryString(uri.fragment)['t'];
  } else if (kAcceptedJoinLinkSchemes.contains(uri.scheme) && uri.host == 'join') {
    t = uri.queryParameters['t'];
  } else {
    return null;
  }
  if (t == null || !_tokenPattern.hasMatch(t)) return null;
  return t;
}

/// Native deep link köprüsü. Soğuk başlangıç linki `getInitialLink` ile bir kez
/// teslim edilir; uygulama açıkken gelenler `onLink` callback'iyle düşer.
class DeepLinks {
  static const MethodChannel _channel = MethodChannel('tokengate/deeplink');
  final MethodChannel platform;
  DeepLinks({MethodChannel? platform}) : platform = platform ?? _channel;

  /// Soğuk başlangıç join token'ı (yoksa/geçersizse null).
  Future<String?> initialJoinToken() async {
    try {
      final link = await platform.invokeMethod<String?>('getInitialLink');
      final token = parseJoinToken(link);
      if (token != null) SafeLog.event('deeplink_join', const {'source': 'initial'});
      return token;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null; // test/desktop — deep link yok
    }
  }

  /// Uygulama açıkken gelen join linklerini dinler (geçersiz linkler süzülür).
  void listen(void Function(String token) onJoinToken) {
    platform.setMethodCallHandler((call) async {
      if (call.method == 'onLink') {
        final token = parseJoinToken(call.arguments as String?);
        if (token != null) {
          SafeLog.event('deeplink_join', const {'source': 'runtime'});
          onJoinToken(token);
        }
      }
      return null;
    });
  }

  void dispose() => platform.setMethodCallHandler(null);
}
