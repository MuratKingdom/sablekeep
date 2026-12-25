import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../../core/moderation/report_composer.dart';
import '../../l10n/app_localizations.dart';
import '../chat/message_bubble.dart';
import 'member_actions_sheet.dart';
import 'moderation_dialogs.dart';
import 'report_sheet.dart';

/// Sohbet ekranından gelen "bu kişi için eylem" isteği.
class SenderActionRequest {
  const SenderActionRequest({
    required this.senderId,
    this.messages = const [],
    this.pressed,
    this.fromMedia = false,
  });

  final String senderId;

  /// Bu kişiden gelen ve cihazda görünen mesajlar, KRONOLOJİK.
  final List<ChatMessage> messages;

  /// Uzun basılan mesaj (rapor sayfasında ön-seçili). Medyadan/menüden açıldıysa null.
  final ChatMessage? pressed;

  /// View-once medya kartından açıldı (rapor, içeriği değil yalnız işareti taşır).
  final bool fromMedia;
}

/// Bildir / engelle / odadan çıkar akışını yönetir (Play UGC).
///
/// DÜRÜSTLÜK: rapor bildirenin e-posta uygulamasından ve yalnız seçtikleriyle gider;
/// engelleme yereldir; çıkarma karşı tarafın cihazındaki hiçbir şeyi silmez. Metinler
/// bunu söyler ve hiçbir yerde aksi iddia edilmez.
class ModerationFlow {
  const ModerationFlow({
    required this.isOwner,
    required this.roomId,
    required this.labelFor,
    required this.isBlocked,
    required this.composeEmail,
    required this.onBlock,
    required this.onRemove,
    this.abuseEmail = kAbuseEmail,
    this.copyText = _copyToClipboard,
  });

  final bool isOwner;
  final String roomId;
  final String Function(String senderId) labelFor;
  final bool Function(String senderId) isBlocked;

  /// mailto taslağını açar; e-posta uygulaması yoksa false.
  final Future<bool> Function(Uri mailto) composeEmail;

  /// Yerel engelleme; kimlik bilinmiyorsa false.
  final Future<bool> Function(String senderId) onBlock;

  /// Owner: odadan çıkarma. Hata gösterimi çağıranındır (friendlyError yolu).
  final Future<bool> Function(String senderId) onRemove;
  final String abuseEmail;
  final Future<void> Function(String text) copyText;

  static Future<void> _copyToClipboard(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  /// [context] sohbet ekranınınkidir (sayfa/diyalog kapandıktan sonra snackbar için).
  Future<void> open(BuildContext context, SenderActionRequest request) async {
    final label = labelFor(request.senderId);
    final action = await showModalBottomSheet<MemberAction>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => MemberActionsSheet(
        memberLabel: label,
        isOwner: isOwner,
        isBlocked: isBlocked(request.senderId),
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case MemberAction.report:
        await _report(context, request, label);
      case MemberAction.block:
        final l = AppLocalizations.of(context);
        await _confirmBlock(context, request.senderId, l.blockConfirmTitle(label), label);
      case MemberAction.remove:
        await _confirmRemove(context, request.senderId, label);
    }
  }

  Future<void> _report(BuildContext context, SenderActionRequest r, String label) async {
    final draft = await showModalBottomSheet<ReportDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportSheet(
        memberLabel: label,
        roomId: roomId,
        messages: r.messages,
        pressed: r.pressed,
        mediaFlagged: r.fromMedia,
      ),
    );
    if (draft == null || !context.mounted) return;

    final opened = await composeEmail(buildReportMailto(draft, to: abuseEmail));
    if (!opened) {
      await copyText(reportPlainText(draft, to: abuseEmail));
      if (!context.mounted) return;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l.reportCopiedFallback(abuseEmail)),
        duration: const Duration(seconds: 10),
      ));
    }
    if (!context.mounted || isBlocked(r.senderId)) return;
    final l = AppLocalizations.of(context);
    await _confirmBlock(context, r.senderId, l.reportAlsoBlockTitle(label), label);
  }

  Future<void> _confirmBlock(
      BuildContext context, String senderId, String title, String label) async {
    final l = AppLocalizations.of(context);
    final ok = await showVaultConfirm(
      context,
      dialogKey: const Key('block_confirm_dialog'),
      confirmKey: 'block_confirm',
      title: title,
      body: isOwner ? l.blockConfirmBodyOwner : l.blockConfirmBody,
      confirmLabel: l.moderationBlock,
      cancelLabel: l.commonCancel,
    );
    if (!ok) return;
    final blocked = await onBlock(senderId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(blocked ? l.blockDone(label) : l.blockFailed),
    ));
  }

  Future<void> _confirmRemove(BuildContext context, String senderId, String label) async {
    final l = AppLocalizations.of(context);
    final ok = await showVaultConfirm(
      context,
      dialogKey: const Key('remove_confirm_dialog'),
      confirmKey: 'remove_confirm',
      title: l.removeConfirmTitle(label),
      body: l.removeConfirmBody,
      confirmLabel: l.removeConfirmButton,
      cancelLabel: l.commonCancel,
      danger: true,
    );
    if (!ok) return;
    final removed = await onRemove(senderId);
    if (!removed || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.removeDone(label))));
  }
}
