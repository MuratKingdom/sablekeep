import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import 'visual_kit.dart';

/// mm:ss / h:mm:ss biçimli kalan süre.
String formatRemaining(Duration d) {
  if (d.isNegative) return '00:00';
  final h = d.inHours;
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Saniyede bir tazelenen geri sayım çipi (Faz 6.15 — süreli bağlantılar).
/// Kalan süre kısaldıkça renk warn→danger'a kayar; dolunca [expiredLabel] gösterir
/// (verilmezse yerelleştirilmiş `countdownExpired`).
class TgCountdownChip extends StatefulWidget {
  const TgCountdownChip({
    super.key,
    required this.expiresAtMs,
    this.icon = Icons.timer_outlined,
    this.expiredLabel,
  });
  final int expiresAtMs;
  final IconData icon;
  final String? expiredLabel;

  @override
  State<TgCountdownChip> createState() => _TgCountdownChipState();
}

class _TgCountdownChipState extends State<TgCountdownChip> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = Duration(
        milliseconds:
            widget.expiresAtMs - DateTime.now().millisecondsSinceEpoch);
    final expired = remaining.isNegative || remaining.inSeconds <= 0;
    final color = expired || remaining.inSeconds <= 60 ? Tg.danger : Tg.warn;
    return TgChip(
      label: expired
          ? (widget.expiredLabel ?? AppLocalizations.of(context).countdownExpired)
          : formatRemaining(remaining),
      color: color,
      icon: widget.icon,
      subtle: true,
    );
  }
}
