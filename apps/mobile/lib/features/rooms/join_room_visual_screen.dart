import 'package:flutter/material.dart';
import '../dev/visual_kit.dart';

/// A) Token ile odaya katıl — premium görsel ekran (Faz 6.8). Yalnız sunum.
class JoinRoomVisualScreen extends StatelessWidget {
  const JoinRoomVisualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(
        title: const Text('Sablekeep'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: Tg.s16),
            child: Center(child: TgChip(label: 'Zero-Trace', color: Tg.ok, icon: Icons.verified_user_rounded, subtle: true)),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: Tg.s8),
              const TgIconBox(Icons.shield_outlined, color: Tg.trust, size: 52),
              const SizedBox(height: Tg.s16),
              const Text('Güvenli odaya katıl', style: Tg.display),
              const SizedBox(height: Tg.s8),
              const Text('Token ile davet edildiğiniz Zero-Trace odasına bağlanın.', style: Tg.body),
              const SizedBox(height: Tg.s24),

              // Segmented: Token ile katıl / QR tara
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Tg.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Tg.border),
                ),
                child: Row(
                  children: [
                    _seg('Token ile katıl', Icons.vpn_key_rounded, active: true),
                    _seg('QR tara', Icons.qr_code_scanner_rounded, active: false),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s20),

              const TgSectionLabel('Oda token\'ı'),
              const SizedBox(height: Tg.s8),
              // Token input — valid state
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Tg.s16, vertical: 15),
                decoration: BoxDecoration(
                  color: Tg.surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: Tg.ok.withValues(alpha: 0.55), width: 1.4),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.vpn_key_rounded, color: Tg.textMuted, size: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('TG-4821-91A7',
                          style: Tg.mono.copyWith(fontSize: 18, letterSpacing: 2, fontWeight: FontWeight.w600, color: Tg.textPrimary)),
                    ),
                    const Icon(Icons.check_circle_rounded, color: Tg.ok, size: 18),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s8),
              const Row(
                children: [
                  Icon(Icons.check_rounded, size: 13, color: Tg.ok),
                  SizedBox(width: 6),
                  Text('Geçerli token formatı', style: TextStyle(color: Tg.ok, fontSize: 12)),
                ],
              ),

              const Spacer(),

              // "Token gateway'e gitmez" context kartı
              const TgCard(
                color: Tg.surfaceAlt,
                shadow: false,
                padding: EdgeInsets.all(Tg.s16),
                child: Row(
                  children: [
                    TgIconBox(Icons.alt_route_rounded, color: Tg.trust, size: 36),
                    SizedBox(width: Tg.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Token gateway\'e gitmez', style: TextStyle(color: Tg.textPrimary, fontWeight: FontWeight.w600, fontSize: 13.5)),
                          SizedBox(height: 3),
                          Text('Önce API doğrular; gateway yalnız kısa ömürlü oturum anahtarını görür.',
                              style: TextStyle(color: Tg.textMuted, fontSize: 12.5, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s12),
              const TgHonestyNote('Token yalnızca bu odaya katılım için kullanılır. Saklanmaz, kaydedilmez, paylaşılmaz.'),
              const SizedBox(height: Tg.s16),
              const TgPrimaryButton(label: 'Güvenli Odaya Gir', icon: Icons.lock_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _seg(String label, IconData icon, {required bool active}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: active ? Tg.trust.withValues(alpha: 0.20) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: active ? Border.all(color: Tg.trust.withValues(alpha: 0.45)) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? Tg.trust : Tg.textMuted),
              const SizedBox(width: 7),
              // Flexible (Expanded DEGIL): iki segment Expanded ile genisligi esit
              // paylasiyor, "Token ile katil" dar ekranlarda sigmiyordu. Flexible
              // sigdiginda dogal genisligi korur (mainAxisAlignment.center bozulmaz),
              // sigmadiginda kisalip ... ile biter.
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: TextStyle(
                      color: active ? Tg.textPrimary : Tg.textMuted,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 13.5,
                    )),
              ),
            ],
          ),
        ),
      );
}
