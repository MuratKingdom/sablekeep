import 'package:flutter/material.dart';
import 'visual_kit.dart';

/// Hata/uç durum kataloğu — pilot QA için tek ekranda görünür referans.
/// Gerçek akışta bu durumlar SessionController.errorCode + phase ile tetiklenir.
/// İçeriksiz kodlar: token/JWT/plaintext YANSITILMAZ.
class ErrorStatesVisualScreen extends StatelessWidget {
  const ErrorStatesVisualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(title: const Text('Hata durumları')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Tg.s16, Tg.s8, Tg.s16, Tg.s24),
        children: const [
          TgSectionLabel('Katılım (REST)'),
          SizedBox(height: Tg.s12),
          TgBanner(icon: Icons.gpp_bad_outlined, label: 'Geçersiz token', color: Tg.danger, sub: 'invalid_token · token formatı/eşleşmesi reddedildi'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.block_flipped, label: 'Token kullanılmış/iptal', color: Tg.warn, sub: 'forbidden · tek kullanımlık davet tüketildi veya iptal edildi'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.block_rounded, label: 'Yetkisiz', color: Tg.danger, sub: 'unauthorized · oturum/oda yetkisi yok'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.speed_rounded, label: 'Hız sınırı', color: Tg.warn, sub: 'rate_limited · kısa süre sonra tekrar deneyin'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.cloud_off_rounded, label: 'Sunucu hatası', color: Tg.danger, sub: 'server_error · içeriksiz; gövde loglanmaz'),
          SizedBox(height: Tg.s24),
          TgSectionLabel('Bağlantı (Gateway WS)'),
          SizedBox(height: Tg.s12),
          TgBanner(icon: Icons.link_off_rounded, label: 'Bağlantı koptu', color: Tg.warn, sub: 'connection_lost · offline kuyruk yok (Zero-Trace)'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.person_off_outlined, label: 'Karşı taraf çevrimdışı', color: Tg.warn, sub: 'peer_offline · mesaj düşer, persist edilmez'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.lock_reset_rounded, label: 'Kimlik değişti', color: Tg.danger, sub: 'peer_identity_changed · trust SIFIRLANIR, doğrulama gerekir'),
          SizedBox(height: Tg.s24),
          TgSectionLabel('View-once medya'),
          SizedBox(height: Tg.s12),
          TgBanner(icon: Icons.visibility_off_rounded, label: 'Zaten görüntülendi', color: Tg.danger, sub: 'consumed · view-once: ikinci açılış engellendi'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.hourglass_disabled_rounded, label: 'Süre doldu', color: Tg.warn, sub: 'expired · medya TTL geçti'),
          SizedBox(height: 10),
          TgBanner(icon: Icons.screenshot_monitor_outlined, label: 'Ekran kaydı tespiti', color: Tg.danger, sub: 'captured · içerik karartıldı (FLAG_SECURE)'),
          SizedBox(height: Tg.s20),
          TgHonestyNote(
            'Tüm hata kodları İÇERİKSİZDİR; token/JWT/plaintext kullanıcıya da loglara da '
            'yansıtılmaz. Capture koruması yalnız desteklenen cihazlarda engeller/karartır.',
          ),
        ],
      ),
    );
  }
}
