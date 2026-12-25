import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/api/token_gate_api.dart' show WaitingCandidate;
import '../../l10n/app_localizations.dart';
import 'candidate_approval.dart';
import '../../ui/visual_kit.dart';

/// Bekleme lobisi (owner + guest) — Swiss Vault KAĞIT sunumu. Sonsuz-spinner
/// DEĞİL: bağlam + adım göstergesi + CTA verir.
///
///  - OWNER: davet token'ını GÖSTERİR (misafir okur/girer). Kopyala butonu +
///    "misafir bekleniyor". Ekran FLAG_SECURE altında (screenshot engellenir)
///    ama token fiziksel olarak gösterilebilir.
///  - GUEST: "owner onayı bekleniyor" + iptal.
///
/// Her iki durumda "Vazgeç" CTA'sı vardır (sonsuz bekleme hissini kırar).
class WaitingLobby extends StatelessWidget {
  const WaitingLobby({
    super.key,
    required this.isOwner,
    required this.statusLabel,
    required this.onExit,
    this.shareToken,
    this.shareQr,
    this.pendingCandidates = const [],
    this.onApproveCandidate,
    this.onRejectCandidate,
    this.maxMembers = 2,
    this.onShare,
    this.showNotificationPrompt = false,
    this.onAllowNotifications,
    this.onDismissNotifications,
  });

  /// 2.6 — tek seferlik bildirim izni kartı (yalnız Android 13+ ve izin sorulabilirken).
  final bool showNotificationPrompt;
  final VoidCallback? onAllowNotifications;
  final VoidCallback? onDismissNotifications;

  /// OWNER: daveti işletim sisteminin paylaşım sayfasıyla paylaş. Verilirse
  /// kod kartında birincil "Daveti paylaş" butonu görünür (Kopyala ikincil
  /// kalır). Paylaşım sayfasına bağlama ayrı bir iştir — null ise buton yok.
  final VoidCallback? onShare;

  /// Oda kapasitesi (owner dahil). Davet metni buna göre kurulur: sunucu token'ı
  /// YALNIZ maxMembers <= 2 iken tek kullanımlık üretir
  /// (room.service.ts → tokens.issue({singleUse: max <= 2})). Grup odasında
  /// "yalnız bir kişi katılabilir" demek kullanıcıya yanlış bilgi vermektir.
  final int maxMembers;

  /// OWNER: karar bekleyen adaylar. Owner onaylamadan kimse odaya GİRMEZ —
  /// davet token'ı tek başına yeterli değildir (onay ikinci kapıdır).
  final List<WaitingCandidate> pendingCandidates;

  /// OWNER: adayı odaya al.
  final void Function(String candidateId)? onApproveCandidate;

  /// OWNER: adayı reddet — sunucu davet token'ını da iptal eder.
  final void Function(String candidateId)? onRejectCandidate;

  /// Faz 6.15b — davet deep link'i (`tokengate://join?t=...`); verilirse QR
  /// gösterilir.
  final String? shareQr;

  /// Owner ise davet token'ı gösterilir.
  final bool isOwner;

  /// Faz etiketi (ör. "Misafir bekleniyor…", "Owner onayı bekleniyor…").
  final String statusLabel;

  /// Owner'ın paylaşacağı davet token'ı (guest için null).
  final String? shareToken;

  /// Vazgeç → akıştan çık.
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final token = shareToken;
    final l = AppLocalizations.of(context);
    return PaperScaffold(
      title: isOwner ? l.lobbyTitleOwner : l.lobbyTitleGuest,
      leading: IconButton(
        key: const Key('lobby_exit'),
        icon: const Icon(Icons.close, color: Tg.inkMuted),
        onPressed: onExit,
        tooltip: l.commonCancel,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height - 180,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOwner && token != null) ...[
                Text(l.lobbyInviteHeading,
                    style: Tg.title.copyWith(fontSize: 22)),
                const SizedBox(height: Tg.s8),
                Text(
                  maxMembers <= 2
                      ? l.lobbyInviteSingleUse
                      : l.lobbyInviteGroup(maxMembers),
                  style: Tg.body,
                ),
                const SizedBox(height: Tg.s16),
                _TokenCard(token: token, shareQr: shareQr, onShare: onShare),
                const SizedBox(height: Tg.s32),
              ],
              // ONAY KAPISI — owner karar verene dek aday odaya GİRMEZ.
              if (isOwner && pendingCandidates.isNotEmpty) ...[
                TgSectionLabel(l.commonPendingApprovals),
                const SizedBox(height: Tg.s8),
                for (final c in pendingCandidates)
                  CandidateApprovalCard(
                    key: Key('candidate_${c.candidateId}'),
                    candidate: c,
                    onApprove: onApproveCandidate,
                    onReject: onRejectCandidate,
                  ),
                const SizedBox(height: Tg.s24),
              ],
              if (showNotificationPrompt) ...[
                _NotificationPromptCard(
                  onAllow: onAllowNotifications,
                  onNotNow: onDismissNotifications,
                ),
                const SizedBox(height: Tg.s16),
              ],
              _StatusStepper(isOwner: isOwner),
              const SizedBox(height: Tg.s16),
              // Aktif bekleme kartı (bekliyor → altın; asla kırmızı).
              PaperCard(
                color: Tg.gold.withValues(alpha: 0.06),
                borderColor: Tg.gold.withValues(alpha: 0.34),
                shadow: false,
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Tg.gold.withValues(alpha: 0.9)),
                    ),
                    const SizedBox(width: Tg.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(statusLabel,
                              key: const Key('lobby_status'),
                              style: const TextStyle(
                                  fontFamily: Tg.fontBody,
                                  fontWeight: FontWeight.w600,
                                  color: Tg.ink,
                                  fontSize: 14)),
                          const SizedBox(height: 3),
                          Text(
                            isOwner ? l.lobbyHintOwner : l.lobbyHintGuest,
                            style: Tg.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s16),
              TgSecondaryButton(
                key: const Key('lobby_cancel'),
                label: l.commonCancel,
                icon: Icons.close,
                foreground: Tg.inkMuted,
                onPressed: onExit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Katılım adımları (görsel galeri stepper'ı gerçek role bağlandı).
class _StatusStepper extends StatelessWidget {
  const _StatusStepper({required this.isOwner});
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaperCard(
      child: Column(
        children: isOwner
            ? [
                _Step(
                    label: l.commonRoomCreated,
                    detail: l.lobbyStepTokenReady,
                    state: _S.done),
                _Step(
                    label: l.lobbyStepWaitingGuest,
                    detail: l.lobbyStepWaitingGuestDetail,
                    state: _S.active),
                _Step(
                    label: l.lobbyStepSecureSession,
                    detail: l.lobbyStepKeyExchange,
                    state: _S.pending,
                    isLast: true),
              ]
            : [
                _Step(
                    label: l.lobbyStepTokenVerified,
                    detail: l.lobbyStepApiApproved,
                    state: _S.done),
                _Step(
                    label: l.lobbyStepAwaitingApproval,
                    detail: l.lobbyStepOwnerReviewing,
                    state: _S.active),
                _Step(
                    label: l.lobbyStepSecureSession,
                    detail: l.lobbyStepKeyExchange,
                    state: _S.pending,
                    isLast: true),
              ],
      ),
    );
  }
}

enum _S { done, active, pending }

class _Step extends StatelessWidget {
  const _Step(
      {required this.label,
      required this.detail,
      required this.state,
      this.isLast = false});
  final String label;
  final String detail;
  final _S state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    // done → başarı yeşili · active → gold (bekliyor) · pending → faint.
    // Bordo tamamlanmış adımda "tehlike" gibi okunuyordu.
    final (color, icon) = switch (state) {
      _S.done => (Tg.ok, Icons.check_circle_rounded),
      _S.active => (Tg.gold, Icons.adjust_rounded),
      _S.pending => (Tg.inkFaint, Icons.circle_outlined),
    };
    final active = state != _S.pending;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(icon, color: color, size: 20),
              if (!isLast)
                Expanded(
                    child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        color: Tg.hairline)),
            ],
          ),
          const SizedBox(width: Tg.s12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : Tg.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                        fontFamily: Tg.fontBody,
                        color: active ? Tg.ink : Tg.inkFaint,
                        fontWeight: state == _S.active
                            ? FontWeight.w700
                            : FontWeight.w600,
                        fontSize: 14,
                      )),
                  const SizedBox(height: 1),
                  Text(detail, style: Tg.caption),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Davet kodu kartı — lobinin birincil nesnesi: kod büyük ve okunur, birincil
/// eylem (paylaş; yoksa kopyala) kartın içinde.
class _TokenCard extends StatelessWidget {
  const _TokenCard({required this.token, this.shareQr, this.onShare});
  final String token;
  final String? shareQr;
  final VoidCallback? onShare;

  Future<void> _copy(BuildContext context, AppLocalizations l) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(l.lobbyTokenCopied),
            duration: const Duration(seconds: 2)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final share = onShare;
    return PaperCard(
      color: Tg.paper,
      borderColor: Tg.brand.withValues(alpha: 0.35),
      padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s16, Tg.s20, Tg.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.vpn_key_rounded, size: 18, color: Tg.brand),
              const SizedBox(width: Tg.s8),
              TgSectionLabel(l.lobbyTokenLabel),
            ],
          ),
          const SizedBox(height: Tg.s16),
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: Tg.s12, vertical: Tg.s16),
            decoration: BoxDecoration(
              color: Tg.paperAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              token,
              key: const Key('token_value'),
              style: Tg.mono.copyWith(
                fontSize: 19,
                height: 1.4,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Tg.s16),
          if (share != null) ...[
            TgPrimaryButton(
              key: const Key('share_invite_button'),
              label: l.lobbyShare,
              icon: Icons.ios_share_rounded,
              onPressed: share,
            ),
            const SizedBox(height: Tg.s8),
            TgSecondaryButton(
              key: const Key('copy_token_button'),
              label: l.lobbyCopy,
              icon: Icons.copy_rounded,
              onPressed: () => _copy(context, l),
            ),
          ] else
            TgPrimaryButton(
              key: const Key('copy_token_button'),
              label: l.lobbyCopy,
              icon: Icons.copy_rounded,
              onPressed: () => _copy(context, l),
            ),
          const SizedBox(height: Tg.s12),
          TgHonestyNote(l.lobbyTokenNote),
        ],
      ),
    );
  }
}

/// 2.6 — bildirim izni gerekçe kartı. Lobide, adım göstergesinin üstünde; sohbeti
/// bölmeyen, kapatılabilir bir öneri (uyarı değil → altın/kırmızı YOK, nötr kağıt).
class _NotificationPromptCard extends StatelessWidget {
  const _NotificationPromptCard({this.onAllow, this.onNotNow});
  final VoidCallback? onAllow;
  final VoidCallback? onNotNow;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaperCard(
      key: const Key('notify_prompt_card'),
      color: Tg.paperAlt,
      borderColor: Tg.hairline,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(Tg.s16, Tg.s16, Tg.s16, Tg.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TgIconBox(Icons.notifications_none_rounded, color: Tg.brand, size: 40),
              const SizedBox(width: Tg.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.notifyPromptTitle, style: Tg.title.copyWith(fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(l.notifyPromptBody,
                        style: Tg.body.copyWith(fontSize: 14, color: Tg.ink)),
                    const SizedBox(height: 6),
                    Text(l.notifyPromptPrivacy, style: Tg.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Tg.s8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const Key('notify_prompt_not_now'),
                onPressed: onNotNow,
                style: TextButton.styleFrom(
                    foregroundColor: Tg.inkMuted, minimumSize: const Size(64, 48)),
                child: Text(l.permNotNow,
                    style: const TextStyle(
                        fontFamily: Tg.fontBody, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: Tg.s4),
              TextButton(
                key: const Key('notify_prompt_allow'),
                onPressed: onAllow,
                style: TextButton.styleFrom(
                    foregroundColor: Tg.brand, minimumSize: const Size(64, 48)),
                child: Text(l.notifyPromptAllow,
                    style: const TextStyle(
                        fontFamily: Tg.fontBody, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
