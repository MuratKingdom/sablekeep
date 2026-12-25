import 'package:flutter/material.dart';

import '../../ui/visual_kit.dart';

/// KASA onay diyaloğu. [danger] yalnız yıkıcı eylemde (odadan çıkar) kırmızıdır;
/// engelleme yerel ve geri alınabilir bir tercih olduğu için kırmızı DEĞİLDİR.
Future<bool> showVaultConfirm(
  BuildContext context, {
  required Key dialogKey,
  required String confirmKey,
  required String title,
  required String body,
  required String confirmLabel,
  required String cancelLabel,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: dialogKey,
      backgroundColor: Tg.vaultSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tg.radius),
        side: const BorderSide(color: Tg.vaultBorder),
      ),
      title: Text(title, style: Tg.title.copyWith(color: Tg.vaultInk)),
      content: Text(body, style: Tg.body.copyWith(color: Tg.vaultInkMuted, fontSize: 14)),
      actions: [
        TextButton(
          key: Key('${confirmKey}_cancel'),
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel, style: const TextStyle(color: Tg.vaultInkMuted)),
        ),
        TextButton(
          key: Key(confirmKey),
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel,
              style: TextStyle(
                  color: danger ? Tg.alertOnVault : Tg.vaultInk,
                  fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return ok == true;
}
