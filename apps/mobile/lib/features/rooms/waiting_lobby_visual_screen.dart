import 'package:flutter/material.dart';
import '../dev/visual_kit.dart';

/// B) Bekleme lobisi / owner approval — premium görsel ekran (Faz 6.8).
class WaitingLobbyVisualScreen extends StatelessWidget {
  const WaitingLobbyVisualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(title: const Text('Bekleme Lobisi')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TgBanner(icon: Icons.verified_rounded, label: 'Token doğrulandı', color: Tg.ok),
              const SizedBox(height: Tg.s20),

              // Oda kartı
              TgCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        TgIconBox(Icons.meeting_room_rounded, color: Tg.trust, size: 44),
                        SizedBox(width: Tg.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Zero-Trace Room', style: Tg.title),
                              SizedBox(height: 2),
                              Text(
                                'Uçtan uca şifreli • iz bırakmayan relay',
                                style: Tg.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Tg.s16),
                    const Divider(color: Tg.border, height: 1),
                    const SizedBox(height: Tg.s12),
                    Row(
                      children: [
                        _metric(Icons.timer_outlined, '30 dk', 'Süre'),
                        _metric(Icons.person_outline_rounded, 'Mert A.', 'Sahip'),
                        _metric(Icons.group_outlined, '2 / 8', 'Katılımcı'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s20),

              const TgSectionLabel('Katılım durumu'),
              const SizedBox(height: Tg.s12),
              const _Stepper(),

              const Spacer(),

              // Waiting state
              TgCard(
                color: Tg.warn.withValues(alpha: 0.08),
                borderColor: Tg.warn.withValues(alpha: 0.32),
                shadow: false,
                child: Row(
                  children: [
                    SizedBox(
                      width: 22, height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Tg.warn.withValues(alpha: 0.9)),
                    ),
                    const SizedBox(width: Tg.s12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Oda sahibi onayı bekleniyor', style: TextStyle(fontWeight: FontWeight.w600, color: Tg.textPrimary, fontSize: 14)),
                          SizedBox(height: 3),
                          Text('Onay sonrası Zero-Trace şifreleme ile güvenli oturumunuz başlayacak.',
                              style: TextStyle(color: Tg.textMuted, fontSize: 12.5, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s16),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Tg.danger,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                      side: BorderSide(color: Tg.danger.withValues(alpha: 0.35)),
                    ),
                  ),
                  onPressed: () {},
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Lobiden ayrıl', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String value, String label) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 17, color: Tg.textMuted),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Tg.textPrimary)),
            const SizedBox(height: 1),
            Text(label, style: const TextStyle(color: Tg.textMuted, fontSize: 11.5)),
          ],
        ),
      );
}

class _Stepper extends StatelessWidget {
  const _Stepper();
  @override
  Widget build(BuildContext context) {
    return const TgCard(
      child: Column(
        children: [
          _Step(label: 'Token doğrulandı', detail: 'API onayladı', state: _S.done),
          _Step(label: 'Onay bekleniyor', detail: 'Oda sahibi gözden geçiriyor', state: _S.active),
          _Step(label: 'Güvenli oturum', detail: 'E2EE anahtar değişimi', state: _S.pending, isLast: true),
        ],
      ),
    );
  }
}

enum _S { done, active, pending }

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.detail, required this.state, this.isLast = false});
  final String label;
  final String detail;
  final _S state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (state) {
      _S.done => (Tg.ok, Icons.check_circle_rounded),
      _S.active => (Tg.warn, Icons.adjust_rounded),
      _S.pending => (Tg.textMuted, Icons.circle_outlined),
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
                Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 3), color: Tg.border)),
            ],
          ),
          const SizedBox(width: Tg.s12),
          // Expanded (Flexible DEGIL): metin blogu KALAN genisligi almali.
          // Flexible.loose dogal genisligi korudugu icin tasmayi cozmezdi.
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : Tg.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                        color: active ? Tg.textPrimary : Tg.textMuted,
                        fontWeight: state == _S.active ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 14,
                      )),
                  const SizedBox(height: 1),
                  // maxLines:1 — bu ekran sabit yukseklikli: kok Column'daki
                  // Spacer, icerik buyudugunde sifira cokup DIKEY tasmaya
                  // donuyor. `detail` kisa bir durum metni, gercek fontla
                  // zaten tek satira sigiyor; sabitlemek adim yuksekligini
                  // deterministik yapiyor.
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Tg.textMuted, fontSize: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
