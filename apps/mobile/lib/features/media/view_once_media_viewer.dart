import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/security/capture_guard.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// View-once medya görüntüleyici kabuğu. capture/background → BLACK overlay; TTL/2.açılış → engellenir.
/// Galeriye yazmaz; download/share/forward kapalı kabul edilir.
/// Sunum Tg diline hizalı; zemin BİLEREK saf siyah (medya sahnesi + FLAG_SECURE estetiği).
/// [imageBytes] verilirse decrypt edilmiş görüntü YALNIZ BELLEKTEN render edilir
/// (diske/geçici dosyaya yazılmaz); verilmezse placeholder gösterilir.
class ViewOnceMediaViewer extends StatefulWidget {
  final SecureMediaViewerController controller;
  final int nowMs;
  final Uint8List? imageBytes;
  const ViewOnceMediaViewer({
    super.key,
    required this.controller,
    required this.nowMs,
    this.imageBytes,
  });

  @override
  State<ViewOnceMediaViewer> createState() => _ViewOnceMediaViewerState();
}

class _ViewOnceMediaViewerState extends State<ViewOnceMediaViewer> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.open(widget.nowMs);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      widget.controller.onBackground(); // app switcher → black/locked
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (_, __) {
        final blocked = widget.controller.isBlocked;
        final l = AppLocalizations.of(context);
        return Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: blocked
                ? Column(
                    key: const Key('black_overlay'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const TgIconBox(
                        Icons.lock_rounded,
                        color: Tg.brand,
                        size: 52,
                      ),
                      const SizedBox(height: Tg.s16),
                      TgStamp(label: l.mediaProtectedStamp, color: Tg.brand),
                      const SizedBox(height: Tg.s12),
                      Text(
                        l.mediaProtectedTitle,
                        style: Tg.title.copyWith(color: Tg.vaultInk),
                      ),
                      const SizedBox(height: Tg.s4),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Tg.s32,
                        ),
                        child: Text(
                          l.mediaProtectedBody,
                          style: Tg.caption.copyWith(color: Tg.vaultInkMuted),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  )
                : _content(l),
          ),
        );
      },
    );
  }

  /// Görüntü içerik: yalnız bellekteki decrypt edilmiş baytlar (dosya YOK).
  Widget _content(AppLocalizations l) {
    final bytes = widget.imageBytes;
    if (bytes != null) {
      return InteractiveViewer(
        key: const Key('media_content'),
        maxScale: 4,
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const _RenderError(),
        ),
      );
    }
    return Container(
      key: const Key('media_content'),
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        color: Tg.vaultSurface,
        borderRadius: BorderRadius.circular(Tg.radius),
        border: const Border(
          left: BorderSide(color: Tg.brand, width: 3),
          top: BorderSide(color: Tg.vaultBorder),
          right: BorderSide(color: Tg.vaultBorder),
          bottom: BorderSide(color: Tg.vaultBorder),
        ),
        boxShadow: Tg.vaultShadow,
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.visibility_outlined,
            color: Tg.goldVault,
            size: 32,
          ),
          const SizedBox(height: Tg.s12),
          Text(
            l.mediaPlaceholder,
            style: Tg.body.copyWith(color: Tg.vaultInkMuted),
          ),
          const SizedBox(height: Tg.s4),
          Text(
            l.mediaRemainingOne,
            style: Tg.mono.copyWith(
              color: Tg.brand,
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _RenderError extends StatelessWidget {
  const _RenderError();
  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.broken_image_outlined,
            color: Tg.vaultInkMuted,
            size: 40,
          ),
          const SizedBox(height: Tg.s8),
          Text(
            AppLocalizations.of(context).mediaDecodeFailed,
            style: Tg.body.copyWith(color: Tg.vaultInkMuted),
          ),
        ],
      );
}
