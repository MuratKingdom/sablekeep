import 'package:flutter/material.dart';
import '../../core/trust/trust_store.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// G1 — [TrustBanner.label]'ın yerelleştirilmiş karşılığı (ekranda gösterilen metin).
/// [trustBanner] saf kalır (renk/ikon/bloklama kararı); metin UI'da çözülür.
String trustBannerLabel(AppLocalizations l, TrustStatus status) =>
    switch (status) {
      TrustStatus.unverified => l.chatTrustUnverified,
      TrustStatus.verified => l.chatTrustVerified,
      TrustStatus.changed => l.chatTrustChanged,
    };

/// Trust durumu → UI sunumu (pure, test edilebilir).
class TrustBanner {
  final String label;
  final bool isBlocking; // changed → bloklayıcı uyarı
  final Color color;
  final IconData icon;
  const TrustBanner(this.label, this.isBlocking, this.color, this.icon);
}

/// Renkler KASA (koyu sohbet) zemini için seçilir — banner yalnız sohbette kullanılır.
TrustBanner trustBanner(TrustStatus status) {
  switch (status) {
    // unverified/bekliyor → altın (kırmızı DEĞİL): sınırı uyarmaz, durumu bekletir.
    case TrustStatus.unverified:
      return const TrustBanner('Unverified secure session', false,
          Tg.goldVault, Icons.gpp_maybe_rounded);
    // verified/OK → başarı yeşili. Bordo/kırmızı "tehlike" okunur; doğrulanmış
    // durumda KULLANILMAZ.
    case TrustStatus.verified:
      return const TrustBanner('Verified secure session', false, Tg.okOnVault,
          Icons.verified_user_rounded);
    // changed → alert (sınırı uyarır): tam bloklayıcı MITM sinyali.
    case TrustStatus.changed:
      return const TrustBanner('Security key changed — verify again', true,
          Tg.alertOnVault, Icons.lock_reset_rounded);
  }
}
