import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Safety number doğrulama ekranı — Swiss Vault KAĞIT katmanı. 60 haneli kod ile
/// peer identity out-of-band doğrulanır. private/shared/token/JWT İÇERMEZ.
/// QR doğrulama BİLEREK yok: QR üretimi/tarama henüz bağlı değil; sahte buton koymayız.
class SafetyNumberScreen extends StatelessWidget {
  final String safetyNumber;
  final VoidCallback onMarkVerified;
  const SafetyNumberScreen(
      {super.key, required this.safetyNumber, required this.onMarkVerified});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaperScaffold(
      title: l.safetyTitle,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s16, Tg.s20, Tg.s8),
              children: [
                // unverified/bekleme durumu → altın (kırmızı DEĞİL).
                TgBanner(
                  icon: Icons.gpp_maybe_rounded,
                  label: l.safetyBannerLabel,
                  color: Tg.gold,
                  labelColor: Tg.goldInk,
                  sub: l.safetyBannerSub,
                ),
                const SizedBox(height: Tg.s16),
                Text(
                  l.safetyInstructions,
                  style: Tg.body,
                ),
                const SizedBox(height: Tg.s20),
                // Güvenlik numarası ekranın birincil nesnesi: marka tonlu
                // çerçeve (kartın dışında kalan sol çizgi başıboş görünüyordu).
                PaperCard(
                  borderColor: Tg.brand.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TgSectionLabel(l.commonSafetyNumber),
                      const SizedBox(height: Tg.s12),
                      SelectableText(
                        safetyNumber,
                        key: const Key('safety_number_value'),
                        style: Tg.mono.copyWith(
                          fontSize: 17,
                          letterSpacing: 1.5,
                          height: 1.6,
                          fontWeight: FontWeight.w600,
                          color: Tg.ink,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: Tg.s12),
                      const Divider(color: Tg.hairline, height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              size: 13, color: Tg.inkFaint),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l.safetySameOnBoth,
                              style: Tg.caption,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Tg.s12),
                TgHonestyNote(l.safetyHonestyNote),
              ],
            ),
          ),
          // Sabit alt aksiyon barı.
          Container(
            padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s12, Tg.s20, Tg.s16),
            decoration: const BoxDecoration(
              color: Tg.paper,
              border: Border(top: BorderSide(color: Tg.hairline)),
            ),
            child: TgPrimaryButton(
              key: const Key('mark_verified_button'),
              label: l.safetyMarkVerified,
              icon: Icons.check_rounded,
              color: Tg.brand,
              onPressed: onMarkVerified,
            ),
          ),
        ],
      ),
    );
  }
}
