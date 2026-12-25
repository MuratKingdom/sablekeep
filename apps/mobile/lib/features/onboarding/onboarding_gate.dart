import 'package:flutter/material.dart';

import '../../core/links/external_links.dart';
import '../../ui/visual_kit.dart';
import 'onboarding_screen.dart';
import 'terms_acceptance.dart';

/// Güncel şartlar kabul edilmeden uygulamanın geri kalanı açılmaz (Play UGC politikası:
/// içerik üretmeden önce şartların kabulü). Kabul sürümlüdür.
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({
    super.key,
    required this.store,
    required this.openUrl,
    required this.child,
  });

  final TermsAcceptanceStore store;
  final UrlOpener openUrl;
  final Widget child;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  bool? _accepted;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String? stored;
    try {
      stored = await widget.store.read();
    } on Exception {
      stored = null; // depo okunamazsa yeniden sorulur — güvenli taraf
    }
    if (!mounted) return;
    setState(() => _accepted = stored == kTermsVersion);
  }

  Future<void> _accept() async {
    try {
      await widget.store.write(kTermsVersion);
    } on Exception {
      // Yazılamazsa bu oturumda devam edilir; sonraki açılışta yeniden sorulur.
    }
    if (!mounted) return;
    setState(() => _accepted = true);
  }

  @override
  Widget build(BuildContext context) {
    final accepted = _accepted;
    if (accepted == null) {
      return const Scaffold(
        backgroundColor: Tg.paper,
        body: Center(child: CircularProgressIndicator(color: Tg.brand)),
      );
    }
    if (accepted) return widget.child;
    return OnboardingScreen(onAccepted: _accept, openUrl: widget.openUrl);
  }
}
