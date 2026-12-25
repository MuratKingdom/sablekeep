import 'package:in_app_review/in_app_review.dart';

import '../safe_log.dart';

/// 4.15 — mağaza değerlendirme köprüsü (testte sahte). Android'de Google Play In-App
/// Review API'si: uygulama puanı/yorumu GÖRMEZ, hiçbir veri göndermez.
abstract interface class ReviewPrompter {
  Future<bool> isAvailable();
  Future<void> requestReview();

  /// Play mağaza sayfasını açar (Ayarlar → "Google Play'de değerlendir").
  Future<bool> openStoreListing();
}

class InAppReviewPrompter implements ReviewPrompter {
  InAppReviewPrompter({InAppReview? plugin}) : _plugin = plugin ?? InAppReview.instance;

  final InAppReview _plugin;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _plugin.isAvailable();
    } on Object catch (e) {
      SafeLog.event('review_unavailable', {'type': e.runtimeType.toString()});
      return false;
    }
  }

  @override
  Future<void> requestReview() async {
    try {
      await _plugin.requestReview();
    } on Object catch (e) {
      // Play kotası/servis yok → sessizce geçilir; kullanıcı akışı etkilenmez.
      SafeLog.event('review_request_failed', {'type': e.runtimeType.toString()});
    }
  }

  @override
  Future<bool> openStoreListing() async {
    try {
      await _plugin.openStoreListing();
      return true;
    } on Object catch (e) {
      SafeLog.event('store_listing_failed', {'type': e.runtimeType.toString()});
      return false;
    }
  }
}
