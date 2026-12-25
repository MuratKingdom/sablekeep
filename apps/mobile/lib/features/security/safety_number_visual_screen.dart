import 'package:flutter/material.dart';
import '../dev/visual_kit.dart';

/// D) Güvenlik doğrulaması / safety number — premium görsel ekran (Faz 6.8).
class SafetyNumberVisualScreen extends StatelessWidget {
  const SafetyNumberVisualScreen({super.key});

  // 60 haneli numara: 12 grup × 5 hane (sunum amaçlı sabit).
  static const _groups = [
    '08412', '77390', '51624', '33907',
    '21845', '66012', '49538', '10277',
    '85461', '30099', '72184', '55630',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(title: const Text('Güvenlik Doğrulaması')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s8),
                children: [
                  const TgBanner(
                    icon: Icons.gpp_maybe_rounded,
                    label: 'Unverified secure session',
                    color: Tg.warn,
                    sub: 'Oturum şifreli; kimlikler henüz doğrulanmadı.',
                  ),
                  const SizedBox(height: Tg.s16),
                  const Text(
                    'Kimlik anahtarlarını doğrulamak için bağımsız bir kanal kullanın (yüz yüze, telefon veya başka bir uygulama).',
                    style: Tg.body,
                  ),
                  const SizedBox(height: Tg.s20),

                  // Safety number kartı
                  TgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: TgSectionLabel(
                                '60 haneli güvenlik numarası',
                              ),
                            ),
                            SizedBox(width: Tg.s8),
                            Icon(Icons.copy_rounded, size: 16, color: Tg.textMuted),
                          ],
                        ),
                        const SizedBox(height: Tg.s12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 10,
                          children: [
                            for (final g in _groups)
                              Text(g, style: Tg.mono.copyWith(fontSize: 17, letterSpacing: 1.5, fontWeight: FontWeight.w600, color: Tg.textPrimary)),
                          ],
                        ),
                        const SizedBox(height: Tg.s12),
                        const Divider(color: Tg.border, height: 1),
                        const SizedBox(height: 10),
                        const Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 13, color: Tg.textMuted),
                            SizedBox(width: 6),
                            Expanded(child: Text('Her iki cihazda aynı numara görünmelidir.', style: TextStyle(color: Tg.textMuted, fontSize: 12))),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Tg.s12),

                  // QR
                  TgCard(
                    child: Row(
                      children: [
                        Container(
                          width: 54, height: 54,
                          decoration: BoxDecoration(
                            color: Tg.elevated,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Tg.border),
                          ),
                          child: const Icon(Icons.qr_code_2_rounded, size: 32, color: Tg.textPrimary),
                        ),
                        const SizedBox(width: Tg.s12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('QR ile doğrula', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Tg.textPrimary)),
                              SizedBox(height: 3),
                              Text('Karşı tarafın kodunu tarayın veya kendi kodunuzu gösterin.', style: TextStyle(color: Tg.textMuted, fontSize: 12.5, height: 1.35)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Tg.s20),

                  const TgSectionLabel('Katılımcılar'),
                  const SizedBox(height: Tg.s8),
                  _participant('Sen', 'Bu cihaz', Tg.trust),
                  const SizedBox(height: Tg.s8),
                  _participant('Mert A.', 'Karşı taraf', Tg.warn),
                  const SizedBox(height: Tg.s12),
                  const TgHonestyNote('Doğrulama atlanırsa oturum yine şifrelidir; ancak ortadaki-adam (MITM) riskine karşı garanti vermez.'),
                ],
              ),
            ),
            // Sabit alt aksiyon barı
            Container(
              padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s12, Tg.s20, Tg.s16),
              decoration: const BoxDecoration(color: Tg.bg, border: Border(top: BorderSide(color: Tg.border))),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _outlined('QR Göster', Icons.qr_code_rounded)),
                      const SizedBox(width: 10),
                      Expanded(child: _outlined('QR Tara', Icons.qr_code_scanner_rounded)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TgPrimaryButton(label: 'Doğruladım', icon: Icons.check_rounded, color: Tg.ok, onPressed: () {}),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _participant(String name, String role, Color accent) => TgCard(
        padding: const EdgeInsets.symmetric(horizontal: Tg.s12, vertical: 11),
        shadow: false,
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: accent.withValues(alpha: 0.16),
              child: Text(name.characters.first, style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: Tg.s12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Tg.textPrimary)),
                Text(role, style: const TextStyle(color: Tg.textMuted, fontSize: 12)),
              ],
            ),
            const Spacer(),
            const TgChip(label: 'Doğrulanmadı', color: Tg.warn, icon: Icons.schedule_rounded),
          ],
        ),
      );

  Widget _outlined(String label, IconData icon) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: Tg.textSecondary,
          side: const BorderSide(color: Tg.borderStrong),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        ),
        onPressed: () {},
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
