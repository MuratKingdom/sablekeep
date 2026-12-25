import 'package:flutter/material.dart';
import '../../ui/vault_kit.dart';
import '../chat/zero_trace_chat_visual_screen.dart';
import '../media/view_once_media_visual_screen.dart';
import '../rooms/join_room_visual_screen.dart';
import '../rooms/waiting_lobby_visual_screen.dart';
import '../security/safety_number_visual_screen.dart';
import 'vault/chat_vault_screen.dart';
import 'vault/create_room_vault_screen.dart';
import 'vault/safety_number_vault_screen.dart';
import 'visual_kit.dart';

/// Görsel ekran galerisi (Faz 6.7 → 6.8 dashboard polish) — YALNIZ debug/dev.
/// Route adları: /visual/join, /visual/waiting, /visual/chat, /visual/safety, /visual/view-once.
class VisualGalleryEntry {
  final String route;
  final String title;
  final String subtitle;
  final String stateLabel; // ekrana yansıyan güvenlik durumu
  final Color stateColor;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;
  const VisualGalleryEntry({
    required this.route,
    required this.title,
    required this.subtitle,
    required this.stateLabel,
    required this.stateColor,
    required this.icon,
    required this.color,
    required this.builder,
  });
}

const List<VisualGalleryEntry> visualGalleryEntries = [
  VisualGalleryEntry(
    route: '/visual/join',
    title: 'Token ile odaya katıl',
    subtitle: 'Token girişi + API-first doğrulama',
    stateLabel: 'token API-first',
    stateColor: Tg.trust,
    icon: Icons.vpn_key_rounded,
    color: Tg.trust,
    builder: _join,
  ),
  VisualGalleryEntry(
    route: '/visual/waiting',
    title: 'Bekleme lobisi',
    subtitle: 'Owner approval + stepper',
    stateLabel: 'onay bekleniyor',
    stateColor: Tg.warn,
    icon: Icons.hourglass_top_rounded,
    color: Tg.warn,
    builder: _waiting,
  ),
  VisualGalleryEntry(
    route: '/visual/chat',
    title: 'Zero-Trace chat',
    subtitle: 'E2EE oturum + view-once medya',
    stateLabel: 'verified session',
    stateColor: Tg.ok,
    icon: Icons.chat_bubble_outline_rounded,
    color: Tg.ok,
    builder: _chat,
  ),
  VisualGalleryEntry(
    route: '/visual/safety',
    title: 'Güvenlik doğrulaması',
    subtitle: '60 haneli safety number + QR',
    stateLabel: 'unverified',
    stateColor: Tg.warn,
    icon: Icons.verified_user_rounded,
    color: Tg.trust,
    builder: _safety,
  ),
  VisualGalleryEntry(
    route: '/visual/view-once',
    title: 'View Once Media',
    subtitle: 'Tek görüntüleme + capture guard',
    stateLabel: 'capture guard',
    stateColor: Tg.danger,
    icon: Icons.visibility_off_rounded,
    color: Tg.danger,
    builder: _viewOnce,
  ),
];

/// "Swiss Vault" — Tg'nin yerine geçmeye ADAY tasarım dili (bkz. lib/ui/vault_kit.dart).
/// Ayrı listede tutulur: üretim ekranları hâlâ Tg ile çizilir, bunlar yalnız önizleme.
class VaultGalleryEntry {
  final String route;
  final String title;
  final String subtitle;
  final bool dark; // kağıt katman mı, kasa katman mı
  final WidgetBuilder builder;
  const VaultGalleryEntry({
    required this.route,
    required this.title,
    required this.subtitle,
    required this.dark,
    required this.builder,
  });
}

const List<VaultGalleryEntry> vaultGalleryEntries = [
  VaultGalleryEntry(
    route: '/visual/vault/create',
    title: 'Oda oluştur',
    subtitle: 'Kağıt katman — süre hero, kapasite, mühürle',
    dark: false,
    builder: _vaultCreate,
  ),
  VaultGalleryEntry(
    route: '/visual/vault/chat',
    title: 'Zero-Trace döküm',
    subtitle: 'Kasa katman — sınıflandırma çubuğu, geri sayım',
    dark: true,
    builder: _vaultChat,
  ),
  VaultGalleryEntry(
    route: '/visual/vault/safety',
    title: 'Güvenlik numarası',
    subtitle: 'Kağıt katman — uyarı slabı + mühür',
    dark: false,
    builder: _vaultSafety,
  ),
];

Widget _vaultCreate(BuildContext _) => const CreateRoomVaultScreen();
Widget _vaultChat(BuildContext _) => const ChatVaultScreen();
Widget _vaultSafety(BuildContext _) => const SafetyNumberVaultScreen();

Widget _vaultThemed(VaultGalleryEntry e, BuildContext ctx) =>
    Theme(data: e.dark ? Vault.vaultTheme() : Vault.paperTheme(), child: e.builder(ctx));

Widget _join(BuildContext _) => const JoinRoomVisualScreen();
Widget _waiting(BuildContext _) => const WaitingLobbyVisualScreen();
Widget _chat(BuildContext _) => const ZeroTraceChatVisualScreen();
Widget _safety(BuildContext _) => const SafetyNumberVisualScreen();
Widget _viewOnce(BuildContext _) => const ViewOnceMediaVisualScreen();

/// Görsel ekranları her zaman dark Tg temasıyla sarar.
Widget _themed(Widget child) => Theme(data: Tg.theme(), child: child);

Map<String, WidgetBuilder> visualRoutes() => {
      '/visual': (ctx) => const VisualGalleryScreen(),
      for (final e in visualGalleryEntries) e.route: (ctx) => _themed(e.builder(ctx)),
      for (final e in vaultGalleryEntries) e.route: (ctx) => _vaultThemed(e, ctx),
    };

class VisualGalleryScreen extends StatelessWidget {
  const VisualGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _themed(Scaffold(
      backgroundColor: Tg.bg,
      appBar: AppBar(
        title: const Text('Visual Gallery'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: Tg.s16),
            child: Center(child: TgChip(label: 'dev', color: Tg.textMuted, subtle: true)),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s24),
          children: [
            const Text('Sablekeep görsel ekranlar', style: Tg.display),
            const SizedBox(height: Tg.s8),
            const Text('Faz 6.8 premium kabuk — ürün sunumuna hazır ekranlar. Yalnız dev/önizleme.', style: Tg.body),
            const SizedBox(height: Tg.s20),
            const TgSectionLabel('Akış ekranları'),
            const SizedBox(height: Tg.s12),
            for (final e in visualGalleryEntries)
              Padding(
                padding: const EdgeInsets.only(bottom: Tg.s12),
                child: _GalleryCard(entry: e),
              ),
            const SizedBox(height: Tg.s20),
            const TgSectionLabel('Swiss Vault — aday tasarım dili'),
            const SizedBox(height: Tg.s8),
            const Text(
              'Kırmızı/beyaz yeniden tasarım prototipi. Üretim ekranları hâlâ mevcut dille çizilir.',
              style: Tg.caption,
            ),
            const SizedBox(height: Tg.s12),
            for (final e in vaultGalleryEntries)
              Padding(
                padding: const EdgeInsets.only(bottom: Tg.s12),
                child: _VaultGalleryCard(entry: e),
              ),
          ],
        ),
      ),
    ));
  }
}

/// Aday dil kartı — kendi paletinin bir dilimini taşır, böylece galeri listesinde
/// bile iki dil yan yana karşılaştırılabilir.
class _VaultGalleryCard extends StatelessWidget {
  const _VaultGalleryCard({required this.entry});
  final VaultGalleryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Tg.radius),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (ctx) => _vaultThemed(entry, ctx), settings: RouteSettings(name: entry.route)),
        ),
        child: TgCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Tg.radius - 1),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: Vault.brand),
                  Container(width: 52, color: entry.dark ? Vault.vault : Vault.paper),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(Tg.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: Tg.textPrimary)),
                          const SizedBox(height: 3),
                          Text(entry.subtitle, style: const TextStyle(color: Tg.textMuted, fontSize: 12.5)),
                          const SizedBox(height: Tg.s8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              TgChip(label: entry.dark ? 'kasa' : 'kağıt', color: Tg.textMuted, subtle: true),
                              TgChip(label: entry.route, color: Vault.brandOnDark, subtle: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(right: Tg.s12),
                    child: Icon(Icons.chevron_right_rounded, color: Tg.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GalleryCard extends StatelessWidget {
  const _GalleryCard({required this.entry});
  final VisualGalleryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Tg.radius),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (ctx) => _themed(entry.builder(ctx)), settings: RouteSettings(name: entry.route)),
        ),
        child: TgCard(
          child: Row(
            children: [
              TgIconBox(entry.icon, color: entry.color, size: 46),
              const SizedBox(width: Tg.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: Tg.textPrimary)),
                    const SizedBox(height: 3),
                    Text(entry.subtitle, style: const TextStyle(color: Tg.textMuted, fontSize: 12.5)),
                    const SizedBox(height: Tg.s8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        const TgChip(label: 'visual', color: Tg.textMuted, subtle: true),
                        TgChip(label: entry.stateLabel, color: entry.stateColor, subtle: true),
                        TgChip(label: entry.route, color: Tg.trust, subtle: true),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Tg.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
