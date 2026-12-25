import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Kimin, hangi durumdan çıktığı — onay metni buna göre seçilir.
enum LeaveKind {
  /// Odanın sahibi (lobi ya da sohbet). Sunucuda owner'ın çıkışı odayı HERKES için
  /// kapatır (room.service.ts → leave(): owner → closeRoom). Bu yüzden owner'a
  /// "yalnız ben çıkayım, oda açık kalsın" seçeneği SUNULMAZ — öyle bir sonuç yoktur.
  ownerClose,

  /// Odaya kabul edilmiş misafir. Oda diğerleri için sürer.
  guestLeave,

  /// Henüz onay bekleyen misafir. Üyelik yok; bekleme kaydı kendi süresiyle düşer.
  guestWaiting,
}

/// Oturumdan çıkış onayı. `true` → kullanıcı çıkmayı onayladı; `false`/null → kalıyor.
///
/// Tek giriş noktası: sistem geri tuşu, AppBar geri/kapat, lobideki "Vazgeç" ve
/// sohbetteki "Odadan çık" hepsi buradan geçer (çifte/eksik onay olmasın).
Future<bool> confirmLeaveRoom(BuildContext context, LeaveKind kind) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => LeaveRoomDialog(kind: kind),
  );
  return ok == true;
}

class LeaveRoomDialog extends StatelessWidget {
  const LeaveRoomDialog({super.key, required this.kind});
  final LeaveKind kind;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (title, body, confirm) = switch (kind) {
      LeaveKind.ownerClose => (l.leaveOwnerTitle, l.leaveOwnerBody, l.leaveOwnerConfirm),
      LeaveKind.guestLeave => (l.leaveGuestTitle, l.leaveGuestBody, l.leaveGuestConfirm),
      LeaveKind.guestWaiting => (
          l.leaveWaitingTitle,
          l.leaveWaitingBody,
          l.leaveWaitingConfirm
        ),
    };
    // Yıkıcı (geri alınamaz) olan yalnız owner kapatması → alarm kırmızısı.
    // Misafir çıkışı/beklemeyi bırakmak yıkıcı değil → marka tonu.
    final confirmColor = kind == LeaveKind.ownerClose ? Tg.alert : Tg.brand;
    return AlertDialog(
      key: const Key('leave_dialog'),
      backgroundColor: Tg.paper,
      title: Text(title, style: Tg.title),
      content: Text(body, style: Tg.body),
      actions: [
        TextButton(
          key: const Key('leave_dialog_stay'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.leaveStay, style: const TextStyle(color: Tg.inkMuted)),
        ),
        TextButton(
          key: const Key('leave_dialog_confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirm,
              style: TextStyle(color: confirmColor, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
