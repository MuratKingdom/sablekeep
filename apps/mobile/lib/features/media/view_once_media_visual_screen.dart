import 'package:flutter/material.dart';
import '../dev/visual_kit.dart';

/// E) View Once Media viewer — premium görsel ekran (Faz 6.8). Yalnız sunum.
class ViewOnceMediaVisualScreen extends StatelessWidget {
  const ViewOnceMediaVisualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(
        title: const Text('View Once Media'),
        actions: const [
          Center(child: TgChip(label: 'Kalan 1', color: Tg.warn, icon: Icons.visibility_outlined, subtle: true)),
          SizedBox(width: Tg.s16),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TgBanner(
                icon: Icons.screenshot_monitor_outlined,
                label: 'Ekran görüntüsü ve kayıt korumalı',
                color: Tg.warn,
                sub: 'Desteklenen cihazlarda yakalama girişiminde içerik kararır.',
              ),
              const SizedBox(height: Tg.s16),

              // Gerçek dosya viewer hissi
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Tg.surface,
                    borderRadius: BorderRadius.circular(Tg.radiusLg),
                    border: Border.all(color: Tg.border),
                    boxShadow: Tg.cardShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // viewer üst bar
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: Tg.s16, vertical: 12),
                        decoration: const BoxDecoration(
                          color: Tg.surfaceAlt,
                          border: Border(bottom: BorderSide(color: Tg.border)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.picture_as_pdf_rounded, color: Tg.danger, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text('Partnership_Agreement.pdf',
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Tg.textPrimary), overflow: TextOverflow.ellipsis),
                            ),
                            TgChip(label: 'Yakalama koruması', color: Tg.ok, icon: Icons.security_rounded, subtle: true),
                          ],
                        ),
                      ),
                      // belge gövdesi
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter, end: Alignment.bottomCenter,
                              colors: [Color(0xFF131922), Color(0xFF0F141B)],
                            ),
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(Tg.s24),
                            child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.shield_rounded, color: Tg.trust, size: 16),
                                  SizedBox(width: 7),
                                  Text('Sablekeep', style: TextStyle(color: Tg.trust, fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: 0.3)),
                                ],
                              ),
                              const SizedBox(height: Tg.s24),
                              const Text('Partnership Agreement',
                                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Tg.textPrimary, height: 1.15)),
                              const SizedBox(height: 10),
                              const TgChip(label: 'Confidential', color: Tg.danger, icon: Icons.lock_rounded),
                              const SizedBox(height: Tg.s24),
                              _line(0.95), _line(0.88), _line(0.92), _line(0.6),
                              const SizedBox(height: Tg.s16),
                              _line(0.9), _line(0.7),
                              const SizedBox(height: Tg.s24),
                              const Text('DOCUMENT ID', style: TextStyle(color: Tg.textMuted, fontSize: 10, letterSpacing: 0.8)),
                              const SizedBox(height: 3),
                              Text('DOC-7F3A-2291-C40B', style: Tg.mono.copyWith(color: Tg.textSecondary, fontSize: 13, letterSpacing: 0.5)),
                            ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Tg.s12),

              // alt durum
              const TgCard(
                color: Tg.surfaceAlt,
                shadow: false,
                padding: EdgeInsets.all(Tg.s12),
                child: Row(
                  children: [
                    TgIconBox(Icons.timer_outlined, color: Tg.warn, size: 38),
                    SizedBox(width: Tg.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Görüntüleme sonrası erişim sona erecek', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Tg.textPrimary)),
                          SizedBox(height: 2),
                          Text('Kapatıldığında içerik tekrar açılamaz.', style: TextStyle(color: Tg.textMuted, fontSize: 12)),
                        ],
                      ),
                    ),
                    TgChip(label: 'Kalan: 1', color: Tg.warn),
                  ],
                ),
              ),
              const SizedBox(height: Tg.s12),
              const TgHonestyNote('Desteklenen cihazlarda engellenir veya karartılır. Fiziksel kamera, root veya jailbreak edilmiş cihazlar için %100 garanti verilmez.'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(double w) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: w,
        child: Container(
          height: 9,
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(color: Tg.textMuted.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(4)),
        ),
      );
}
