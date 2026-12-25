import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';
import 'vault_sheet_frame.dart';

/// Kişi sayfasından seçilen eylem.
enum MemberAction { report, block, remove }

/// Gelen bir mesajın gönderenine yönelik eylemler (KASA katmanı).
///
/// Sıra bilinçli: en hafif ve en sık eylem (Bildir) başta; yıkıcı "Odadan çıkar"
/// yalnız owner'a görünür, ayrı durur ve tek kırmızı öğedir.
class MemberActionsSheet extends StatelessWidget {
  const MemberActionsSheet({
    super.key,
    required this.memberLabel,
    required this.isOwner,
    required this.isBlocked,
  });

  final String memberLabel;
  final bool isOwner;
  final bool isBlocked;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return VaultSheetFrame(
      key: const Key('member_actions_sheet'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s8, Tg.s24, Tg.s12),
            child: Row(
              children: [
                const TgIconBox(Icons.person_outline_rounded,
                    color: Tg.vaultInkMuted, size: 36),
                const SizedBox(width: Tg.s12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(memberLabel,
                        style: Tg.title.copyWith(color: Tg.vaultInk, fontSize: 19)),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Tg.vaultBorder),
          _ActionRow(
            key: const Key('member_action_report'),
            icon: Icons.flag_outlined,
            title: l.moderationReport,
            subtitle: l.moderationReportSub,
            onTap: () => Navigator.of(context).pop(MemberAction.report),
          ),
          _ActionRow(
            key: const Key('member_action_block'),
            icon: Icons.block_rounded,
            title: isBlocked ? l.moderationAlreadyBlocked : l.moderationBlock,
            subtitle: isBlocked ? null : l.moderationBlockSub,
            onTap: isBlocked ? null : () => Navigator.of(context).pop(MemberAction.block),
          ),
          if (isOwner) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: Tg.s24),
              child: Divider(height: Tg.s16, color: Tg.vaultBorder),
            ),
            _ActionRow(
              key: const Key('member_action_remove'),
              icon: Icons.person_remove_outlined,
              title: l.moderationRemove,
              subtitle: l.moderationRemoveSub,
              color: Tg.alertOnVault,
              onTap: () => Navigator.of(context).pop(MemberAction.remove),
            ),
          ],
          const SizedBox(height: Tg.s12),
        ],
      ),
    );
  }
}

/// Tek eylem satırı — ≥56dp, tüm satır dokunulabilir; pasifken soluk.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.color = Tg.vaultInk,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = enabled ? color : Tg.vaultInkMuted;
    return Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Tg.s24, vertical: Tg.s12),
            child: Row(
              children: [
                Icon(icon, color: fg, size: 22),
                const SizedBox(width: Tg.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontFamily: Tg.fontBody,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: fg)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!,
                            style: const TextStyle(
                                fontFamily: Tg.fontBody,
                                fontSize: 12.5,
                                height: 1.35,
                                color: Tg.vaultInkMuted)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
