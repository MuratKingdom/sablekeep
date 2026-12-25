import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../../core/app_version.dart';
import '../../core/error_capture.dart';
import '../../core/links/external_links.dart';
import '../../core/moderation/report_composer.dart' show kAbuseEmail;
import '../../core/review/review_prompter.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// 3.10 + 2.8 — Ayarlar / Hakkında / Yasal (kağıt katman).
///
/// Hesap yok: burada kimlik, profil ya da senkronize edilen bir şey YOKTUR. Ekranın işi
/// yasal sayfalara ulaşmak, sorun bildirmek, isteğe bağlı hata sayacını yönetmek ve
/// sürüm/lisans bilgisini göstermektir.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.diagnostics,
    required this.openUrl,
    required this.composeEmail,
    required this.review,
    this.supportEmail = kAbuseEmail,
  });

  final DiagnosticsReporter diagnostics;
  final UrlOpener openUrl;
  final Future<bool> Function(Uri mailto) composeEmail;
  final ReviewPrompter review;
  final String supportEmail;

  Future<void> _open(BuildContext context, String url) async {
    final ok = await openUrl(url);
    if (ok || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).onboardingLinkFailed)));
  }

  /// RFC 6068: boşluk %20, satır sonu %0D%0A (report_composer ile aynı kural).
  Uri _problemMailto(AppLocalizations l) {
    final subject = Uri.encodeComponent('${l.problemReportSubject} ($kAppVersion)');
    final body =
        Uri.encodeComponent(l.problemReportBody(kAppVersion).replaceAll('\n', '\r\n'));
    return Uri.parse('mailto:$supportEmail?subject=$subject&body=$body');
  }

  Future<void> _reportProblem(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final opened = await composeEmail(_problemMailto(l));
    if (opened || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: supportEmail));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.settingsEmailCopied(supportEmail))));
  }

  Future<void> _rate(BuildContext context) async {
    if (await review.openStoreListing()) return;
    // in_app_review açamadıysa tarayıcı yedeği.
    if (await openUrl(kPlayListingUrl) || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsStoreFailed)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final legal = LegalLinks.forLanguage(Localizations.localeOf(context).languageCode);
    return PaperScaffold(
      title: l.settingsTitle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s32),
        children: [
          _Section(label: l.settingsSectionLegal, children: [
            _LinkRow(
              key: const Key('settings_privacy'),
              icon: Icons.privacy_tip_outlined,
              label: l.settingsPrivacy,
              onTap: () => _open(context, legal.privacy),
            ),
            _LinkRow(
              key: const Key('settings_terms'),
              icon: Icons.gavel_outlined,
              label: l.settingsTerms,
              onTap: () => _open(context, legal.terms),
            ),
            _LinkRow(
              key: const Key('settings_child_safety'),
              icon: Icons.child_care_outlined,
              label: l.settingsChildSafety,
              onTap: () => _open(context, legal.childSafety),
            ),
          ]),
          _Section(label: l.settingsSectionDiagnostics, children: [
            _DiagnosticsTile(diagnostics: diagnostics),
          ]),
          _Section(label: l.settingsSectionHelp, children: [
            _LinkRow(
              key: const Key('settings_report_problem'),
              icon: Icons.mail_outline_rounded,
              label: l.settingsReportProblem,
              detail: l.settingsReportProblemDetail,
              trailing: Icons.edit_note_rounded,
              onTap: () => _reportProblem(context),
            ),
            _LinkRow(
              key: const Key('settings_rate'),
              icon: Icons.star_outline_rounded,
              label: l.settingsRate,
              onTap: () => _rate(context),
            ),
          ]),
          _Section(label: l.settingsSectionAbout, children: [
            _ValueRow(
              icon: Icons.shield_outlined,
              label: l.settingsVersion,
              value: kAppVersion,
            ),
            _LinkRow(
              key: const Key('settings_licenses'),
              icon: Icons.article_outlined,
              label: l.settingsLicenses,
              trailing: Icons.chevron_right_rounded,
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Sablekeep',
                applicationVersion: kAppVersion,
              ),
            ),
          ]),
          const SizedBox(height: Tg.s8),
          TgHonestyNote(l.settingsFooter),
        ],
      ),
    );
  }
}

/// Bölüm: etiket + satırları saran tek kart; satırlar arasında saç çizgisi.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Tg.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TgSectionLabel(label),
          const SizedBox(height: Tg.s8),
          PaperCard(
            padding: EdgeInsets.zero,
            shadow: false,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, thickness: 1, indent: 56, color: Tg.hairline),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.trailing = Icons.open_in_new_rounded,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final IconData trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = detail;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Tg.radius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Tg.s16, vertical: Tg.s12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: Tg.brand),
                const SizedBox(width: Tg.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontFamily: Tg.fontBody,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Tg.ink)),
                      if (d != null) ...[
                        const SizedBox(height: 2),
                        Text(d, style: Tg.caption),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: Tg.s8),
                Icon(trailing, size: 18, color: Tg.inkFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Tg.s16, vertical: Tg.s12),
        child: Row(
          children: [
            Icon(icon, size: 22, color: Tg.brand),
            const SizedBox(width: Tg.s16),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontFamily: Tg.fontBody,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Tg.ink)),
            ),
            SelectableText(value,
                key: const Key('settings_version_value'),
                style: Tg.mono.copyWith(fontSize: 14, color: Tg.inkMuted)),
          ],
        ),
      ),
    );
  }
}

/// 2.8 — anahtar + düz açıklama aynı kartta: kullanıcı neyi açtığını anahtarın HEMEN
/// altında okur (ayrı bir "daha fazla bilgi" sayfası yok).
class _DiagnosticsTile extends StatelessWidget {
  const _DiagnosticsTile({required this.diagnostics});
  final DiagnosticsReporter diagnostics;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: diagnostics,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(Tg.s16, Tg.s8, Tg.s8, Tg.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.bug_report_outlined, size: 22, color: Tg.brand),
                const SizedBox(width: Tg.s16),
                Expanded(
                  child: Text(l.settingsDiagnosticsToggle,
                      style: const TextStyle(
                          fontFamily: Tg.fontBody,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Tg.ink)),
                ),
                Switch(
                  key: const Key('settings_diagnostics_switch'),
                  value: diagnostics.enabled,
                  activeThumbColor: Tg.onBrand,
                  activeTrackColor: Tg.brand,
                  onChanged: (v) => diagnostics.setEnabled(v),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 38, right: Tg.s8),
              child: Text(l.settingsDiagnosticsBody,
                  style: Tg.body.copyWith(fontSize: 13.5)),
            ),
          ],
        ),
      ),
    );
  }
}
