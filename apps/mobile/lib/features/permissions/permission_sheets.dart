import 'package:flutter/material.dart';

import '../../core/permissions/app_permissions.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// 2.6 — çağrıdan ÖNCE mikrofon (ve görüntülüde kamera) izni.
///
/// Akış: hepsi verilmişse hiçbir şey gösterilmez. Herhangi biri KALICI reddedilmişse
/// sistem artık soramaz → "Ayarları aç" sayfası. Aksi halde önce kısa bir gerekçe
/// sayfası (neden, hangi şartlarda), "Devam et" ile sistem soruları sırayla açılır.
///
/// Dönüş: çağrı başlatılabilir/kabul edilebilir mi. false ise çağıran çağrıyı
/// BAŞLATMAZ/KABUL ETMEZ ve kısa bir mesaj gösterir.
Future<bool> ensureCallPermissions(
  BuildContext context,
  PermissionGateway permissions, {
  required bool video,
}) async {
  final needed = [
    AppPermission.microphone,
    if (video) AppPermission.camera,
  ];
  final missing = <AppPermission>[];
  var blocked = false;
  for (final p in needed) {
    final s = await permissions.status(p);
    if (s == PermissionState.granted) continue;
    missing.add(p);
    if (s == PermissionState.permanentlyDenied) blocked = true;
  }
  if (missing.isEmpty) return true;
  if (!context.mounted) return false;

  if (blocked) {
    final open = await _showSheet(context, PermissionSettingsSheet(video: video));
    if (open == true) await permissions.openAppSettings();
    // Ayarlardan dönen kullanıcı aramayı yeniden başlatır; bu deneme biter.
    return false;
  }

  final proceed = await _showSheet(context, PermissionRationaleSheet(video: video));
  if (proceed != true) return false;
  for (final p in missing) {
    if (await permissions.request(p) != PermissionState.granted) return false;
  }
  return true;
}

/// Gelen çağrıyı cevaplama sonucu.
enum AnswerOutcome { accepted, declinedNoPermission, missed }

/// Gelen çağrı: izin yoksa çağrı NAZİKÇE reddedilir (arayan "reddedildi" görür, sonsuza
/// dek çalmaz). İzin sorulurken arayan vazgeçtiyse hiçbir şey yapılmaz.
Future<AnswerOutcome> answerWithPermission({
  required Future<bool> Function() ensure,
  required bool Function() stillRinging,
  required Future<void> Function() accept,
  required void Function() decline,
}) async {
  final ok = await ensure();
  if (!stillRinging()) return AnswerOutcome.missed;
  if (!ok) {
    decline();
    return AnswerOutcome.declinedNoPermission;
  }
  await accept();
  return AnswerOutcome.accepted;
}

Future<bool?> _showSheet(BuildContext context, Widget sheet) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => sheet,
    );

/// Gerekçe sayfası — sistem sorusundan önce "neden" (EN/TR).
class PermissionRationaleSheet extends StatelessWidget {
  const PermissionRationaleSheet({super.key, required this.video});
  final bool video;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _PermissionSheetFrame(
      key: const Key('permission_rationale_sheet'),
      video: video,
      title: video ? l.permCallTitleVideo : l.permCallTitleVoice,
      body: video ? l.permCallBodyVideo : l.permCallBodyVoice,
      primary: TgPrimaryButton(
        key: const Key('permission_continue'),
        label: l.permContinue,
        onPressed: () => Navigator.of(context).pop(true),
      ),
      secondaryLabel: l.permNotNow,
      secondaryKey: const Key('permission_not_now'),
    );
  }
}

/// Kalıcı ret — sistem artık sormaz; tek yol uygulama Ayarları.
class PermissionSettingsSheet extends StatelessWidget {
  const PermissionSettingsSheet({super.key, required this.video});
  final bool video;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _PermissionSheetFrame(
      key: const Key('permission_settings_sheet'),
      video: video,
      blocked: true,
      title: l.permSettingsTitle,
      body: video ? l.permSettingsBodyVideo : l.permSettingsBodyVoice,
      primary: TgPrimaryButton(
        key: const Key('permission_open_settings'),
        label: l.permOpenSettings,
        icon: Icons.settings_outlined,
        onPressed: () => Navigator.of(context).pop(true),
      ),
      secondaryLabel: l.permNotNow,
      secondaryKey: const Key('permission_settings_not_now'),
    );
  }
}

/// Ortak kağıt sayfa iskeleti: üstte donanım ikonları (mikrofon / kamera), başlık,
/// gövde, birincil eylem + sessiz "Şimdi değil".
class _PermissionSheetFrame extends StatelessWidget {
  const _PermissionSheetFrame({
    super.key,
    required this.video,
    required this.title,
    required this.body,
    required this.primary,
    required this.secondaryLabel,
    required this.secondaryKey,
    this.blocked = false,
  });

  final bool video;
  final bool blocked;
  final String title;
  final String body;
  final Widget primary;
  final String secondaryLabel;
  final Key secondaryKey;

  @override
  Widget build(BuildContext context) {
    // Kalıcı ret bir hata değil, bir durum: altın (bekleme) tonu; kırmızı YOK.
    final tone = blocked ? Tg.goldInk : Tg.brand;
    return Container(
      decoration: const BoxDecoration(
        color: Tg.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(Tg.radiusLg)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s12, Tg.s24, Tg.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Tg.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: Tg.s24),
              Row(
                children: [
                  TgIconBox(
                      blocked ? Icons.mic_off_outlined : Icons.mic_none_rounded,
                      color: tone,
                      size: 48),
                  if (video) ...[
                    const SizedBox(width: Tg.s8),
                    TgIconBox(
                        blocked
                            ? Icons.videocam_off_outlined
                            : Icons.videocam_outlined,
                        color: tone,
                        size: 48),
                  ],
                ],
              ),
              const SizedBox(height: Tg.s20),
              Text(title, style: Tg.title.copyWith(fontSize: 22, height: 1.15)),
              const SizedBox(height: Tg.s8),
              Text(body, style: Tg.body.copyWith(fontSize: 15)),
              const SizedBox(height: Tg.s24),
              primary,
              const SizedBox(height: Tg.s4),
              TextButton(
                key: secondaryKey,
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: Tg.inkMuted,
                ),
                child: Text(secondaryLabel,
                    style: const TextStyle(
                        fontFamily: Tg.fontBody,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
