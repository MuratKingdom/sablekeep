import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

enum WaitingState { waiting, approved, rejected }

/// Guest lobi ekranı (durum-tabanlı, stateless sunum). Gerçek akış
/// [WaitingLobby] kullanır; bu ekran durum-başına sade KAĞIT sunumdur
/// (test + basit embed yüzeyi).
class WaitingRoomScreen extends StatelessWidget {
  final WaitingState state;
  const WaitingRoomScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaperScaffold(
      title: l.lobbyTitleGuest,
      child: Center(
        child: switch (state) {
          // Bekliyor → altın (asla kırmızı durum).
          WaitingState.waiting => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Tg.gold),
                const SizedBox(height: Tg.s16),
                Text(l.waitingApprovalPending,
                    key: const Key('waiting_text'),
                    style: const TextStyle(
                        fontFamily: Tg.fontDisplay,
                        color: Tg.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          // Onaylandı → brand tik (yeşil YOK → bordo mühür rengi).
          WaitingState.approved => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TgIconBox(Icons.verified_rounded,
                    color: Tg.brand, size: 52),
                const SizedBox(height: Tg.s12),
                Text(l.waitingApproved,
                    key: const Key('approved_text'),
                    style: const TextStyle(
                        fontFamily: Tg.fontDisplay,
                        color: Tg.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          // Reddedildi → alert.
          WaitingState.rejected => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TgIconBox(Icons.block_rounded,
                    color: Tg.alert, size: 52),
                const SizedBox(height: Tg.s12),
                Text(l.waitingRejected,
                    key: const Key('rejected_text'),
                    style: const TextStyle(
                        fontFamily: Tg.fontDisplay,
                        color: Tg.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
              ],
            ),
        },
      ),
    );
  }
}
