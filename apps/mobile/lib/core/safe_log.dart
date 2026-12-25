import 'package:flutter/foundation.dart';

/// İçeriksiz logger. plaintext/token/JWT/private/shared/mediaKey/ct ASLA loglanmaz.
/// Yalnız olay türü + içeriksiz bağlam (roomId/memberId/durum) izinli.
class SafeLog {
  static void event(String name, [Map<String, Object?> ctx = const {}]) {
    // Üretimde structured logger'a bağlanır; debug'da yalnız debugPrint.
    if (kDebugMode) {
      debugPrint('[tokengate] $name ${ctx.entries.map((e) => '${e.key}=${e.value}').join(' ')}');
    }
  }
}
