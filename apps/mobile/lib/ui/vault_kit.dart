import 'package:flutter/material.dart';

/// TokenGate "Swiss Vault" tasarım dili — ADAY dil, Tg'nin yerine geçmeye aday.
/// Şu an YALNIZ /visual/vault prototip ekranlarında kullanılır; üretim ekranları
/// hâlâ Tg (bkz. lib/ui/visual_kit.dart) ile çizilir. Görsel sunum katmanı;
/// crypto/transport/güvenlik çekirdeğine DOKUNMAZ.
///
/// Dil: gizli evrak. Kenar boşluğunda sınıflandırma çubuğu, mühür/damga,
/// dizgi edilmiş kripto materyali. Kağıt zemin, kırmızı sınıflandırma mürekkebi.
///
/// KIRMIZININ İKİ İŞİ VAR ve karışmamaları için ayrılırlar:
///   [Vault.brand] → sınır ÇİZER: çubuk, mühür, birincil eylem. Asla durum bildirmez.
///   [Vault.alert] → sınır UYARIR: yalnız tam-genişlik [VaultAlertSlab] zemini olarak,
///                   her zaman ikon + metinle. Asla dekoratif kullanılmaz.
/// Ayrım tonda değil; alan, parlaklık ve biçimdedir — renk körlüğünde de ayrışır.
class Vault {
  // ── Kağıt katman (lobi, kurulum, ayarlar) ──
  static const paper = Color(0xFFFAF9F7); // saf beyaz değil: katman ayrımı + göz yorgunluğu
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14100F);
  static const inkMuted = Color(0xFF5C5654); // 6.9:1 / paper
  static const inkFaint = Color(0xFF8A817D); // yalnız dekoratif işaret, metin değil
  static const rule = Color(0xFFE3DFDB);
  static const ruleStrong = Color(0xFFCFC9C3);

  // ── Sınıflandırma mürekkebi ──
  static const brand = Color(0xFF8C1420); // 8.9:1 / paper — metin olarak da okunur
  static const brandDeep = Color(0xFF5E0D16); // basılı/hover
  static const brandWash = Color(0xFFFBEEEF); // seçili satır zemini
  static const alert = Color(0xFFC4111C); // 5.8:1 / paper — YALNIZ slab zemini

  // ── Anlamsal durum ──
  static const ok = Color(0xFF1E7A4D); // 5.1:1 / paper
  static const warn = Color(0xFF8F5A0C); // 5.5:1 / paper

  // ── Kasa katman (sohbet, çağrı, view-once — ekran görüntüsü riski + OLED) ──
  static const vault = Color(0xFF14100F);
  static const vaultSurface = Color(0xFF1F1917);
  static const vaultRule = Color(0xFF322A27);
  static const vaultInk = Color(0xFFF7F3F0);
  static const vaultInkMuted = Color(0xFFA09792); // 6.6:1 / vault
  static const vaultInkFaint = Color(0xFF857C77); // 4.7:1 / vault
  static const brandOnDark = Color(0xFFC8323D); // 3.6:1 — aksan/çubuk/mühür, gövde metni değil
  static const alertOnDark = Color(0xFFFF5147); // 5.9:1 — brandOnDark'tan belirgin daha parlak
  static const okOnDark = Color(0xFF48C08A);
  static const warnOnDark = Color(0xFFD69B3F);

  // ── Ölçek ──
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s48 = 48.0;

  /// Kenar boşluğu: sınıflandırma çubuğunun yaşadığı yer. Tüm içerik bu eksene hizalanır.
  static const gutter = 20.0;
  static const barWidth = 3.0;

  /// Kesilmiş kart kenarı — kağıt, gazete değil. Yumuşak değil, ama sıfır da değil.
  static const radius = 2.0;

  // ── Tipografi ──
  // Display/başlık: IBM Plex Sans Condensed — damgalanmış evrak otoritesi.
  // Gövde: IBM Plex Sans (variable) — condensed gövde metni Türkçede okunurluğu düşürür.
  // Veri: IBM Plex Mono — token, safety number, geri sayım: kripto materyali DİZGİDİR.
  static const _condensed = 'PlexCondensed';
  static const _sans = 'PlexSans';
  static const _mono = 'PlexMono';

  /// Variable font ekseni: pubspec tek dosya kaydeder, ağırlık [FontVariation] ile gelir.
  static TextStyle sans(double size, {double weight = 400, Color color = ink, double height = 1.5, double tracking = 0}) => TextStyle(
        fontFamily: _sans,
        fontVariations: [FontVariation('wght', weight)],
        fontSize: size,
        height: height,
        letterSpacing: tracking,
        color: color,
      );

  static TextStyle display(double size, {Color color = ink, FontWeight weight = FontWeight.w700}) => TextStyle(
        fontFamily: _condensed,
        fontSize: size,
        fontWeight: weight,
        height: 0.98,
        letterSpacing: size * -0.022,
        color: color,
      );

  static TextStyle data(double size, {Color color = ink, FontWeight weight = FontWeight.w400, double tracking = 0}) => TextStyle(
        fontFamily: _mono,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: tracking,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle body({Color color = inkMuted}) => sans(15, color: color);
  static TextStyle bodySm({Color color = inkMuted}) => sans(13.5, color: color, height: 1.45);
  static TextStyle caption({Color color = inkFaint}) => sans(12, color: color, height: 1.45);

  static ThemeData paperTheme() => _theme(base: ThemeData.light(useMaterial3: true), bg: paper, fg: ink, accent: brand);
  static ThemeData vaultTheme() => _theme(base: ThemeData.dark(useMaterial3: true), bg: vault, fg: vaultInk, accent: brandOnDark);

  static ThemeData _theme({required ThemeData base, required Color bg, required Color fg, required Color accent}) {
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: base.colorScheme.copyWith(primary: accent, onPrimary: Colors.white, error: alert),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: _condensed, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: 0.2, color: fg),
        iconTheme: IconThemeData(color: fg),
      ),
    );
  }
}

/// İMZA ÖĞESİ — sınıflandırma çubuğu.
/// Kenar boşluğuna 3px kırmızı bar çizer. Dekorasyon DEĞİL: E2EE sınırının kendisi.
/// Çubuk nerede biterse sınır orada biter — bu yüzden yalnız gerçekten uçtan uca
/// şifreli içeriği saran yüzeylerde kullanılır.
class VaultBounded extends StatelessWidget {
  const VaultBounded({super.key, required this.child, this.dark = false, this.padding});
  final Widget child;
  final bool dark;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    // Çubuk kenarlık olarak çizilir, Row+stretch olarak değil: kenarlık çocuğun
    // yüksekliğini kendiliğinden takip eder, böylece hem sınırlı (Expanded içinde
    // ListView) hem sınırsız (ListView'ın çocuğu) bağlamda çalışır ve
    // IntrinsicHeight maliyeti doğmaz.
    return Container(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: dark ? Vault.brandOnDark : Vault.brand, width: Vault.barWidth)),
      ),
      padding: padding ?? const EdgeInsets.only(left: Vault.s16),
      child: child,
    );
  }
}

/// Bölüm işareti — mono, çünkü bir dosya başlığı gibi okunmalı.
class VaultEyebrow extends StatelessWidget {
  const VaultEyebrow(this.text, {super.key, this.dark = false, this.color});
  final String text;
  final bool dark;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Vault.data(11, weight: FontWeight.w500, tracking: 1.6, color: color ?? (dark ? Vault.vaultInkFaint : Vault.inkMuted)),
    );
  }
}

/// Mühür — doğrulama/süre durumu bir rozet değil, kağıda basılmış bir damgadır.
/// Hafif eğik: elle basılmış izlenimi. Dolu hâli sertifikadır, boş hâli iddiadır.
class VaultStamp extends StatelessWidget {
  const VaultStamp({super.key, required this.label, required this.color, this.filled = false, this.icon});
  final String label;
  final Color color;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.035,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? color : Colors.transparent,
          border: Border.all(color: color, width: 1.6),
          borderRadius: BorderRadius.circular(Vault.radius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 13, color: filled ? Colors.white : color), const SizedBox(width: 5)],
            Text(
              label.toUpperCase(),
              style: Vault.data(10.5, weight: FontWeight.w600, tracking: 1.4, color: filled ? Colors.white : color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uyarı slabı — tam genişlik, ters kontrast, taralı kenar.
/// Birincil butondan ayrılması RENKLE DEĞİL biçimle olur: buton içeri gömülü ve
/// ortalanmıştır; slab kenardan kenara taşar, tara taşır, ikon+metin ile solda başlar.
class VaultAlertSlab extends StatelessWidget {
  const VaultAlertSlab({super.key, required this.title, required this.body, this.icon = Icons.report_gmailerrorred_rounded, this.action, this.onAction});
  final String title;
  final String body;
  final IconData icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Vault.alert,
      // Tara metnin yüksekliğine uymalı; slab küçük olduğu için IntrinsicHeight ucuz.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Hatch(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Vault.s12, 13, Vault.s16, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 17, color: Colors.white),
                        const SizedBox(width: 7),
                        Expanded(child: Text(title, style: Vault.sans(14.5, weight: 600, color: Colors.white, height: 1.2))),
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Gövde başlık METNİYLE hizalanır (ikon 17 + boşluk 7 = 24):
                    // ikonun altına kaçan gövde iki ayrı sütun gibi okunuyordu.
                    Padding(
                      padding: const EdgeInsets.only(left: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(body, style: Vault.sans(13, color: const Color(0xFFF6D8D9), height: 1.45)),
                          if (action != null) ...[
                            const SizedBox(height: 10),
                            _SlabAction(label: action!, onPressed: onAction),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slabın taralı kenarı — damga mürekkebinin kağıda taştığı yer.
class _Hatch extends StatelessWidget {
  const _Hatch();

  @override
  Widget build(BuildContext context) => SizedBox(width: 10, child: CustomPaint(painter: _HatchPainter()));
}

class _HatchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..strokeWidth = 1.4;
    for (double y = -size.width; y < size.height + size.width; y += 6) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - size.width), paint);
    }
  }

  @override
  bool shouldRepaint(_HatchPainter oldDelegate) => false;
}

class _SlabAction extends StatelessWidget {
  const _SlabAction({required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed ?? () {},
        borderRadius: BorderRadius.circular(Vault.radius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.4), borderRadius: BorderRadius.circular(Vault.radius)),
          child: Text(label, style: Vault.data(11.5, weight: FontWeight.w600, tracking: 0.8, color: Colors.white)),
        ),
      ),
    );
  }
}

/// Birincil eylem — dolu sınıflandırma kırmızısı, içeri gömülü, ortalanmış.
/// Slabla karışmaması için: radius, iç boşluk, ortalama ve sabit yükseklik.
class VaultPrimaryAction extends StatelessWidget {
  const VaultPrimaryAction({super.key, required this.label, this.icon, this.onPressed, this.dark = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? Vault.brandOnDark : Vault.brand;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          disabledBackgroundColor: dark ? Vault.vaultRule : Vault.rule,
          disabledForegroundColor: dark ? Vault.vaultInkFaint : Vault.inkFaint,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Vault.radius)),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: Vault.sans(15, weight: 600, color: Colors.white, height: 1)),
            if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 18)],
          ],
        ),
      ),
    );
  }
}

/// İkincil eylem — metin, çizgi altı yok, sol eksende.
class VaultSecondaryAction extends StatelessWidget {
  const VaultSecondaryAction({super.key, required this.label, this.onPressed, this.dark = false});
  final String label;
  final VoidCallback? onPressed;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
        foregroundColor: dark ? Vault.vaultInk : Vault.ink,
      ),
      onPressed: onPressed ?? () {},
      child: Text(label, style: Vault.sans(14.5, weight: 500, color: dark ? Vault.vaultInk : Vault.ink, height: 1)),
    );
  }
}

/// Dürüstlük çizgisi — gerçek güvenlik sınırı. "%100" / "hiçbir iz kalmaz" İDDİASI YOK.
/// Tg'deki karşılığıyla aynı sözleşme; yalnız dizgisi değişti.
class VaultHonesty extends StatelessWidget {
  const VaultHonesty(this.text, {super.key, this.dark = false});
  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = dark ? Vault.vaultInkFaint : Vault.inkMuted;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 13, color: c),
        const SizedBox(width: 7),
        Expanded(child: Text(text, style: Vault.sans(12, color: c, height: 1.45))),
      ],
    );
  }
}

/// Hairline ayırıcı — kart gölgesi yerine. Kağıtta gölge yoktur; kural vardır.
class VaultRule extends StatelessWidget {
  const VaultRule({super.key, this.dark = false, this.strong = false});
  final bool dark;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        color: dark ? Vault.vaultRule : (strong ? Vault.ruleStrong : Vault.rule),
      );
}
