import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/session/delivery_status.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Chat mesajı. `text` YALNIZCA client-side decrypt edilmiş plaintext'tir (server görmez).
/// `ts` (epoch ms) verilirse baloncukta HH:mm gösterilir — SessionController'dan gelir.
class ChatMessage {
  final String text;
  final bool mine;
  final int? ts;

  /// Faz 6.17 — GRUP: gönderen etiketi (kimliksiz kısa ad, ör. "Üye 3f2a").
  /// 1:1'de null (etiket gösterilmez).
  final String? senderLabel;

  /// Gelen mesajın oda-içi gönderen memberId'si (bildir/engelle hedefi). Kendi
  /// mesajlarımızda null. Kimlik değil: oda-içi opak kimlik; ekranda GÖSTERİLMEZ.
  final String? senderId;

  /// 2.5 — giden mesajın istemci kimliği (yeniden deneme hedefi).
  final String? cid;

  /// 2.5 — giden mesajın teslim durumu. null → durum bilinmiyor (demo/görsel ekranlar)
  /// ya da gelen mesaj.
  final MessageDelivery? delivery;
  final int deliveredCount;
  final DeliveryFailure? failure;

  const ChatMessage(
    this.text,
    this.mine, {
    this.ts,
    this.senderLabel,
    this.senderId,
    this.cid,
    this.delivery,
    this.deliveredCount = 0,
    this.failure,
  });

  bool get isFailed => mine && delivery == MessageDelivery.failed;
}

/// KASA katman mesaj baloncuğu (Swiss Vault): giden = brand tint, gelen =
/// vaultSurface; asimetrik köşe + timestamp. Sohbet dökümünü saran TEK
/// sınıflandırma çubuğu ekran tarafında; her baloncuğa AYRI çubuk YOK.
/// Yalnız sunum; içerik zaten decrypt edilmiş plaintext.
///
/// 2.5 — giden mesajda teslim durumu: saat (gönderiliyor), TEK tik (karşı cihaza
/// iletildi — "okundu" DEĞİL; çift tik bilerek yok), hata + "dokun → yeniden dene".
class MessageBubble extends StatelessWidget {
  final ChatMessage message;

  /// Uzun basma (gelen mesajda bildir/engelle sayfası). Ekran okuyucu ipucu
  /// [longPressHint] ile duyurulur ("iki kez dokunup basılı tutun: …").
  final VoidCallback? onLongPress;
  final String? longPressHint;

  /// 2.5 — başarısız giden mesaja dokunulunca (yeniden gönder).
  final VoidCallback? onRetry;

  const MessageBubble(this.message,
      {super.key, this.onLongPress, this.longPressHint, this.onRetry});

  /// 4.13 — saat, kullanıcının diline ve cihazın 12/24 saat ayarına göre:
  /// cihaz "24 saat" diyorsa Hm (13:05), değilse dilin kendi biçimi jm (EN 1:05 PM,
  /// TR 13:05). Tarih sembolleri yüklenemezse sabit HH:mm'ye düşülür.
  String? _time(BuildContext context) {
    final ts = message.ts;
    if (ts == null) return null;
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    final locale = Localizations.localeOf(context).toString();
    final use24 = MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false;
    try {
      return (use24 ? DateFormat.Hm(locale) : DateFormat.jm(locale)).format(dt);
    } on Object {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final bubble = _bubble(l, _time(context));
    final retry = onRetry;
    if (message.isFailed && retry != null) {
      return Semantics(
        button: true,
        onTapHint: l.chatMsgRetryHint,
        child: GestureDetector(
          key: message.cid == null ? null : Key('msg_retry_${message.cid}'),
          behavior: HitTestBehavior.opaque,
          onTap: retry,
          child: bubble,
        ),
      );
    }
    final cb = onLongPress;
    if (cb == null) return bubble;
    return Semantics(
      onLongPress: cb,
      onLongPressHint: longPressHint,
      child: GestureDetector(
        onLongPress: cb,
        excludeFromSemantics: true,
        child: bubble,
      ),
    );
  }

  Widget _bubble(AppLocalizations l, String? time) {
    final mine = message.mine;
    final failed = message.isFailed;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
        constraints: const BoxConstraints(maxWidth: 290),
        decoration: BoxDecoration(
          color: mine
              ? Tg.brand.withValues(alpha: failed ? 0.10 : 0.18)
              : Tg.vaultSurface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 5),
            bottomRight: Radius.circular(mine ? 5 : 16),
          ),
          border: Border.all(
              color: failed
                  ? Tg.alertOnVault.withValues(alpha: 0.55)
                  : mine
                      ? Tg.brand.withValues(alpha: 0.30)
                      : Tg.vaultBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Grup: gönderen etiketi — mono (kimliksiz kısa ad).
            if (!mine && message.senderLabel != null) ...[
              Text(
                message.senderLabel!,
                style: Tg.mono.copyWith(
                  color: Tg.brand,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
            ],
            Text(message.text,
                style: TextStyle(
                    color: failed ? Tg.vaultInkMuted : Tg.vaultInk,
                    height: 1.35,
                    fontSize: 14.5)),
            if (time != null) ...[
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(time,
                      style: const TextStyle(
                          color: Tg.vaultInkMuted, fontSize: 10.5)),
                  if (mine) ...[
                    const SizedBox(width: 4),
                    _statusIcon(l),
                  ],
                ],
              ),
            ],
            if (failed) _FailedLine(failure: message.failure),
          ],
        ),
      ),
    );
  }

  /// Durum ikonu — ince, vaultInkMuted (YEŞİL YOK; başarısızlık kırmızı).
  Widget _statusIcon(AppLocalizations l) {
    switch (message.delivery) {
      case MessageDelivery.sending:
        return Semantics(
          label: l.chatMsgSending,
          child: const Icon(Icons.schedule_rounded,
              key: Key('msg_status_sending'), size: 12.5, color: Tg.vaultInkMuted),
        );
      case MessageDelivery.failed:
        return Semantics(
          label: l.chatMsgNotDelivered,
          child: const Icon(Icons.error_outline_rounded,
              key: Key('msg_status_failed'), size: 13, color: Tg.alertOnVault),
        );
      case MessageDelivery.sent:
        final n = message.deliveredCount;
        final label = n > 1 ? l.chatMsgDeliveredTo(n) : l.chatMsgDelivered;
        return Semantics(
          label: label,
          excludeSemantics: true,
          child: Row(
            key: const Key('msg_status_sent'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_rounded, size: 13, color: Tg.vaultInkMuted),
              // Grup: kaç cihaza iletildiği (okundu değil).
              if (n > 1) ...[
                const SizedBox(width: 3),
                Text(label,
                    style: const TextStyle(color: Tg.vaultInkMuted, fontSize: 10.5)),
              ],
            ],
          ),
        );
      case null:
        // Durumu bilinmeyen kendi mesajı (demo/görsel ekran): nötr tek tik.
        return const Icon(Icons.check_rounded, size: 13, color: Tg.vaultInkMuted);
    }
  }
}

/// Başarısız giden mesajın altındaki dürüst açıklama + yeniden deneme çağrısı.
class _FailedLine extends StatelessWidget {
  const _FailedLine({required this.failure});
  final DeliveryFailure? failure;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const style = TextStyle(
        color: Tg.alertOnVault, fontSize: 11.5, height: 1.35, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: failure == DeliveryFailure.offline
          // Kimse çevrimiçi değil: NEDEN'i söyle (mesaj saklanmaz → sonra gitmez).
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.chatMsgFailedOffline,
                    style: style.copyWith(fontWeight: FontWeight.w400)),
                const SizedBox(height: 2),
                Text(l.chatMsgTapToRetry, style: style),
              ],
            )
          : Text(l.chatMsgNotDeliveredRetry, style: style),
    );
  }
}
