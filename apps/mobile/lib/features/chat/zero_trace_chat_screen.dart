import 'package:flutter/material.dart';
import '../../core/session/session_controller.dart'
    show IncomingMedia, OutgoingMedia, OutgoingMediaStatus;
import '../../core/trust/trust_store.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';
import '../moderation/moderation_flow.dart' show SenderActionRequest;
import '../security/trust_status_ui.dart';
import 'message_bubble.dart';
import 'message_composer.dart';

/// Sohbet akışındaki her öğe türünden karşılaştırılabilir zaman damgası çıkarır.
///
/// Üç ayrı tip (mesaj / gelen medya / giden medya) tek bir zaman ekseninde sıralanır;
/// bu olmadan medya kartları mesajlardan bağımsız bir blok gibi davranır.
///
/// `ChatMessage.ts` null olabilir (opsiyonel alan). Null'ı 0 saymak, damgasız bir
/// öğeyi en eskiye iter — akışın SONUNU bozmaz, yalnız başına yerleşir. Sessizce
/// listenin dibine düşmesinden iyidir.
int _ts(Object o) => switch (o) {
      ChatMessage m => m.ts ?? 0,
      IncomingMedia m => m.ts,
      OutgoingMedia m => m.ts,
      _ => 0,
    };

/// Zero-Trace chat ekranı (premium Tg sunumu). Mesajlar client-side decrypt edilmiş
/// plaintext (server görmez). Üst banner trust durumunu gösterir; 'changed' bloklayıcıdır.
/// Görsel katman: Visual Gallery'deki premium tasarım gerçek state'e bağlandı (Faz 6.11C).
/// TTL sayacı BİLEREK yok: API oda TTL'i sunmuyor; sahte sayaç dürüstlük ihlali olurdu.
class ZeroTraceChatScreen extends StatelessWidget {
  final List<ChatMessage> messages;
  final TrustStatus trustStatus;

  /// Gönder. `false` dönerse gönderim REDDEDİLDİ → composer metni korur (bkz. [MessageComposer]).
  final ComposerSend onSend;
  final VoidCallback onOpenSafetyNumber;

  /// 2.5 — başarısız giden mesaja dokunulunca cid ile yeniden gönderim.
  final void Function(String cid)? onRetry;

  /// Faz 6.13 — view-once medya. Gelen teklifler kart olarak listelenir;
  /// [onOpenMedia] tek-kez açılışı başlatır. [onAttach] composer'da "+" gösterir.
  final List<IncomingMedia> incomingMedia;
  final List<OutgoingMedia> outgoingMedia;
  final void Function(IncomingMedia media)? onOpenMedia;
  final VoidCallback? onAttach;

  /// Faz 6.16 — 1:1 sesli/görüntülü çağrı başlatma (verilirse appbar'da butonlar).
  final VoidCallback? onVoiceCall;
  final VoidCallback? onVideoCall;

  /// Play UGC — gelen mesaja/medyaya uzun basınca o kişi için bildir/engelle/çıkar.
  /// Verilirse başlıkta ⋮ menüsünde de "Bildir veya engelle" görünür (keşfedilebilirlik).
  final void Function(BuildContext context, SenderActionRequest request)? onSenderActions;

  /// 1:1 odada karşı tarafın memberId'si: ⋮ menüsü doğrudan onun sayfasını açar.
  /// Belirsizse (grup / henüz kimse yok) menü uzun-basma ipucunu gösterir.
  final String? directPeerId;

  /// Bu odada BAĞLI ve engellenmiş kişi sayısı (>0 ise dürüst ince uyarı).
  final int blockedCount;

  const ZeroTraceChatScreen({
    super.key,
    required this.messages,
    required this.trustStatus,
    required this.onSend,
    required this.onOpenSafetyNumber,
    this.onRetry,
    this.incomingMedia = const [],
    this.outgoingMedia = const [],
    this.onOpenMedia,
    this.onAttach,
    this.onVoiceCall,
    this.onVideoCall,
    this.onSenderActions,
    this.directPeerId,
    this.blockedCount = 0,
  });

  /// Bu gönderenden gelen (görünür) mesajlar, kronolojik.
  List<ChatMessage> _messagesFrom(String senderId) {
    final list = messages.where((m) => !m.mine && m.senderId == senderId).toList();
    list.sort((a, b) => (a.ts ?? 0).compareTo(b.ts ?? 0));
    return list;
  }

  void _actionsFor(BuildContext context, String senderId,
      {ChatMessage? pressed, bool fromMedia = false}) {
    onSenderActions?.call(
      context,
      SenderActionRequest(
        senderId: senderId,
        messages: _messagesFrom(senderId),
        pressed: pressed,
        fromMedia: fromMedia,
      ),
    );
  }

  /// ⋮ → "Bildir veya engelle": tek bir karşı taraf varsa onun sayfası, yoksa ipucu.
  void _onReportMenu(BuildContext context, AppLocalizations l) {
    final peer = directPeerId;
    if (peer != null) {
      _actionsFor(context, peer);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      key: const Key('long_press_hint'),
      content: Text(l.moderationLongPressHint),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final banner = trustBanner(trustStatus);
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tg.vaultBg,
      appBar: AppBar(
        backgroundColor: Tg.vaultBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        iconTheme: const IconThemeData(color: Tg.vaultInkMuted),
        title: Row(
          children: [
            const TgIconBox(Icons.meeting_room_rounded,
                color: Tg.brand, size: 34),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(l.chatRoomTitle,
                    style: const TextStyle(
                        fontFamily: Tg.fontDisplay,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Tg.vaultInk)),
                Row(
                  children: [
                    Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: banner.color, shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(l.chatE2eeSubtitle,
                        style: const TextStyle(
                            fontSize: 11.5, color: Tg.vaultInkMuted)),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Faz 6.16: 1:1 E2EE çağrı (DTLS-SRTP).
          if (onVoiceCall != null)
            IconButton(
              key: const Key('voice_call_button'),
              icon: const Icon(Icons.call_rounded, color: Tg.vaultInkMuted),
              tooltip: l.chatVoiceCall,
              onPressed: onVoiceCall,
            ),
          if (onVideoCall != null)
            IconButton(
              key: const Key('video_call_button'),
              icon: const Icon(Icons.videocam_rounded, color: Tg.vaultInkMuted),
              tooltip: l.chatVideoCall,
              onPressed: onVideoCall,
            ),
          IconButton(
            key: const Key('safety_number_action'),
            icon: Icon(banner.icon, color: banner.color),
            tooltip: l.commonSafetyNumber,
            onPressed: onOpenSafetyNumber,
          ),
          if (onSenderActions != null)
            Builder(
              // Builder: snackbar/sayfa için Scaffold'un ALTINDAKİ context gerekir.
              builder: (menuCtx) => PopupMenuButton<String>(
                key: const Key('chat_overflow_menu'),
                tooltip: l.moderationMenuTooltip,
                icon: const Icon(Icons.more_vert_rounded, color: Tg.vaultInkMuted),
                color: Tg.vaultSurface,
                onSelected: (_) => _onReportMenu(menuCtx, l),
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    key: const Key('menu_report_block'),
                    value: 'report_block',
                    height: 48,
                    child: Row(
                      children: [
                        const Icon(Icons.flag_outlined, size: 20, color: Tg.vaultInk),
                        const SizedBox(width: Tg.s12),
                        Text(l.moderationMenuReportBlock,
                            style: const TextStyle(
                                fontFamily: Tg.fontBody, color: Tg.vaultInk, fontSize: 14.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Doğrulanmış oturumda banner tek satıra iner (dikkat dağıtmaz);
            // doğrulanmamış/değişmiş durumda tam banner kalır.
            Padding(
              padding: const EdgeInsets.fromLTRB(Tg.s16, 0, Tg.s16, Tg.s4),
              child: trustStatus == TrustStatus.verified
                  ? _VerifiedLine(
                      key: const Key('trust_banner'),
                      color: banner.color,
                      icon: banner.icon,
                      onOpenSafetyNumber: onOpenSafetyNumber,
                    )
                  : _TrustBannerFull(
                      key: const Key('trust_banner'),
                      icon: banner.icon,
                      color: banner.color,
                      label: trustBannerLabel(l, trustStatus),
                      sub: banner.isBlocking
                          ? l.chatBannerBlocked
                          : l.chatBannerActive,
                      onOpenSafetyNumber: onOpenSafetyNumber,
                    ),
            ),
            // Engelleme yereldir: bu odadaki engellenen kişi gönderdiklerimizi hâlâ
            // görür. Bunu bir kez söylemek, "engelledim, artık güvendeyim" yanılgısını önler.
            if (blockedCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(Tg.s16, Tg.s4, Tg.s16, 0),
                child: _BlockedNotice(
                  key: const Key('blocked_members_notice'),
                  text: l.chatBlockedNotice(blockedCount),
                ),
              ),
            Expanded(
              child: (messages.isEmpty &&
                      incomingMedia.isEmpty &&
                      outgoingMedia.isEmpty)
                  ? const _EmptyState()
                  // Döküm tam genişlik: eski sol kenar "sınıflandırma çubuğu"
                  // ekranın kenarında başıboş bir bordo çizgi gibi okunuyordu.
                  : Builder(builder: (context) {
                      // Görünür öğeler TEK bir düz dizine indirgenir (yalnız
                      // referans kopyalama — widget kurulmaz).
                      //
                      // reverse:true çocukları alttan yukarı dizer → dizinin BAŞI
                      // ekranın ALTI demektir. Bu yüzden EN YENİ öğe index 0'da olmalı
                      // (ts'e göre AZALAN sıra).
                      //
                      // CİHAZ TESTİ BULGUSU (2026-08-24) — "medya hep altta kalıyor":
                      // Burada eskiden üç koleksiyon zamana göre birleştirilmiyor,
                      // arka arkaya EKLENİYORDU:
                      //     [...incomingMedia, ...outgoingMedia, ...messages]
                      // Medya daima dizinin başında kaldığı için ekranın en altına
                      // çivileniyor, sonradan gelen METİN mesajları onun üstünde
                      // birikiyordu. Sohbet akışı ters dönüyor ve view-once medya
                      // görünür alandan çıkıp açılmadan süresi doluyordu.
                      //
                      // Doğrusu: hepsini TEK zaman ekseninde sıralamak.
                      final ogeler = <Object>[
                        ...incomingMedia,
                        ...outgoingMedia,
                        ...messages,
                      ]..sort((a, b) => _ts(b).compareTo(_ts(a)));
                      return ListView.builder(
                        // TERS liste: en yeni içerik DAİMA görünür alanda kalır.
                        // Düz listede yeni mesaj/medya altta birikiyor ama görünüm
                        // yukarıda kalıyordu; view-once medya bu yüzden "hep altta"
                        // kaybolup açılmadan süresi doluyordu.
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(
                            Tg.s16, Tg.s8, Tg.s16, Tg.s12),
                        // PERFORMANS: builder YALNIZ görünen öğeleri kurar.
                        // Eskiden ListView(children: [...]) her karede TÜM mesaj
                        // widget'larını yeniden inşa ediyordu — sohbet uzadıkça
                        // her yeni mesajda kare düşüyordu (O(n) → O(görünen)).
                        itemCount: ogeler.length,
                        itemBuilder: (context, i) {
                          final o = ogeler[i];
                          return switch (o) {
                            IncomingMedia() => _IncomingMediaCard(
                                o,
                                onOpen: onOpenMedia,
                                onLongPress: onSenderActions == null
                                    ? null
                                    : () => _actionsFor(context, o.from, fromMedia: true),
                                longPressHint: l.moderationSemanticsHint,
                              ),
                            OutgoingMedia() => _OutgoingMediaCard(o),
                            ChatMessage() => MessageBubble(
                                o,
                                onLongPress: (onSenderActions == null ||
                                        o.mine ||
                                        o.senderId == null)
                                    ? null
                                    : () => _actionsFor(context, o.senderId!, pressed: o),
                                longPressHint: l.moderationSemanticsHint,
                                onRetry: (onRetry == null || !o.isFailed || o.cid == null)
                                    ? null
                                    : () => onRetry!(o.cid!),
                              ),
                            _ => const SizedBox.shrink(),
                          };
                        },
                      );
                    }),
            ),
            // 'changed' durumunda gönderim bloklanır (yeniden doğrulama gerekir).
            // Kırmızının "uyarı" işi: tam-genişlik TgAlertSlab (kenardan kenara).
            if (banner.isBlocking)
              TgAlertSlab(
                key: const Key('blocked_notice'),
                icon: Icons.gpp_bad_rounded,
                title: l.chatSendBlocked,
              )
            else
              MessageComposer(onSend: onSend, onAttach: onAttach),
          ],
        ),
      ),
    );
  }
}

/// Gelen view-once medya kartı — "1 kez aç" (Visual Gallery kart dili).
class _IncomingMediaCard extends StatelessWidget {
  const _IncomingMediaCard(this.media, {this.onOpen, this.onLongPress, this.longPressHint});
  final IncomingMedia media;
  final void Function(IncomingMedia media)? onOpen;
  final VoidCallback? onLongPress;
  final String? longPressHint;

  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    final cb = onLongPress;
    if (cb == null) return card;
    return Semantics(
      onLongPress: cb,
      onLongPressHint: longPressHint,
      child: GestureDetector(onLongPress: cb, excludeFromSemantics: true, child: card),
    );
  }

  Widget _card(BuildContext context) {
    final canOpen = onOpen != null && media.mediaKeyB64 != null;
    final l = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: const BoxConstraints(maxWidth: 310),
        child: VaultCard(
          color: Tg.vaultSurfaceAlt,
          shadow: false,
          padding: const EdgeInsets.all(Tg.s12),
          child: Row(
            children: [
              const TgIconBox(Icons.visibility_outlined,
                  color: Tg.goldVault, size: 42),
              const SizedBox(width: Tg.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.mediaViewOnce,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Tg.vaultInk)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.lock_rounded,
                            size: 12, color: Tg.vaultInkMuted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            l.chatMediaViewOnceMeta(
                                media.mimeType ?? l.chatMediaEncrypted),
                            style: const TextStyle(
                                color: Tg.vaultInkMuted, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: Key('open_media_${media.mediaId}'),
                style: FilledButton.styleFrom(
                  backgroundColor: Tg.goldVault.withValues(alpha: 0.16),
                  foregroundColor: Tg.goldVault,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: canOpen ? () => onOpen!(media) : null,
                child: Text(l.chatMediaOpen,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Giden view-once medya durumu kartı (gönderildi / görüntülendi / başarısız).
class _OutgoingMediaCard extends StatelessWidget {
  const _OutgoingMediaCard(this.media);
  final OutgoingMedia media;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (label, color, icon) = switch (media.status) {
      OutgoingMediaStatus.sending => (
          l.chatMediaSending,
          Tg.vaultInkMuted,
          Icons.upload_rounded
        ),
      OutgoingMediaStatus.sent => (
          l.chatMediaSent,
          Tg.vaultInkMuted,
          Icons.check_rounded
        ),
      OutgoingMediaStatus.opened => (
          l.chatMediaOpened,
          Tg.okOnVault,
          Icons.done_all_rounded
        ),
      OutgoingMediaStatus.failed => (
          l.chatMediaFailed,
          Tg.alertOnVault,
          Icons.error_outline_rounded
        ),
    };
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: const BoxConstraints(maxWidth: 310),
        child: VaultCard(
          color: Tg.brand.withValues(alpha: 0.12),
          borderColor: Tg.brand.withValues(alpha: 0.28),
          shadow: false,
          padding: const EdgeInsets.all(Tg.s12),
          child: Row(
            children: [
              const TgIconBox(Icons.visibility_outlined,
                  color: Tg.brand, size: 38),
              const SizedBox(width: Tg.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.mediaViewOnce,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Tg.vaultInk)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(icon, size: 13, color: color),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(label,
                              style: TextStyle(color: color, fontSize: 12),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bu odada engellenmiş biri var — ince, nötr satır (alarm değil; bilgi).
class _BlockedNotice extends StatelessWidget {
  const _BlockedNotice({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Tg.s12, vertical: Tg.s8),
      decoration: BoxDecoration(
        color: Tg.vaultSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Tg.vaultBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.block_rounded, size: 15, color: Tg.goldVault),
          ),
          const SizedBox(width: Tg.s8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontFamily: Tg.fontBody,
                    fontSize: 12.5,
                    height: 1.35,
                    color: Tg.vaultInkMuted)),
          ),
        ],
      ),
    );
  }
}

/// Boş oda durumu — "dev/mock" hissi yerine bağlam verir.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Tg.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TgIconBox(Icons.lock_outline_rounded,
                color: Tg.brand, size: 52),
            const SizedBox(height: Tg.s16),
            Text(l.chatEmptyTitle,
                style: Tg.title.copyWith(color: Tg.vaultInk)),
            const SizedBox(height: Tg.s8),
            Text(
              l.chatEmptyBody,
              style: Tg.body.copyWith(color: Tg.vaultInkMuted, fontSize: 13.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Doğrulanmış oturum — tek satır: ikon + "Doğrulandı" + güvenlik numarası bağlantısı.
/// Doğrulama tamamlandıysa tam banner gereksiz yer kaplar; durum yine görünür kalır.
class _VerifiedLine extends StatelessWidget {
  const _VerifiedLine({
    super.key,
    required this.color,
    required this.icon,
    required this.onOpenSafetyNumber,
  });
  final Color color;
  final IconData icon;
  final VoidCallback onOpenSafetyNumber;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.only(left: Tg.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: Tg.s8),
          Expanded(
            child: Semantics(
              label: l.chatTrustVerified,
              excludeSemantics: true,
              child: Text(
                l.chatTrustVerifiedShort,
                style: TextStyle(
                  color: color,
                  fontFamily: Tg.fontBody,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          _SafetyNumberLink(onPressed: onOpenSafetyNumber),
        ],
      ),
    );
  }
}

/// Doğrulanmamış / anahtarı değişmiş oturum — tam banner (kasa zemini için
/// okunur renkler) + güvenlik numarasına giden eylem.
class _TrustBannerFull extends StatelessWidget {
  const _TrustBannerFull({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.sub,
    required this.onOpenSafetyNumber,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String sub;
  final VoidCallback onOpenSafetyNumber;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(Tg.s12, Tg.s12, Tg.s4, Tg.s4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: Tg.s8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontFamily: Tg.fontBody,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: const TextStyle(
                          color: Tg.vaultInkMuted,
                          fontFamily: Tg.fontBody,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _SafetyNumberLink(onPressed: onOpenSafetyNumber),
          ),
        ],
      ),
    );
  }
}

/// Güvenlik numarası ekranına giden küçük metin butonu (≥48dp dokunma alanı).
class _SafetyNumberLink extends StatelessWidget {
  const _SafetyNumberLink({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Tg.vaultInk,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: Tg.s12),
        textStyle: const TextStyle(
          fontFamily: Tg.fontBody,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      onPressed: onPressed,
      child: Text(l.chatViewSafetyNumber),
    );
  }
}
