import 'package:flutter/material.dart';

import '../../ui/visual_kit.dart';

/// KASA alt sayfası çerçevesi — PeerIdentityChangedSheet ile aynı dil: grafit yüzey,
/// üst kenarda ince çizgi, sürükleme tutamağı. İçerik [child]'dır.
class VaultSheetFrame extends StatelessWidget {
  const VaultSheetFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(Tg.radiusLg)),
      child: Material(
        color: Tg.vaultSurface,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Tg.vaultBorder)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: Tg.s12, bottom: Tg.s8),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Tg.vaultBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Flexible(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
