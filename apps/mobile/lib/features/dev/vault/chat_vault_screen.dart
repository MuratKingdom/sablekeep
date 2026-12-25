import 'package:flutter/material.dart';
import '../../../ui/vault_kit.dart';

/// "Swiss Vault" prototipi — Zero-Trace sohbet (kasa katman).
/// Yalnız görsel: gerçek mesaj göndermez, oturum açmaz.
///
/// Karar: sohbet KOYU. Ekran görüntüsü/omuz üstü okuma riski taşıyan tek yüzey burası,
/// ve odaya girmek bir ortam değişimi olarak hissedilmeli — "mühürlü alana girdin".
///
/// Karar: mesajlar konuşma balonu değil, DÖKÜM. Ürün zaten yok edilecek bir tutanak
/// üretiyor; dizgi bunu söylemeli. Tek bir sınıflandırma çubuğu bütün sütunu sarar —
/// her mesaja ayrı çubuk koymak imzayı gürültüye çevirirdi.
class ChatVaultScreen extends StatelessWidget {
  const ChatVaultScreen({super.key});

  static const _transcript = <_Entry>[
    _Entry(sender: 'DENIZ', mine: false, text: 'Token elime geçti, girdim. Güvenlik numarasını karşılaştıralım mı?', time: '14:02'),
    _Entry(sender: 'SEN', mine: true, text: 'Evet. Ekranı okuyorum, sen de kendininkini aç.', time: '14:02'),
    _Entry(sender: 'DENIZ', mine: false, text: 'Tuttu. Aynı 60 hane.', time: '14:03'),
    _Entry(sender: 'SEN', mine: true, text: 'Tamam. Belgeyi tek görüntülük gönderiyorum.', time: '14:05'),
    _Entry(sender: 'SEN', mine: true, media: true, text: 'sozlesme-taslak.jpg', time: '14:05'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Vault.vault,
      appBar: AppBar(
        titleSpacing: Vault.gutter,
        title: const Row(
          children: [
            Text('Deniz'),
            SizedBox(width: Vault.s8),
            VaultStamp(label: 'doğrulandı', color: Vault.okOnDark, icon: Icons.check_rounded),
          ],
        ),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.videocam_outlined), tooltip: 'Görüntülü ara'),
          const SizedBox(width: Vault.s4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const _Countdown(remaining: '58:12', fraction: 0.97),
            const VaultRule(dark: true),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Vault.gutter, Vault.s24, Vault.gutter, Vault.s16),
                // İMZA: tek çubuk bütün dökümü sarar. Çubuk nerede biterse E2EE sınırı orada biter.
                child: VaultBounded(
                  dark: true,
                  child: ListView.separated(
                    itemCount: _transcript.length,
                    separatorBuilder: (_, __) => const SizedBox(height: Vault.s24),
                    itemBuilder: (_, i) => _TranscriptEntry(entry: _transcript[i]),
                  ),
                ),
              ),
            ),
            const _Composer(),
          ],
        ),
      ),
    );
  }
}

class _Entry {
  const _Entry({required this.sender, required this.mine, required this.text, required this.time, this.media = false});
  final String sender;
  final bool mine;
  final String text;
  final String time;
  final bool media;
}

/// Geri sayım — kripto/zaman materyali dizgidir: mono, tabular, sabit genişlik.
/// İnce kural odanın ömrünü çizer; animasyon yok, sadece durur ve doğruyu söyler.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.remaining, required this.fraction});
  final String remaining;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Vault.gutter, Vault.s4, Vault.gutter, Vault.s12),
          child: Row(
            children: [
              const VaultEyebrow('oda kapanmasına', dark: true),
              const Spacer(),
              Text(remaining, style: Vault.data(14, weight: FontWeight.w600, color: Vault.vaultInk, tracking: 0.5)),
            ],
          ),
        ),
        SizedBox(
          height: 2,
          child: Row(
            children: [
              Expanded(flex: (fraction * 1000).round(), child: Container(color: Vault.brandOnDark)),
              Expanded(flex: ((1 - fraction) * 1000).round(), child: Container(color: Vault.vaultRule)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TranscriptEntry extends StatelessWidget {
  const _TranscriptEntry({required this.entry});
  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            VaultEyebrow(entry.sender, dark: true, color: entry.mine ? Vault.vaultInkMuted : Vault.brandOnDark),
            const SizedBox(width: Vault.s8),
            Text(entry.time, style: Vault.data(11, color: Vault.vaultInkFaint)),
          ],
        ),
        const SizedBox(height: 6),
        if (entry.media) _ViewOnceRow(name: entry.text) else Text(entry.text, style: Vault.sans(15.5, color: Vault.vaultInk, height: 1.5)),
      ],
    );
  }
}

/// View-once medya — açılmamış bir zarf. İçeriğin önizlemesi YOK; olsaydı
/// "tek görüntülük" sözü daha açılmadan bozulurdu.
class _ViewOnceRow extends StatelessWidget {
  const _ViewOnceRow({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Vault.vaultSurface,
      borderRadius: BorderRadius.circular(Vault.radius),
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(Vault.radius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Vault.s12, vertical: Vault.s12),
          decoration: BoxDecoration(
            border: Border.all(color: Vault.vaultRule),
            borderRadius: BorderRadius.circular(Vault.radius),
          ),
          child: Row(
            children: [
              const Icon(Icons.mail_outline_rounded, size: 18, color: Vault.brandOnDark),
              const SizedBox(width: Vault.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Vault.data(13, color: Vault.vaultInk)),
                    const SizedBox(height: 3),
                    // Damga yok: "tek görüntülük" mührü bu satırla aynı şeyi söylerdi
                    // ve dosya adını sardırıyordu. Bir aksesuar çıkarıldı.
                    Text('Bir kez açılır, sonra silinir', style: Vault.sans(12, color: Vault.vaultInkFaint, height: 1.3)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 18, color: Vault.vaultInkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Vault.vault,
        border: Border(top: BorderSide(color: Vault.vaultRule)),
      ),
      padding: const EdgeInsets.fromLTRB(Vault.gutter, Vault.s12, Vault.s12, Vault.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 22, color: Vault.vaultInkMuted),
            tooltip: 'Tek görüntülük medya gönder',
          ),
          Expanded(
            child: TextField(
              style: Vault.sans(15.5, color: Vault.vaultInk, height: 1.4),
              cursorColor: Vault.brandOnDark,
              maxLines: 4,
              minLines: 1,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Mesaj yaz',
                hintStyle: Vault.sans(15.5, color: Vault.vaultInkFaint, height: 1.4),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: Vault.s8),
          _SendButton(onPressed: () {}),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Gönder',
      child: Material(
        color: Vault.brandOnDark,
        borderRadius: BorderRadius.circular(Vault.radius),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(Vault.radius),
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.arrow_upward_rounded, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
