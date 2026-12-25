import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/crypto/client_crypto_bridge.dart';
import '../../core/crypto/self_key_store.dart';
import '../../core/safe_log.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Uzun ömürlü kimliği yükler; hazır olunca [builder] ile içeriği kurar.
///
/// NEDEN (2026-10 ship-readiness): kimlik yüklemesi `unawaited` çalışıyordu; güvenli
/// depo okunamazsa (Keystore hatası, yedekten geri yükleme sonrası anahtar kaybı) istisna
/// kayboluyor ve ana ekran SONSUZ spinner'da kalıyordu. Şimdi:
///  - hata → [IdentityErrorScreen] ("Tekrar dene" birincil),
///  - "Yeni kimlikle başla" yalnız sonuçları anlatan AÇIK onaydan sonra [reset]'i çağırır.
/// Mevcut bir kimlik hiçbir yoldan kendiliğinden ezilmez.
class IdentityGate extends StatefulWidget {
  const IdentityGate({
    super.key,
    required this.load,
    required this.reset,
    required this.builder,
    this.onReady,
  });

  /// Kimliği yükler (ilk kurulumda üretir). Hata → hata ekranı.
  final Future<SelfKeys> Function() load;

  /// KULLANICI ONAYIYLA yeni kimlik üretip yazar.
  final Future<SelfKeys> Function() reset;

  /// Kimlik hazırken içerik.
  final Widget Function(BuildContext context, SelfKeys self) builder;

  /// Kimlik hazır olduğunda bir kez (her başarılı yükleme/sıfırlamada) çağrılır.
  final void Function(SelfKeys self)? onReady;

  @override
  State<IdentityGate> createState() => _IdentityGateState();
}

class _IdentityGateState extends State<IdentityGate> {
  SelfKeys? _self;
  bool _failed = false;
  bool _busy = true;
  bool _resetFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run(widget.load, isReset: false));
  }

  Future<void> _run(Future<SelfKeys> Function() op, {required bool isReset}) async {
    if (mounted) {
      setState(() {
        _busy = true;
        _resetFailed = false;
      });
    }
    try {
      final self = await op();
      if (!mounted) return;
      setState(() {
        _self = self;
        _failed = false;
        _busy = false;
      });
      widget.onReady?.call(self);
    } on Object catch (e) {
      // İçeriksiz: yalnız hata türü (kayıt/tohum/ham platform mesajı ASLA).
      SafeLog.event(isReset ? 'identity_reset_failed' : 'identity_load_failed',
          {'kind': e is SelfKeyStoreException ? e.kind.name : 'other'});
      if (!mounted) return;
      setState(() {
        _failed = true;
        _busy = false;
        _resetFailed = isReset;
      });
    }
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const IdentityResetDialog(),
    );
    if (ok != true || !mounted) return;
    await _run(widget.reset, isReset: true);
  }

  @override
  Widget build(BuildContext context) {
    final self = _self;
    if (self != null) return widget.builder(context, self);
    if (_failed) {
      return IdentityErrorScreen(
        busy: _busy,
        resetFailed: _resetFailed,
        onRetry: () => unawaited(_run(widget.load, isReset: false)),
        onReset: () => unawaited(_confirmReset()),
      );
    }
    return const Scaffold(
      backgroundColor: Tg.paper,
      body: Center(child: CircularProgressIndicator(color: Tg.brand)),
    );
  }
}

/// Kimlik okunamadı ekranı — KAĞIT katmanı (hassas içerik yok).
class IdentityErrorScreen extends StatelessWidget {
  const IdentityErrorScreen({
    super.key,
    required this.onRetry,
    required this.onReset,
    this.busy = false,
    this.resetFailed = false,
  });

  final VoidCallback onRetry;
  final VoidCallback onReset;
  final bool busy;
  final bool resetFailed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      key: const Key('identity_error'),
      backgroundColor: Tg.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s32, Tg.s24, Tg.s24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - Tg.s32 - Tg.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: TgIconBox(Icons.key_off_rounded, color: Tg.gold, size: 52),
                  ),
                  const SizedBox(height: Tg.s20),
                  Text(l.identityErrorTitle, style: Tg.display.copyWith(fontSize: 26)),
                  const SizedBox(height: Tg.s12),
                  Text(l.identityErrorBody, style: Tg.body),
                  if (resetFailed) ...[
                    const SizedBox(height: Tg.s16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        l.identityResetFailed,
                        key: const Key('identity_reset_failed'),
                        style: Tg.body.copyWith(color: Tg.alert, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: Tg.s32),
                  if (busy)
                    const SizedBox(
                      height: 50,
                      child: Center(child: CircularProgressIndicator(color: Tg.brand)),
                    )
                  else ...[
                    TgPrimaryButton(
                      key: const Key('identity_retry'),
                      label: l.commonRetry,
                      icon: Icons.refresh_rounded,
                      onPressed: onRetry,
                    ),
                    const SizedBox(height: Tg.s12),
                    TgSecondaryButton(
                      key: const Key('identity_reset'),
                      label: l.identityResetButton,
                      icon: Icons.restart_alt_rounded,
                      foreground: Tg.inkMuted,
                      onPressed: onReset,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Yeni kimlikle başla" onayı — sonuçları düz dille anlatır. `true` → onaylandı.
class IdentityResetDialog extends StatelessWidget {
  const IdentityResetDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('identity_reset_dialog'),
      backgroundColor: Tg.paper,
      title: Text(l.identityResetTitle, style: Tg.title),
      content: SingleChildScrollView(child: Text(l.identityResetBody, style: Tg.body)),
      actions: [
        TextButton(
          key: const Key('identity_reset_cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.commonCancel, style: const TextStyle(color: Tg.inkMuted)),
        ),
        TextButton(
          key: const Key('identity_reset_confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.identityResetConfirm,
              style: const TextStyle(color: Tg.alert, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
