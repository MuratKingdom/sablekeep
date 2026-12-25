import 'package:flutter/material.dart';

import '../../core/links/external_links.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// İlk açılış: (1) ürün ne yapar, (2) neyi korur ve neyi KORUYAMAZ, (3) 18+ ve şart onayı.
///
/// İkinci sayfa dürüstlük çizgisinin (PRODUCT_BRIEF §4) kullanıcıyla ilk karşılaşmasıdır:
/// korumanın sınırı, kullanıcı daha hiçbir şey paylaşmadan söylenir.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onAccepted, required this.openUrl});

  final VoidCallback onAccepted;
  final UrlOpener openUrl;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pageCount = 3;
  final PageController _pages = PageController();
  int _page = 0;
  bool _agreed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() => _pages.nextPage(
      duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);

  void _back() => _pages.previousPage(
      duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);

  Future<void> _open(String url) async {
    final ok = await widget.openUrl(url);
    if (ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).onboardingLinkFailed)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final last = _page == _pageCount - 1;
    // 3.10 — yasal sayfalar cihaz dilinde (TR → /tr/…, diğerleri → EN).
    final legal = LegalLinks.forLanguage(Localizations.localeOf(context).languageCode);
    return Scaffold(
      backgroundColor: Tg.paper,
      body: SafeArea(
        child: Column(
          children: [
            _Progress(page: _page, count: _pageCount),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  _IntroPage(l: l),
                  _LimitsPage(l: l),
                  _TermsPage(
                    l: l,
                    agreed: _agreed,
                    onAgreeChanged: (v) => setState(() => _agreed = v),
                    onOpenTerms: () => _open(legal.terms),
                    onOpenPrivacy: () => _open(legal.privacy),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s16),
              child: Row(
                children: [
                  if (_page > 0) ...[
                    SizedBox(
                      width: 104,
                      child: TgSecondaryButton(
                          key: const Key('onboarding_back'), label: l.onboardingBack, onPressed: _back),
                    ),
                    const SizedBox(width: Tg.s12),
                  ],
                  Expanded(
                    child: last
                        ? TgPrimaryButton(
                            key: const Key('onboarding_accept'),
                            label: l.onboardingAccept,
                            enabled: _agreed,
                            onPressed: widget.onAccepted,
                          )
                        : TgPrimaryButton(
                            key: const Key('onboarding_next'),
                            label: l.onboardingNext,
                            onPressed: _next,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Üstte ince, üç parçalı ilerleme çubuğu (sayfa noktası yerine — okunur ve dokunulmaz).
class _Progress extends StatelessWidget {
  const _Progress({required this.page, required this.count});
  final int page;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${page + 1} / $count',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s16, Tg.s20, 0),
        child: Row(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 3,
                  decoration: BoxDecoration(
                    color: i <= page ? Tg.brand : Tg.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Sayfa iskeleti: büyük başlık + gövde, sayfa kayar.
class _Page extends StatelessWidget {
  const _Page({required this.icon, required this.title, required this.children});
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s32, Tg.s20, Tg.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TgIconBox(icon, color: Tg.brand, size: 48),
          const SizedBox(height: Tg.s20),
          Text(title, style: Tg.display),
          const SizedBox(height: Tg.s16),
          ...children,
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text, this.color = Tg.ink});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Tg.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: Tg.s12),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontFamily: Tg.fontBody, fontSize: 15, height: 1.4, color: Tg.ink)),
          ),
        ],
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({required this.l});
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    return _Page(
      icon: Icons.shield_outlined,
      title: l.onboardingIntroTitle,
      children: [
        Text(l.onboardingIntroBody, style: Tg.body.copyWith(fontSize: 15.5)),
        const SizedBox(height: Tg.s24),
        _Point(icon: Icons.person_off_outlined, text: l.onboardingIntroNoAccount),
        _Point(icon: Icons.vpn_key_outlined, text: l.onboardingIntroInvite),
        _Point(icon: Icons.how_to_reg_outlined, text: l.onboardingIntroApproval),
      ],
    );
  }
}

class _LimitsPage extends StatelessWidget {
  const _LimitsPage({required this.l});
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    return _Page(
      icon: Icons.lock_outline,
      title: l.onboardingLimitsTitle,
      children: [
        _Point(icon: Icons.check_circle_outline, color: Tg.ok, text: l.onboardingLimitsE2ee),
        _Point(icon: Icons.check_circle_outline, color: Tg.ok, text: l.onboardingLimitsWipe),
        _Point(icon: Icons.check_circle_outline, color: Tg.ok, text: l.onboardingLimitsScreenshot),
        const SizedBox(height: Tg.s8),
        // Korumanın SINIRI: ayrı, dikkat çeken ama alarm vermeyen bir kart.
        PaperCard(
          color: Tg.paperAlt,
          borderColor: Tg.hairline,
          shadow: false,
          padding: const EdgeInsets.all(Tg.s16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.photo_camera_outlined, size: 20, color: Tg.goldInk),
              const SizedBox(width: Tg.s12),
              Expanded(
                child: Text(l.onboardingLimitsCannot,
                    style: const TextStyle(
                        fontFamily: Tg.fontBody, fontSize: 14.5, height: 1.45, color: Tg.ink)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TermsPage extends StatelessWidget {
  const _TermsPage({
    required this.l,
    required this.agreed,
    required this.onAgreeChanged,
    required this.onOpenTerms,
    required this.onOpenPrivacy,
  });
  final AppLocalizations l;
  final bool agreed;
  final ValueChanged<bool> onAgreeChanged;
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;

  @override
  Widget build(BuildContext context) {
    return _Page(
      icon: Icons.gavel_outlined,
      title: l.onboardingTermsTitle,
      children: [
        Text(l.onboardingTermsBody, style: Tg.body.copyWith(fontSize: 15.5)),
        const SizedBox(height: Tg.s20),
        _DocLink(key: const Key('onboarding_terms_link'), label: l.onboardingTermsLink, onTap: onOpenTerms),
        const SizedBox(height: Tg.s8),
        _DocLink(key: const Key('onboarding_privacy_link'), label: l.onboardingPrivacyLink, onTap: onOpenPrivacy),
        const SizedBox(height: Tg.s20),
        // Onay satırının tamamı dokunulabilir (≥48dp); kutu ayrıca anahtarla erişilebilir.
        Material(
          color: agreed ? Tg.okWash : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onAgreeChanged(!agreed),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Tg.s8, horizontal: Tg.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    key: const Key('onboarding_agree_checkbox'),
                    value: agreed,
                    activeColor: Tg.ok,
                    onChanged: (v) => onAgreeChanged(v ?? false),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, right: Tg.s8),
                      child: Text(l.onboardingAgree,
                          style: const TextStyle(
                              fontFamily: Tg.fontBody, fontSize: 14.5, height: 1.4, color: Tg.ink)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DocLink extends StatelessWidget {
  const _DocLink({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: Tg.s16),
            decoration: BoxDecoration(
              border: Border.all(color: Tg.hairline),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.description_outlined, size: 20, color: Tg.inkMuted),
                const SizedBox(width: Tg.s12),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          fontFamily: Tg.fontBody, fontSize: 15, fontWeight: FontWeight.w600, color: Tg.ink)),
                ),
                const Icon(Icons.open_in_new_rounded, size: 18, color: Tg.inkFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
