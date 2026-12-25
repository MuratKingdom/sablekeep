import 'package:flutter/material.dart';

import '../../core/ws/token_gate_socket.dart' show CallMediaKind;
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Gelen çağrı için alt sayfa (bottom sheet) — premium Tg sunumu. Kabul / Reddet.
/// DÜRÜSTLÜK: kalıcı "karşı tarafça kaydedilebilir" notu burada da gösterilir.
class IncomingCallSheet extends StatelessWidget {
  final String peerLabel;
  final CallMediaKind media;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const IncomingCallSheet({
    super.key,
    required this.peerLabel,
    required this.media,
    required this.onAccept,
    required this.onDecline,
  });

  bool get _isVideo => media == CallMediaKind.video;

  /// Koyu-bordo kayıt-uyarısı zemini (alert bandı değil).
  static const Color _honestyBg = Color(0xFF3A0E15);

  /// Modal bottom sheet olarak gösterir.
  static Future<void> show(
    BuildContext context, {
    required String peerLabel,
    required CallMediaKind media,
    required VoidCallback onAccept,
    required VoidCallback onDecline,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Tg.vaultSurface,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Tg.vaultBorder),
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tg.radiusLg)),
      ),
      builder: (_) => IncomingCallSheet(
        peerLabel: peerLabel,
        media: media,
        onAccept: onAccept,
        onDecline: onDecline,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s20, Tg.s20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TgIconBox(
              _isVideo ? Icons.videocam_rounded : Icons.call_rounded,
              color: Tg.brand,
              size: 52,
            ),
            const SizedBox(height: Tg.s12),
            Text(
              _isVideo ? l.callIncomingVideo : l.callIncomingVoice,
              key: const Key('incoming_call_title'),
              style: Tg.title.copyWith(color: Tg.vaultInk),
            ),
            const SizedBox(height: 4),
            Text(
              peerLabel,
              style: Tg.body.copyWith(color: Tg.vaultInkMuted),
            ),
            const SizedBox(height: Tg.s16),
            // Kayıt uyarısı: koyu-bordo ton (alert çığlığı değil), kayıt noktası
            // solda; kapatılamaz güvenlik notu.
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: Tg.s12, vertical: 10),
              decoration: BoxDecoration(
                color: _honestyBg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Tg.brand),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.fiber_manual_record,
                    color: Tg.onBrand,
                    size: 12,
                  ),
                  const SizedBox(width: Tg.s8),
                  Flexible(
                    child: Text(
                      l.callRecordableNotice,
                      key: const Key('incoming_call_honesty'),
                      textAlign: TextAlign.center,
                      style: Tg.caption.copyWith(
                        color: Tg.onBrand,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Tg.s24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _CircleAction(
                  key: const Key('incoming_decline_button'),
                  color: Tg.vaultSurfaceAlt,
                  borderColor: Tg.vaultBorder,
                  iconColor: Tg.vaultInk,
                  icon: Icons.call_end_rounded,
                  label: l.callDecline,
                  onTap: onDecline,
                ),
                _CircleAction(
                  key: const Key('incoming_accept_button'),
                  color: Tg.brand,
                  iconColor: Tg.onBrand,
                  icon: _isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                  label: l.callAccept,
                  onTap: onAccept,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  final Color color;
  final Color? borderColor;
  final Color iconColor;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CircleAction({
    super.key,
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
    this.borderColor,
    this.iconColor = Tg.onBrand,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: CircleBorder(
            side: BorderSide(color: borderColor ?? Colors.transparent),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Icon(icon, color: iconColor, size: 28),
            ),
          ),
        ),
        const SizedBox(height: Tg.s8),
        Text(
          label,
          style: Tg.caption.copyWith(color: Tg.vaultInkMuted),
        ),
      ],
    );
  }
}
