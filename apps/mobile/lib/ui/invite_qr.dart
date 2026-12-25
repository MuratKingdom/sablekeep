import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'visual_kit.dart';

/// Faz 6.15b — davet QR kartı. İçerik = deep link (`tokengate://join?t=...`);
/// misafir sistem kamerasıyla taratınca uygulama açılır ve otomatik katılır.
///
/// GÜVENLİK: QR, davet token'ını görsel taşır → daima FLAG_SECURE ekran içinde
/// gösterilir (lobby zaten SecureScreen altında; screenshot alınamaz, fiziksel
/// gösterim/taratma mümkün). Token/link buradan LOGLANMAZ.
class InviteQr extends StatelessWidget {
  const InviteQr({super.key, required this.data, this.size = 190});
  final String data; // tokengate://join?t=tg_...
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      // QR kontrastı için beyaz zemin (koyu temada tarayıcı güvenilirliği).
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Tg.borderStrong),
      ),
      child: QrImageView(
        data: data,
        version: QrVersions.auto,
        size: size,
        gapless: true,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Color(0xFF0D1014), // Tg.bg tonu — saf görsel tercih
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Color(0xFF0D1014),
        ),
      ),
    );
  }
}
