import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Peer identity DEĞİŞTİ — bloklayıcı uyarı (premium Tg sunumu).
/// Otomatik trust YOK; yeniden doğrulama gerekir.
class PeerIdentityChangedSheet extends StatelessWidget {
  final VoidCallback onReverify;
  const PeerIdentityChangedSheet({super.key, required this.onReverify});

  @override
  Widget build(BuildContext context) {
    // KASA katmanı: koyu grafit sheet. Kimlik-değişti = SINIR UYARISI →
    // tam-genişlik [TgAlertSlab] (kenardan kenara, taralı kenar). "verified"
    // yolu tek birincil eylem (brand) olarak kalır.
    final l = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius:
          const BorderRadius.vertical(top: Radius.circular(Tg.radiusLg)),
      child: Container(
        decoration: const BoxDecoration(
          color: Tg.vaultSurface,
          border: Border(top: BorderSide(color: Tg.vaultBorder)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sürükleme tutamağı.
            Container(
              margin: const EdgeInsets.only(top: Tg.s12),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Tg.vaultBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: Tg.s16),
            // İMZA: sınırı UYARAN tam-genişlik alert bandı (kenardan kenara).
            TgAlertSlab(
              icon: Icons.lock_reset_rounded,
              title: l.identityChangedTitle,
              detail: l.identityChangedDetail,
            ),
            Padding(
              padding: const EdgeInsets.all(Tg.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Dürüstlük satırı — kasa zemininde okunur mürekkep.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: Tg.vaultInkMuted,
                      ),
                      const SizedBox(width: Tg.s8),
                      Expanded(
                        child: Text(
                          l.identityChangedNote,
                          style: Tg.caption.copyWith(color: Tg.vaultInkMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Tg.s20),
                  // Birincil eylem: brand (SINIRI ÇİZER) — alert DEĞİL.
                  TgPrimaryButton(
                    key: const Key('reverify_button'),
                    label: l.identityChangedReverify,
                    icon: Icons.verified_user_rounded,
                    onPressed: onReverify,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
