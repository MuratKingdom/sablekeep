import 'package:flutter/material.dart';
import '../dev/visual_kit.dart';

/// C) Zero-Trace chat — premium görsel ekran (Faz 6.8). Yalnız sunum.
class ZeroTraceChatVisualScreen extends StatelessWidget {
  const ZeroTraceChatVisualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const TgIconBox(Icons.meeting_room_rounded, color: Tg.trust, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Zero-Trace Room', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Tg.textPrimary), overflow: TextOverflow.ellipsis),
                  Row(
                    children: [
                      Container(width: 6, height: 6, decoration: const BoxDecoration(color: Tg.ok, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      const Expanded(child: Text('aktif • 2 katılımcı', style: TextStyle(fontSize: 11.5, color: Tg.textMuted), overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          const Center(child: TgChip(label: '29:48', color: Tg.warn, icon: Icons.timer_outlined, subtle: true)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.more_vert_rounded, color: Tg.textMuted)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(Tg.s16, Tg.s8, Tg.s16, 4),
              child: TgBanner(
                icon: Icons.verified_user_rounded,
                label: 'Verified secure session',
                color: Tg.ok,
                sub: 'Uçtan uca şifreleme aktif • ekran görüntüsü korumalı',
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Tg.s16, Tg.s12, Tg.s16, Tg.s8),
                children: const [
                  _DayDivider('Bugün'),
                  _Bubble(text: 'Merhaba, teklif detaylarını paylaşıyorum.', sender: 'Mert A.', time: '14:02', mine: false),
                  _Bubble(text: 'Tamam, güvenli bağlantı aktif.', sender: 'Sen', time: '14:03', mine: true),
                  _Bubble(text: 'Aşağıdaki belgede tüm detaylar mevcut.', sender: 'Mert A.', time: '14:03', mine: false),
                  SizedBox(height: 4),
                  _ViewOnceCard(),
                ],
              ),
            ),
            _composer(),
          ],
        ),
      ),
    );
  }

  Widget _composer() => Container(
        decoration: const BoxDecoration(
          color: Tg.bg,
          border: Border(top: BorderSide(color: Tg.border)),
        ),
        padding: const EdgeInsets.fromLTRB(Tg.s16, 10, Tg.s16, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.add_rounded, color: Tg.textMuted),
                  style: IconButton.styleFrom(backgroundColor: Tg.surfaceAlt, shape: const CircleBorder()),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: Tg.s16, vertical: 13),
                    decoration: BoxDecoration(
                      color: Tg.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Tg.border),
                    ),
                    child: const Text('Güvenli mesaj yazın…', style: TextStyle(color: Tg.textMuted, fontSize: 14.5)),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 46, height: 46,
                  decoration: const BoxDecoration(color: Tg.trust, shape: BoxShape.circle),
                  child: const Icon(Icons.lock_rounded, color: Tg.onPrimary, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const TgHonestyNote('Mesajlar yalnızca bu cihazlarda görüntülenir; desteklenen cihazlarda ekran görüntüsü engellenir veya karartılır.'),
          ],
        ),
      );
}

class _DayDivider extends StatelessWidget {
  const _DayDivider(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.only(bottom: Tg.s12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: Tg.surfaceAlt, borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: const TextStyle(color: Tg.textMuted, fontSize: 11.5)),
        ),
      );
}

class _ViewOnceCard extends StatelessWidget {
  const _ViewOnceCard();
  @override
  Widget build(BuildContext context) => const TgCard(
        color: Tg.surfaceAlt,
        shadow: false,
        padding: EdgeInsets.all(Tg.s12),
        child: Row(
          children: [
            TgIconBox(Icons.picture_as_pdf_rounded, color: Tg.danger, size: 42),
            SizedBox(width: Tg.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Teklif_Detaylari.pdf', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Tg.textPrimary)),
                  SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 12, color: Tg.textMuted),
                      SizedBox(width: 4),
                      // Metin tek esnek cocuk; Flexible olmadan Row dar
                      // kartlarda tasiyordu (Expanded icindeki Column 191px).
                      Flexible(
                        child: Text('PDF • 1.2 MB • şifreli',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Tg.textMuted, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            TgChip(label: 'Kalan 1', color: Tg.warn, icon: Icons.visibility_outlined),
          ],
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.sender, required this.time, required this.mine});
  final String text;
  final String sender;
  final String time;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
        constraints: const BoxConstraints(maxWidth: 290),
        decoration: BoxDecoration(
          color: mine ? Tg.trust.withValues(alpha: 0.20) : Tg.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 5),
            bottomRight: Radius.circular(mine ? 5 : 16),
          ),
          border: Border.all(color: mine ? Tg.trust.withValues(alpha: 0.28) : Tg.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine) ...[
              Text(sender, style: const TextStyle(color: Tg.trust, fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
            ],
            Text(text, style: const TextStyle(color: Tg.textPrimary, height: 1.35, fontSize: 14.5)),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: const TextStyle(color: Tg.textMuted, fontSize: 10.5)),
                if (mine) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all_rounded, size: 13, color: Tg.ok),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
