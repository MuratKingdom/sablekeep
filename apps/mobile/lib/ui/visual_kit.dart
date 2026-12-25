import 'package:flutter/material.dart';

/// TokenGate "Swiss Vault" tasarım dili (kırmızı + beyaz).
///
/// İki katmanlı sistem:
///  - KAĞIT (light chrome): ana ekran, oda/lobi/katıl, güvenlik-numarası, wipe,
///    hata. Açık editöryel "gizli-evrak" dili. Zemin [Tg.paper].
///  - KASA (dark, hassas): sohbet, çağrı, view-once, kimlik-değişti. Bilinçli
///    koyu grafit (ekran görüntüsü riski + "korunan alandasın" sinyali).
///
/// Kırmızının İKİ AYRI işi vardır ve TON'la değil ALAN+BİÇİM'le ayrışır:
///  - [Tg.brand] (#8C1420) SINIRI ÇİZER: sınıflandırma çubuğu, mühür, birincil
///    eylem butonu. ASLA durum/uyarı bildirmez. İçeri gömülü/ortalanmış.
///  - [Tg.alert] (#C4111C) SINIRI UYARIR: yalnız tam-genişlik [TgAlertSlab]
///    zemini, daima ikon+metinle, kenardan kenara. ASLA dekoratif/buton değil.
///
/// "verified/OK/temizlendi" → [Tg.ok] (kağıt) / [Tg.okOnVault] (kasa)
/// yeşili. Kırmızı "tehlike" okunduğu için doğrulanmış durumda bordo KULLANILMAZ.
/// "unverified/bekliyor" için [Tg.gold] (kırmızı-olmayan uyarı) kullanılır.
///
/// Bu dosya yalnız görsel sunum içindir; crypto/transport/güvenlik çekirdeğine
/// DOKUNMAZ.
class Tg {
  // ══════════════════════════════════════════════════════════════════
  // PALET — Swiss Vault (KESİN hex)
  // ══════════════════════════════════════════════════════════════════

  // ── KAĞIT (light chrome) ──
  static const paper = Color(0xFFFAF9F7);
  static const paperAlt = Color(0xFFF1EEE9);
  static const hairline = Color(0xFFE0DAD1);
  static const ink = Color(0xFF1A1714);
  static const inkMuted = Color(0xFF57504A);
  static const inkFaint = Color(0xFF6B635B);

  // ── KASA (dark, hassas) ──
  static const vaultBg = Color(0xFF14110F);
  static const vaultSurface = Color(0xFF211C18);
  static const vaultSurfaceAlt = Color(0xFF26221E);
  static const vaultBorder = Color(0xFF37302A);
  static const vaultInk = Color(0xFFF1ECE4);
  static const vaultInkMuted = Color(0xFFB8AEA4);

  // ── KIRMIZI — iki ayrı iş ──
  /// Sınırı ÇİZER (çubuk, mühür, birincil eylem). ASLA durum bildirmez.
  static const brand = Color(0xFF8C1420);

  /// Marka kırmızısı üstündeki okunur metin/ikon (kağıt beyazı).
  static const onBrand = Color(0xFFFAF9F7);

  /// Birincil butonun basılı (pressed) tonu.
  static const brandInk = Color(0xFF6E0F19);

  /// Sınırı UYARIR — YALNIZ [TgAlertSlab] zemini. ASLA dekoratif/buton.
  static const alert = Color(0xFFC4111C);

  /// [alert]'in kasa (koyu) zeminde okunur karşılığı — 5.9:1 / vault
  /// (vault_kit.dart `Vault.alertOnDark`). Yalnız uyarı metni/ikonu.
  static const alertOnVault = Color(0xFFFF5147);

  // ── KIRMIZI OLMAYAN uyarı/bekleme (unverified/bekliyor) ──
  static const gold = Color(0xFF9A7B3F); // kağıtta
  static const goldVault = Color(0xFFC79A55); // kasada

  /// [gold]'un kağıtta METİN olarak okunur tonu — 5.5:1 / paper
  /// (vault_kit.dart `Vault.warn`). [gold] ikon/çerçeve içindir.
  static const goldInk = Color(0xFF8F5A0C);

  // ── BAŞARI / DOĞRULANDI (vault_kit.dart `Vault.ok` / `Vault.okOnDark`) ──
  /// Kağıtta doğrulandı/temizlendi rengi — 5.1:1 / paper (metin olarak okunur).
  static const ok = Color(0xFF1E7A4D);

  /// [ok] için açık zemin (rozet/banner dolgusu).
  static const okWash = Color(0xFFE8F3EC);

  /// Kasada (koyu) doğrulandı rengi — vault zemininde okunur.
  static const okOnVault = Color(0xFF48C08A);

  // ══════════════════════════════════════════════════════════════════
  // GERİYE-UYUM token'ları (henüz taşınmamış/dev dosyalar derlensin diye).
  // KASA (dark) değerlerine eşlenir; anlamsal kırmızılar Swiss Vault'a map'lenir.
  // Yeni kod bunları KULLANMAZ — paper*/vault*/brand/alert/gold tercih edilir.
  // ══════════════════════════════════════════════════════════════════
  static const bg = vaultBg;
  static const surface = vaultSurface;
  static const surfaceAlt = vaultSurfaceAlt;
  static const elevated = Color(0xFF2E2924);
  static const border = vaultBorder;
  static const borderStrong = Color(0xFF473E37);
  static const textPrimary = vaultInk;
  static const textSecondary = vaultInkMuted;
  static const textMuted = Color(0xFF8A7F74);
  static const onPrimary = onBrand;
  static const onAccent = onBrand;
  static const trust = brand; // eski "güven mavisi" → marka bordosu
  static const trustDim = Color(0xFF3A211F); // brand-tint koyu zemin
  static const warn = goldVault; // bekleme/uyarı → altın (kasada)
  static const danger = alert; // tehlike → alert kırmızısı

  // ══════════════════════════════════════════════════════════════════
  // SPACING & RADIUS (mevcut değerler korunur)
  // ══════════════════════════════════════════════════════════════════
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;

  static const radius = 16.0;
  static const radiusLg = 22.0;

  // ══════════════════════════════════════════════════════════════════
  // GÖLGELER — kağıt için yumuşak nötr, kasa için koyu derinlik
  // ══════════════════════════════════════════════════════════════════
  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
        BoxShadow(
          color: Color(0x0A000000),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];

  static List<BoxShadow> get vaultShadow => const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
        BoxShadow(
          color: Color(0x1A000000),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];

  // ══════════════════════════════════════════════════════════════════
  // TİPOGRAFİ — IBM Plex superfamily (pubspec'te BUNDLE edilir; aile adları
  // pubspec `fonts:` girdileriyle BİREBİR eşleşmeli, yoksa sistem fallback'ine düşer).
  // Renk parametresini çağıran belirler (varsayılan kağıt mürekkebi); dark
  // yüzeyler .copyWith(color: Tg.vaultInk) ile üzerine yazar.
  // ══════════════════════════════════════════════════════════════════
  static const fontDisplay = 'PlexCondensed';
  static const fontBody = 'PlexSans';
  static const fontMono = 'PlexMono';

  static const display = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    height: 1.08,
    letterSpacing: -0.5,
    color: ink,
  );

  static const title = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
    color: ink,
  );

  static const body = TextStyle(
    fontFamily: fontBody,
    fontSize: 14.5,
    height: 1.45,
    color: inkMuted,
  );

  static const caption = TextStyle(
    fontFamily: fontBody,
    fontSize: 12.5,
    height: 1.4,
    color: inkFaint,
  );

  static const label = TextStyle(
    fontFamily: fontBody,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
    color: inkFaint,
  );

  /// Kripto materyali (token / güvenlik numarası / geri sayım). Mono bundle
  /// edilmemişse hizalama bozulmasın diye DAİMA 'monospace' fallback.
  static const mono = TextStyle(
    fontFamily: fontMono,
    fontFamilyFallback: ['monospace'],
    fontFeatures: [FontFeature.tabularFigures()],
    color: ink,
  );

  // ══════════════════════════════════════════════════════════════════
  // TEMALAR — theme() LIGHT/KAĞIT (app.dart bunu kullanır), vaultTheme() KASA
  // ══════════════════════════════════════════════════════════════════
  static ThemeData theme() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: paper,
      colorScheme: base.colorScheme.copyWith(
        surface: paper,
        primary: brand,
        onPrimary: onBrand,
        secondary: brand,
        onSecondary: onBrand,
        error: alert,
        onError: onBrand,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: fontDisplay,
          letterSpacing: 0.1,
        ),
        iconTheme: IconThemeData(color: ink),
      ),
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    );
  }

  static ThemeData vaultTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: vaultBg,
      colorScheme: base.colorScheme.copyWith(
        surface: vaultSurface,
        primary: brand,
        onPrimary: onBrand,
        secondary: brand,
        onSecondary: onBrand,
        error: alert,
        onError: onBrand,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: vaultBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: vaultInk,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: fontDisplay,
          letterSpacing: 0.1,
        ),
        iconTheme: IconThemeData(color: vaultInkMuted),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: vaultInk,
        displayColor: vaultInk,
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// KATMAN İSKELETLERİ — PaperScaffold (light) / VaultScaffold (dark)
// ════════════════════════════════════════════════════════════════════

/// KAĞIT katmanı iskeleti: açık zemin + editöryel başlık çubuğu.
class PaperScaffold extends StatelessWidget {
  const PaperScaffold({
    super.key,
    required this.title,
    required this.child,
    this.leading,
    this.actions,
  });

  final String title;
  final Widget child;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.paper,
      appBar: AppBar(
        backgroundColor: Tg.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: leading,
        actions: actions,
        iconTheme: const IconThemeData(color: Tg.ink),
        title: Text(
          title,
          style: const TextStyle(
            color: Tg.ink,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFamily: Tg.fontDisplay,
            letterSpacing: 0.1,
          ),
        ),
      ),
      body: SafeArea(child: child),
    );
  }
}

/// KASA katmanı iskeleti: koyu grafit zemin + hassas-alan başlık çubuğu.
class VaultScaffold extends StatelessWidget {
  const VaultScaffold({
    super.key,
    required this.title,
    required this.child,
    this.leading,
    this.actions,
  });

  final String title;
  final Widget child;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Tg.vaultBg,
      appBar: AppBar(
        backgroundColor: Tg.vaultBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: leading,
        actions: actions,
        iconTheme: const IconThemeData(color: Tg.vaultInkMuted),
        title: Text(
          title,
          style: const TextStyle(
            color: Tg.vaultInk,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFamily: Tg.fontDisplay,
            letterSpacing: 0.1,
          ),
        ),
      ),
      body: SafeArea(child: child),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// KARTLAR — TgCard (genel), PaperCard / VaultCard (katman-özel)
// ════════════════════════════════════════════════════════════════════

/// Genel kart: yumuşak köşe, ince kenar, hafif derinlik. Varsayılan KAĞIT
/// yüzeyi; [color]/[borderColor] ile her iki katmanda kullanılabilir.
class TgCard extends StatelessWidget {
  const TgCard({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(Tg.s16),
      decoration: BoxDecoration(
        color: color ?? Tg.paper,
        borderRadius: BorderRadius.circular(Tg.radius),
        border: Border.all(color: borderColor ?? Tg.hairline),
        boxShadow: shadow ? Tg.cardShadow : null,
      ),
      child: child,
    );
  }
}

/// KAĞIT kart — açık zemin, hairline kenar, yumuşak nötr gölge.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return TgCard(
      padding: padding,
      color: color ?? Tg.paper,
      borderColor: borderColor ?? Tg.hairline,
      shadow: shadow,
      child: child,
    );
  }
}

/// KASA kart — koyu grafit yüzey, kasa kenarı, koyu gölge.
class VaultCard extends StatelessWidget {
  const VaultCard({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(Tg.s16),
      decoration: BoxDecoration(
        color: color ?? Tg.vaultSurface,
        borderRadius: BorderRadius.circular(Tg.radius),
        border: Border.all(color: borderColor ?? Tg.vaultBorder),
        boxShadow: shadow ? Tg.vaultShadow : null,
      ),
      child: child,
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// İMZA ÖĞELERİ — sınıflandırma çubuğu, uyarı bandı, mühür
// ════════════════════════════════════════════════════════════════════

/// İMZA: sol kenarda 3px "sınıflandırma çubuğu" = E2EE sınırı. YALNIZCA
/// gerçekten uçtan uca şifreli içeriği saran yüzeyde kullanılır. Sohbette TEK
/// çubuk BÜTÜN dökümü sarar (her baloncuğa ayrı çubuk = gürültü, YAPMA).
///
/// Çubuk [Border.left] ile çizilir — Row+stretch KULLANILMAZ (ListView içinde
/// sınırsız yükseklik alıp patlar; kanıtlı hata).
class TgClassificationBar extends StatelessWidget {
  const TgClassificationBar({super.key, required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Tg.brand;
    return Container(
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.04),
        border: Border(left: BorderSide(color: c, width: 3)),
      ),
      padding: const EdgeInsets.only(left: Tg.s12),
      child: child,
    );
  }
}

/// UYARI BANDI: tam-genişlik [Tg.alert] zeminli, üst+alt kesikli beyaz-şeffaf
/// kenarlı, solda ikonla başlayan bant. Kenardan kenara (yatay margin YOK).
/// Kırmızının "uyarı" işi yalnız buradadır.
class TgAlertSlab extends StatelessWidget {
  const TgAlertSlab({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
  });

  final IconData icon;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Tg.alert,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _DashedRule(),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Tg.s16,
              vertical: Tg.s12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: Tg.onBrand, size: 20),
                const SizedBox(width: Tg.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Tg.onBrand,
                          fontFamily: Tg.fontDisplay,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      if (detail != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            detail!,
                            style: const TextStyle(
                              color: Color(0xF2FAF9F7),
                              fontFamily: Tg.fontBody,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const _DashedRule(),
        ],
      ),
    );
  }
}

/// Uyarı bandının üst/alt kesikli kenarını çizen yatay çizgi (2px).
class _DashedRule extends StatelessWidget {
  const _DashedRule();

  static const color = Color(0x66FAF9F7);

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 2,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter(color)),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  static const _dash = 6.0;
  static const _gap = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset(x + _dash, y), paint);
      x += _dash + _gap;
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Döndürülmüş "mühür" — brand kenarlık+metin, hafif eğim (mürekkep hissi).
/// Wipe ekranı ve "verified" (yeşil YOK → bordo mühür) için.
class TgStamp extends StatelessWidget {
  const TgStamp({
    super.key,
    required this.label,
    this.color,
    this.angle = -0.12,
  });

  final String label;
  final Color? color;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Tg.brand;
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Tg.s12, vertical: 6),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: c, width: 2),
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: c,
            fontFamily: Tg.fontDisplay,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// KÜÇÜK BİLEŞENLER — ikon kutusu, bant, dürüstlük notu, çip, bölüm etiketi
// ════════════════════════════════════════════════════════════════════

/// Tutarlı kare ikon kutusu (anlamsal tint). Varsayılan marka bordosu.
class TgIconBox extends StatelessWidget {
  const TgIconBox(this.icon, {super.key, this.color = Tg.brand, this.size = 40});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// Kompakt anlamsal durum bandı (çubuk/mühür DEĞİL — düşük vurgulu bilgi).
class TgBanner extends StatelessWidget {
  const TgBanner({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.sub,
    this.labelColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String? sub;

  /// Etiket metni rengi (varsayılan [color]). [color] metin olarak yetersiz
  /// kontrast veriyorsa (ör. [Tg.gold]) okunur tonu buradan verilir.
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Tg.s12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: labelColor ?? color,
                    fontFamily: Tg.fontBody,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                if (sub != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      sub!,
                      style: const TextStyle(
                        color: Tg.inkFaint,
                        fontFamily: Tg.fontBody,
                        fontSize: 12,
                        height: 1.35,
                      ),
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

/// Dürüstlük çizgisi — gerçek güvenlik sınırı. "%100 / iz kalmaz" İDDİASI YOK.
class TgHonestyNote extends StatelessWidget {
  const TgHonestyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, size: 13, color: Tg.inkFaint),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Tg.inkFaint,
              fontFamily: Tg.fontBody,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

/// Küçük, rafine durum çipi.
class TgChip extends StatelessWidget {
  const TgChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.subtle = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: subtle ? 0.08 : 0.13),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontFamily: Tg.fontBody,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bölüm etiketi (section title) — tutarlı küçük büyük-harf başlık.
class TgSectionLabel extends StatelessWidget {
  const TgSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(), style: Tg.label);
  }
}

// ════════════════════════════════════════════════════════════════════
// BUTONLAR — birincil (brand dolu), ikincil (hairline), tehlike (alert kenar)
// ════════════════════════════════════════════════════════════════════

/// Birincil eylem — dolu marka bordosu, okunur beyaz metin. Kırmızının
/// "sınırı çizen" işi: içeri gömülü/ortalanmış.
class TgPrimaryButton extends StatelessWidget {
  const TgPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.color = Tg.brand,
    this.onPressed,
    this.enabled = true,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onPressed;

  /// false → buton pasif görünür ve basılamaz (ör. onay kutusu işaretlenmeden "Devam").
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final fg = enabled ? Tg.onBrand : Tg.inkMuted;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Tg.onBrand,
          disabledBackgroundColor: Tg.hairline,
          disabledForegroundColor: Tg.inkMuted,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: Tg.fontBody,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: enabled ? (onPressed ?? () {}) : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// İkincil eylem — hairline çerçeve, mürekkep metin, dolgusuz. Katman rengi
/// [color]/[foreground] ile kasada override edilebilir.
class TgSecondaryButton extends StatelessWidget {
  const TgSecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.foreground = Tg.ink,
    this.borderColor = Tg.hairline,
    this.onPressed,
  });

  final String label;
  final IconData? icon;
  final Color foreground;
  final Color borderColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(color: borderColor),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: Tg.fontBody,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        onPressed: onPressed ?? () {},
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 8),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// Tehlike eylemi (wipe/sil vb.) — [Tg.alert] kenarlık+metin, dolgusuz.
/// NOT: alert dolu ZEMİN yalnız [TgAlertSlab] hakkıdır; buton çerçevede kalır.
class TgDangerButton extends StatelessWidget {
  const TgDangerButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: Tg.alert,
          side: const BorderSide(color: Tg.alert),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: Tg.fontBody,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        onPressed: onPressed ?? () {},
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Tg.alert),
              const SizedBox(width: 8),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}
