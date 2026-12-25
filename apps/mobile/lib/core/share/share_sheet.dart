import 'package:flutter/services.dart';

import '../safe_log.dart';

/// İşletim sisteminin paylaşım sayfası (Android: ACTION_SEND chooser).
///
/// Paket eklenmedi: tek bir Intent için üçüncü taraf bağımlılık gereksiz. Paylaşılan metin
/// (davet linki) LOGLANMAZ.
class ShareSheet {
  ShareSheet({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('tokengate/share');

  final MethodChannel _channel;

  /// Paylaşım sayfasını açar. Platform desteklemiyorsa false döner — çağıran panoya
  /// kopyalamaya düşmelidir.
  Future<bool> shareText(String text, {String? subject}) async {
    try {
      await _channel.invokeMethod<bool>('shareText', {'text': text, 'subject': subject});
      SafeLog.event('share_opened', const {});
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
