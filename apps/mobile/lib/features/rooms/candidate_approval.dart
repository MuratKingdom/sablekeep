import 'package:flutter/material.dart';

import '../../core/api/token_gate_api.dart' show WaitingCandidate;
import '../../core/security/candidate_fingerprint.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Karar bekleyen tek bir aday. Owner onaylayana dek bu kişi odaya GİRMEZ.
///
/// Parmak izi bilinçli olarak öne çıkarılır: davet token'ı sızmış olabilir; owner'ın
/// elindeki tek doğrulama aracı, adayla ayrı bir kanaldan bu değeri karşılaştırmaktır.
///
/// İKİ YERDE kullanılır: bekleme lobisinde (owner henüz sohbete geçmemişken) ve
/// sohbet ekranındaki onay sayfasında (grup odasında sonradan katılmak isteyenler için).
class CandidateApprovalCard extends StatelessWidget {
  const CandidateApprovalCard({
    super.key,
    required this.candidate,
    required this.onApprove,
    required this.onReject,
  });

  final WaitingCandidate candidate;
  final void Function(String candidateId)? onApprove;
  final void Function(String candidateId)? onReject;

  @override
  Widget build(BuildContext context) {
    final fp = candidateFingerprint(candidate.publicKey);
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Tg.s12),
      child: PaperCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline, size: 20, color: Tg.inkMuted),
                const SizedBox(width: Tg.s8),
                Text(l.approvalWantsToJoin,
                    style: Tg.title.copyWith(fontSize: 15)),
              ],
            ),
            const SizedBox(height: Tg.s12),
            Text(l.approvalFingerprint,
                style: Tg.caption.copyWith(letterSpacing: 1.1, fontSize: 10)),
            const SizedBox(height: 4),
            SelectableText(
              fp,
              key: Key('candidate_fp_${candidate.candidateId}'),
              style: Tg.mono.copyWith(fontSize: 16, letterSpacing: 1.4),
            ),
            const SizedBox(height: Tg.s8),
            Text(
              l.approvalCompare,
              style: Tg.body.copyWith(fontSize: 12),
            ),
            const SizedBox(height: Tg.s16),
            Row(
              children: [
                Expanded(
                  child: TgPrimaryButton(
                    key: Key('approve_${candidate.candidateId}'),
                    label: l.approvalApprove,
                    icon: Icons.check_rounded,
                    onPressed:
                        onApprove == null ? null : () => onApprove!(candidate.candidateId),
                  ),
                ),
                const SizedBox(width: Tg.s12),
                Expanded(
                  child: TgDangerButton(
                    key: Key('reject_${candidate.candidateId}'),
                    label: l.approvalReject,
                    icon: Icons.close_rounded,
                    onPressed:
                        onReject == null ? null : () => onReject!(candidate.candidateId),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Sohbet ekranının üstünde beliren onay şeridi.
///
/// NEDEN VAR: Owner sohbete geçtikten sonra lobi ekranından çıkmış olur. Grup odasında
/// 3. kişi katılmak istediğinde owner'ın onu görebileceği HİÇBİR yer yoktu — aday
/// sunucuda süresiz bekler, owner haberdar bile olmazdı. Şerit sohbeti kesmeden uyarır;
/// dokununca kararı verebileceği sayfayı açar.
/// Owner'a "biri katılmak istiyor" der ve KARARI YERİNDE aldırır.
///
/// CİHAZ TESTİ BULGUSU: şerit eskiden ekranın EN ÜSTÜNDE ince bir çizgiydi ve
/// onaylamak üç adım sürüyordu (şeride bas → sayfa açılsın → onayla). Telefonun
/// en zor ulaşılan bölgesinde, en küçük hedef. Artık:
///  - ALT tarafta (başparmak bölgesi),
///  - tam genişlikte büyük dokunma hedefleri (48dp+),
///  - TEK aday varken doğrudan "Onayla"/"Reddet" — sayfa açmaya gerek yok.
/// Birden fazla aday varsa liste kaçınılmaz olduğu için sayfa açılır.
class PendingApprovalBanner extends StatelessWidget {
  const PendingApprovalBanner({
    super.key,
    required this.count,
    required this.onTap,
    this.onApproveFirst,
    this.onRejectFirst,
  });

  final int count;

  /// Listeyi açar (çok aday varsa tek yol budur).
  final VoidCallback onTap;

  /// Tek aday varken doğrudan karar — sayfa açılmadan.
  final VoidCallback? onApproveFirst;
  final VoidCallback? onRejectFirst;

  static const double _minHit = 48; // erişilebilirlik: asgari dokunma hedefi

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final tekAday = count == 1 && onApproveFirst != null && onRejectFirst != null;
    final l = AppLocalizations.of(context);

    return Material(
      color: Tg.gold.withValues(alpha: 0.16),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Tg.gold, width: 2)),
        ),
        padding: const EdgeInsets.fromLTRB(Tg.s16, Tg.s12, Tg.s16, Tg.s12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.person_add_alt_1,
                    size: 22, color: Tg.gold.withValues(alpha: 0.95)),
                const SizedBox(width: Tg.s12),
                Expanded(
                  child: Text(
                    count == 1
                        ? l.approvalBannerOne
                        : l.approvalBannerMany(count),
                    style: Tg.body.copyWith(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Tg.s12),
            if (tekAday)
              Row(
                children: [
                  Expanded(
                    child: _KararDugmesi(
                      key: const Key('approval_reject_inline'),
                      label: l.approvalReject,
                      icon: Icons.close_rounded,
                      onTap: onRejectFirst!,
                    ),
                  ),
                  const SizedBox(width: Tg.s12),
                  Expanded(
                    child: _KararDugmesi(
                      key: const Key('approval_approve_inline'),
                      label: l.approvalApprove,
                      icon: Icons.check_rounded,
                      birincil: true,
                      onTap: onApproveFirst!,
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: _KararDugmesi(
                  key: const Key('pending_approval_banner'),
                  label: l.approvalReview,
                  icon: Icons.chevron_right_rounded,
                  birincil: true,
                  onTap: onTap,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KararDugmesi extends StatelessWidget {
  const _KararDugmesi({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.birincil = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool birincil;

  @override
  Widget build(BuildContext context) {
    final bg = birincil ? Tg.brand : Colors.transparent;
    final fg = birincil ? Tg.onBrand : Tg.ink;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: birincil ? Tg.brand : Tg.hairline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
                minHeight: PendingApprovalBanner._minHit),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: Tg.s8),
                Text(label,
                    style: Tg.body.copyWith(
                        color: fg, fontWeight: FontWeight.w600, fontSize: 14)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Onay sayfası — şeride dokununca açılır. Owner karar verdikçe liste küçülür;
/// bittiğinde sayfa kendini kapatır (boş sayfada bırakmaz).
class CandidateApprovalSheet extends StatelessWidget {
  const CandidateApprovalSheet({
    super.key,
    required this.candidates,
    required this.onApprove,
    required this.onReject,
  });

  final List<WaitingCandidate> candidates;
  final void Function(String candidateId) onApprove;
  final void Function(String candidateId) onReject;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s20, Tg.s20, Tg.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TgSectionLabel(AppLocalizations.of(context).commonPendingApprovals),
            const SizedBox(height: Tg.s12),
            for (final c in candidates)
              CandidateApprovalCard(
                key: Key('candidate_${c.candidateId}'),
                candidate: c,
                onApprove: onApprove,
                onReject: onReject,
              ),
          ],
        ),
      ),
    );
  }
}
