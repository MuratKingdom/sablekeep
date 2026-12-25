import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// room_closed reason → kullanıcı özeti (pure, test edilebilir).
class WipeSummary {
  final String title;
  final String detail;
  const WipeSummary(this.title, this.detail);
}

WipeSummary wipeSummaryFor(AppLocalizations l, String reason) {
  switch (reason) {
    case 'ended':
      return WipeSummary(l.wipeTitleClosed, l.wipeDetailEnded);
    // DECISION_2026-08-16_NO_TIME_LIMITS.md — oda süresi diye bir şey YOK; sunucu bu
    // sebebi üretmiyor (room.service.ts: "'expired' KULLANILMAZ"). Dal savunma amaçlı
    // duruyor ama kullanıcıya var olmayan bir kuralı anlatmamalı.
    case 'expired':
      return WipeSummary(l.wipeTitleClosed, l.wipeDetailServerClosed);
    case 'wiped':
      return WipeSummary(l.wipeTitleWiped, l.wipeDetailWiped);
    default:
      return WipeSummary(l.wipeTitleDefault, l.wipeDetailDefault);
  }
}

/// Oturum sonu ekranı — KAĞIT katman: kasadan çıkış, gizli-evrak dili.
class WipeSummaryScreen extends StatelessWidget {
  final String reason;

  /// Ana sayfaya dönüş CTA'sı (verilirse buton gösterilir; kullanıcı ekranda takılmaz).
  final VoidCallback? onHome;
  const WipeSummaryScreen({super.key, required this.reason, this.onHome});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = wipeSummaryFor(l, reason);
    return PaperScaffold(
      title: l.wipeScreenTitle,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s16, Tg.s20, Tg.s24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: TgStamp(label: l.wipeStamp)),
            const SizedBox(height: Tg.s24),
            Text(s.title, style: Tg.display),
            const SizedBox(height: Tg.s8),
            Text(s.detail, style: Tg.body),
            const SizedBox(height: Tg.s24),
            TgSectionLabel(l.wipeSectionSummary),
            const SizedBox(height: Tg.s12),
            PaperCard(
              child: Column(
                children: [
                  _WipeRow(
                      label: l.wipeRowMessages,
                      detail: l.wipeRowMessagesDetail),
                  const SizedBox(height: Tg.s16),
                  _WipeRow(
                      label: l.wipeRowKeys,
                      detail: l.wipeRowKeysDetail),
                  const SizedBox(height: Tg.s16),
                  _WipeRow(
                      label: l.wipeRowMedia,
                      detail: l.wipeRowMediaDetail),
                ],
              ),
            ),
            const SizedBox(height: Tg.s16),
            // Bilgi (durum değil) → nötr mürekkep; bordo yalnız marka/CTA.
            TgBanner(
              icon: Icons.cloud_off_rounded,
              label: l.wipeBannerLabel,
              color: Tg.inkMuted,
              sub: l.wipeBannerSub,
            ),
            const SizedBox(height: Tg.s16),
            TgHonestyNote(
              l.wipeHonestyNote,
            ),
            if (onHome != null) ...[
              const SizedBox(height: Tg.s24),
              TgPrimaryButton(
                key: const Key('wipe_home_button'),
                label: l.commonBackHome,
                icon: Icons.home_rounded,
                onPressed: onHome,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WipeRow extends StatelessWidget {
  const _WipeRow({required this.label, required this.detail});
  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Temizlendi = başarı → yeşil tik (bordo "tehlike" okunuyordu).
        const Icon(Icons.check_circle_rounded, size: 20, color: Tg.ok),
        const SizedBox(width: Tg.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Tg.body.copyWith(
                  color: Tg.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(detail, style: Tg.caption),
            ],
          ),
        ),
      ],
    );
  }
}
