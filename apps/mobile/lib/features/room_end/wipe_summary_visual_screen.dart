import 'package:flutter/material.dart';
import '../dev/visual_kit.dart';

/// Wipe summary — premium görsel sunum (room_closed sonrası).
/// Statik sunum; gerçek durum SessionController.phase==closed ile bağlanır.
/// Dürüstlük: OS yedeği / fiziksel forensic KAPSAM DIŞI; "%100 iz kalmaz" İDDİASI YOK.
class WipeSummaryVisualScreen extends StatelessWidget {
  const WipeSummaryVisualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Tg.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(Tg.s20, Tg.s24, Tg.s20, Tg.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TgIconBox(Icons.lock_clock_rounded, color: Tg.ok, size: 44),
                  SizedBox(width: Tg.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Oda kapatıldı', style: Tg.title),
                        SizedBox(height: 2),
                        Text('Görüşme sonlandı', style: Tg.caption),
                      ],
                    ),
                  ),
                  TgChip(label: 'WIPED', color: Tg.ok, icon: Icons.check_rounded),
                ],
              ),
              SizedBox(height: Tg.s24),
              TgSectionLabel('Temizlik özeti'),
              SizedBox(height: Tg.s12),
              TgCard(
                child: Column(
                  children: [
                    _WipeRow(icon: Icons.chat_bubble_outline_rounded, label: 'Mesaj geçmişi', detail: 'Bellekten temizlendi', done: true),
                    SizedBox(height: 14),
                    _WipeRow(icon: Icons.key_off_rounded, label: 'Oturum anahtarları', detail: 'Ephemeral anahtarlar düşürüldü', done: true),
                    SizedBox(height: 14),
                    _WipeRow(icon: Icons.photo_library_outlined, label: 'View-once medya', detail: 'Şifreli blob referansları kaldırıldı', done: true),
                    SizedBox(height: 14),
                    _WipeRow(icon: Icons.cloud_off_rounded, label: 'Sunucu durumu', detail: 'Oda kapandı (room_closed: ended)', done: true),
                  ],
                ),
              ),
              SizedBox(height: Tg.s16),
              TgBanner(
                icon: Icons.verified_user_outlined,
                label: 'Zero-Trace: offline kuyruk yok',
                color: Tg.trust,
                sub: 'Bağlantı kapandıktan sonra mesaj saklanmaz; yeniden gönderim için yeni oturum gerekir.',
              ),
              SizedBox(height: Tg.s24),
              TgHonestyNote(
                'Uygulamanın kontrol ettiği veriler temizlenir. OS yedeği, ekran '
                'görüntüsü almış karşı taraf veya fiziksel forensic KAPSAM DIŞIDIR.',
              ),
              SizedBox(height: Tg.s16),
              TgPrimaryButton(label: 'Ana ekrana dön', icon: Icons.home_rounded, color: Tg.ok),
            ],
          ),
        ),
      ),
    );
  }
}

class _WipeRow extends StatelessWidget {
  const _WipeRow({required this.icon, required this.label, required this.detail, required this.done});
  final IconData icon;
  final String label;
  final String detail;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Tg.textSecondary),
        const SizedBox(width: Tg.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Tg.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 1),
              Text(detail, style: Tg.caption),
            ],
          ),
        ),
        Icon(done ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
            size: 19, color: done ? Tg.ok : Tg.textMuted),
      ],
    );
  }
}
