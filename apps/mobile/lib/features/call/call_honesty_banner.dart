import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

// CONTRACT-HONESTY: canlı bir sesli/görüntülü çağrı karşı tarafça (OS kaydedici /
// ikinci cihaz) KAYDEDİLEBİLİR — bu engellenemez. Asla "kaydedilemez" ima edilmez.
// Ses = biyometrik, görüntü = yüz → rıza/AUP notu.
// G1: metinler ARB'de → `callRecordableNotice`, `callAudioCaveat`.

/// Çağrı ekranında KALICI dürüstlük bannerı. Kaybolmaz, kapatılamaz.
///
/// Swiss Vault KASA: bu bir "kayıt uyarısı" — tam-genişlik alert(#C4111C)
/// ÇIĞLIĞI DEĞİL (o yalnız TgAlertSlab'a ait). Ayrı koyu-bordo uyarı tonu:
/// koyu grafit/video üzerinde bile okunur, kapatılamaz hisseder; solda kayıt
/// noktası, üst+alt ince brand hattı sınırı çizer.
class CallHonestyBanner extends StatelessWidget {
  const CallHonestyBanner({super.key});

  /// Koyu-bordo uyarı zemini (alert değil): vaultBg üstüne brand harmanı.
  static const Color _bordo = Color(0xFF3A0E15);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: _bordo,
        border: Border(
          top: BorderSide(color: Tg.brand, width: 2),
          bottom: BorderSide(color: Tg.brand, width: 2),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: Tg.s16, vertical: 11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.fiber_manual_record,
            color: Tg.onBrand,
            size: 13,
          ),
          const SizedBox(width: Tg.s8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.callRecordableNotice,
                  key: const Key('call_honesty_banner'),
                  textAlign: TextAlign.center,
                  style: Tg.caption.copyWith(
                    color: Tg.onBrand,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                // CİHAZ TESTİ: Xiaomi'de ekran kaydında görüntü karardı ama SES
                // kaydedildi. "Ekran korumalı" ifadesi kullanıcıya sesin de
                // korunduğunu düşündürmemeli.
                Text(
                  l.callAudioCaveat,
                  key: const Key('call_audio_caveat'),
                  textAlign: TextAlign.center,
                  style: Tg.caption.copyWith(
                    color: Tg.onBrand.withValues(alpha: 0.78),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
