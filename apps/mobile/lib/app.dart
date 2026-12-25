import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback;
import 'core/api/blob_transport.dart';
import 'core/api/token_gate_api.dart';
import 'core/deeplink/deep_link.dart';
import 'core/error_capture.dart';
import 'core/review/review_policy.dart';
import 'core/review/review_prompter.dart';
import 'core/notify/keep_alive.dart';
import 'core/share/share_sheet.dart';
import 'core/links/external_links.dart';
import 'core/moderation/block_list_store.dart';
import 'features/onboarding/onboarding_gate.dart';
import 'features/onboarding/terms_acceptance.dart';
import 'core/notify/local_notifier.dart';
import 'core/notify/notification_prompt.dart';
import 'core/permissions/app_permissions.dart';
import 'core/config/app_config.dart';
import 'core/crypto/client_crypto_bridge.dart';
import 'core/crypto/self_key_store.dart';
import 'core/security/capture_guard.dart';
import 'core/session/app_session_factory.dart';
// SessionController.ChatMessage (senderId/text/mine/ts) UI ChatMessage'a (text/mine) map'lenir;
// ad çakışmasını önlemek için buradaki ChatMessage gizlenir (UI'ninki message_bubble'dan gelir).
import 'core/session/session_controller.dart' hide ChatMessage;
import 'core/webrtc/call_auth.dart';
import 'core/webrtc/call_controller.dart';
import 'core/webrtc/call_roster.dart' show CallLimitsMobile;
import 'core/webrtc/call_signaling.dart';
import 'core/webrtc/flutter_webrtc_rtc_engine.dart';
import 'core/ws/token_gate_socket.dart' show CallMediaKind;
import 'features/call/call_haptics.dart';
import 'features/call/call_screen.dart';
import 'features/call/incoming_call_sheet.dart';
import 'features/chat/message_bubble.dart';
import 'features/chat/zero_trace_chat_screen.dart';
import 'features/dev/visual_gallery_screen.dart';
import 'features/identity/identity_gate.dart';
import 'features/media/media_picker.dart';
import 'features/media/view_once_media_viewer.dart';
import 'features/moderation/moderation_flow.dart';
import 'features/permissions/permission_sheets.dart';
import 'features/room_end/wipe_summary.dart';
import 'features/rooms/create_room_screen.dart';
import 'features/rooms/join_room_screen.dart';
import 'features/rooms/candidate_approval.dart';
import 'features/rooms/leave_room_dialog.dart';
import 'features/rooms/waiting_lobby.dart';
import 'features/security/peer_identity_changed_sheet.dart';
import 'features/security/safety_number_screen.dart';
import 'features/settings/settings_screen.dart';
import 'l10n/app_localizations.dart';
import 'core/trust/trust_store.dart' show TrustStatus, TrustStore;
import 'core/trust/secure_storage_trust_persistence.dart';
import 'ui/friendly_error.dart';
import 'ui/visual_kit.dart';

// friendlyError tarihsel olarak buradan import ediliyor (testler/özellikler) — yeri ui/.
export 'ui/friendly_error.dart' show friendlyError;

/// MVP kabuğu. Tam navigasyon/akış üretimde genişler; burada giriş noktaları.
class TokenGateApp extends StatelessWidget {
  const TokenGateApp({super.key, this.diagnostics});

  /// 2.8 — main()'de kurulan içeriksiz hata sayacı (Ayarlar'daki anahtar onu yönetir).
  /// Verilmezse (testler) Ayarlar ekranı ağsız, yalnız tercihi tutan bir sayaç kullanır.
  final DiagnosticsReporter? diagnostics;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sablekeep',
      // G1 — EN varsayılan, TR. Cihaz dili desteklenmiyorsa ilk desteklenen (EN) seçilir.
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Faz 6.11C: Visual Gallery'nin premium dark teması artık ürünün kendisi.
      theme: Tg.theme(),
      // Görsel galeri yalnız debug build'de route olarak açılır; production akışını değiştirmez.
      routes: kDebugMode ? visualRoutes() : const {},
      // G-Comply: güncel şartlar kabul edilmeden ana ekran açılmaz (Play UGC politikası).
      home: OnboardingGate(
        store: SecureStorageTermsAcceptance(),
        openUrl: ExternalLinks().open,
        child: _Home(diagnostics: diagnostics),
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({this.diagnostics});
  final DiagnosticsReporter? diagnostics;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  static const _config = AppConfig.fromEnvironment;
  final AppSessionFactory _factory = const AppSessionFactory(_config);
  late final TokenGateApi _api = _factory.buildApi();

  /// Play UGC — YEREL engelleme listesi. Canlıda güvenli depoda kalıcı (odalar arası);
  /// demo/test'te platform kanalı yok → oturum boyunca bellekte.
  late final BlockListStore _blockList =
      _factory.isLive ? SecureStorageBlockListStore() : InMemoryBlockListStore();

  // AUDIT LOW düzeltmesi: kimlik+imza+ephemeral materyali BİR KEZ üretilir ve RETAIN edilir.
  // Eski kod her tap'te throwaway key üretip owner private key'i ATIYORDU → oturum kurulamıyordu.
  // Aynı materyal HEM oda oluşturmaya (ownerPublicKey) HEM SessionController'a verilir.
  SelfKeys? _self;

  // Faz 6.15 — süreli davet linki (tokengate://join?t=...) dinleyicisi.
  final DeepLinks _deepLinks = DeepLinks();
  String? _pendingJoinToken; // kimlik hazır olmadan link geldiyse bekletilir

  @override
  void initState() {
    super.initState();
    // Kimlik yüklemesi IdentityGate'te: hata SONSUZ spinner değil, hata ekranıdır.
    _deepLinks.listen(_onJoinLink);
    unawaited(_deepLinks.initialJoinToken().then((t) {
      if (t != null) _onJoinLink(t);
    }));
  }

  @override
  void dispose() {
    _deepLinks.dispose();
    super.dispose();
  }

  /// Deep link'ten gelen (doğrulanmış) token → doğrudan katılım akışı.
  void _onJoinLink(String token) {
    if (!mounted) return;
    if (_self == null) {
      _pendingJoinToken = token; // kimlik üretimi bitince işlenir
      return;
    }
    unawaited(_onGuestJoin(token));
  }

  /// 2026-09-01: kimlik GERÇEKTEN uzun ömürlü — canlı modda güvenli depodan okunur
  /// (yoksa üretilip yazılır). Okuma hatası / bozuk kayıt artık FIRLATIR ve
  /// IdentityGate hata ekranını gösterir; mevcut kimlik kendiliğinden ezilmez.
  /// Demo/test'te platform kanalı yok → her açılışta üretilir.
  /// Ephemeral her iki yolda da TAZE üretilir (ileri gizlilik).
  Future<SelfKeys> _loadKeys() => _factory.isLive
      ? SelfKeyStore(SecureStorageSelfKeys()).loadOrCreate()
      : SelfKeys.generate();

  /// YALNIZ kullanıcı hata ekranında açıkça onaylarsa: yeni kimlik üret + yaz.
  Future<SelfKeys> _resetKeys() => _factory.isLive
      ? SelfKeyStore(SecureStorageSelfKeys()).resetWithNewIdentity()
      : SelfKeys.generate();

  void _onKeysReady(SelfKeys self) {
    _self = self;
    final pending = _pendingJoinToken;
    if (pending != null) {
      _pendingJoinToken = null;
      unawaited(_onGuestJoin(pending));
    }
  }

  SessionController _newController(String role) => SessionController(
        api: _api,
        self: _self!,
        role: role,
        socketFactory: _factory.isLive
            ? _factory.socketConnector()
            : () => throw StateError('demo modda gerçek WS yok; UI mock akışı kullanır'),
        // Faz 6.13: şifreli medya blob taşıma (presigned PUT/GET). Demo'da ağ yok.
        blobTransport: _factory.isLive ? HttpBlobTransport() : null,
        // Engellenen kimliklerin mesaj/medyası düşer; owner lobisinde otomatik reddedilir.
        blockList: _blockList,
        // M14: canlıda cross-session TOFU — trust gözlemleri güvenli depoya (Keychain /
        // EncryptedSharedPreferences) kalıcı yazılır → restart sonrası key-change tespiti çalışır.
        // Demo/test'te null → varsayılan session-scoped TrustStore (platform kanalı gerekmez).
        trustStore: _factory.isLive
            ? TrustStore(persistence: SecureStorageTrustPersistence())
            : null,
      );

  /// M14: canlıda ilk bağlantıdan ÖNCE kalıcı trust kayıtlarını yükle (restart TOFU devamlılığı).
  /// Depo hatası NON-FATAL: trust boş başlar (en kötü ihtimalle first-seen), akış kesilmez.
  Future<void> _restoreTrust(SessionController controller) async {
    if (!_factory.isLive) return;
    try {
      await controller.trustStore.restore();
    } on Exception {
      // güvenli depo erişilemezse trust session-scoped kalır — sessizce devam.
    }
  }

  // OWNER: oda oluşturulunca aynı retained kimlikle bağlan → lobiyi izle → owner ELLE onaylar.
  // (Otomatik onay KALDIRILDI: token tek başına yeterli olmamalı; onay ikinci kapıdır.)
  // Davet token'ı bekleme lobisinde GÖSTERİLİR (owner misafirine gösterip paylaşır) — aksi halde
  // token oluşturma ekranında kalır ve owner asla göremez (P0 akış düzeltmesi).
  Future<void> _onRoomCreated(CreateRoomResult r, RoomPolicySelection policy) async {
    final controller = _newController('owner');
    // Süreli mesaj (opsiyonel) — policy mesajıyla guest'e gider. Oda süresi YOK.
    controller.messageTtlSec = policy.messageTtlSec;
    // Üye limiti: >2 → GRUP (sender-keys). Guest bunu policy'den öğrenir.
    controller.maxMembers = policy.maxMembers;
    if (_factory.isLive) {
      await _restoreTrust(controller); // M14: bağlanmadan önce kalıcı trust'ı yükle
      // Canlı/LOCAL PILOT: bağlan + bekleyen adayı otomatik onayla (1:1 pilot akışı).
      await controller.connectAsOwnerAndWatchLobby(ownerJwt: r.ownerJwt, roomId: r.roomId);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessionFlowScreen(
          controller: controller,
          isOwner: true,
          shareToken: r.token,
          shareQr: r.qr,
        ),
      ),
    );
  }

  // GUEST: token ile katıl → waiting fazı → onay poll'u → onaylanınca WS'e bağlan (canlı/LOCAL PILOT).
  Future<void> _onGuestJoin(String token) async {
    final controller = _newController('participant');
    if (_factory.isLive) {
      await _restoreTrust(controller); // M14: bağlanmadan önce kalıcı trust'ı yükle
      unawaited(controller.joinAndAwaitApproval(token));
    } else {
      unawaited(controller.joinWithToken(token)); // demo: ağ yok, waiting ekranında kalır
    }
    if (!mounted) return; // M14: _restoreTrust await'i sonrası context güvenliği
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessionFlowScreen(controller: controller, isOwner: false),
      ),
    );
  }

  void _openCreate(SelfKeys self) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CreateRoomScreen(
            api: _api,
            // RETAIN edilen kimlik pub'ı — throwaway DEĞİL (aynı materyal session'da).
            ownerPublicKey: () async => self.identityPub,
            onCreated: _onRoomCreated,
          ),
        ),
      );

  late final DiagnosticsReporter _diagnostics = widget.diagnostics ??
      (DiagnosticsReporter(preference: SecureStorageDiagnosticsPreference(), transport: null)
        ..load());

  /// 3.10 — Ayarlar / Hakkında / Yasal.
  void _openSettings() => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(
            diagnostics: _diagnostics,
            openUrl: ExternalLinks().open,
            composeEmail: ExternalLinks().composeEmail,
            review: InAppReviewPrompter(),
          ),
        ),
      );

  void _openJoin() => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => JoinRoomScreen(onJoin: _onGuestJoin),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return IdentityGate(
      load: _loadKeys,
      reset: _resetKeys,
      onReady: _onKeysReady,
      builder: (context, self) => _homeContent(context, self),
    );
  }

  Widget _homeContent(BuildContext context, SelfKeys self) {
    final isLive = _factory.isLive;
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tg.paper,
      body: SafeArea(
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s24, Tg.s20, Tg.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const TgIconBox(Icons.shield_rounded,
                        color: Tg.brand, size: 44),
                    const SizedBox(width: Tg.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Sablekeep', style: Tg.display),
                          const SizedBox(height: 2),
                          Text(l.appTagline, style: Tg.caption),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('home_settings_button'),
                      tooltip: l.settingsOpen,
                      icon: const Icon(Icons.tune_rounded, color: Tg.inkMuted),
                      onPressed: _openSettings,
                    ),
                  ],
                ),
                // Rozet yalnız DEMO modda (backend yokken kullanıcıyı uyarır).
                // Canlı/pilot modda ana ekran temiz tutulur (Faz 6.16 temizliği).
                if (!isLive) ...[
                  const SizedBox(height: Tg.s16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _TransportBadge(
                      isLive: isLive,
                      isLocalPilot: _config.isLocalPilot,
                      host: _config.maskedApiHost,
                    ),
                  ),
                ],
                const SizedBox(height: Tg.s24),
                TgSectionLabel(l.homeSectionSession),
                const SizedBox(height: Tg.s12),
                _HomeActionCard(
                  key: const Key('home_create_card'),
                  icon: Icons.add_moderator_outlined,
                  color: Tg.brand,
                  title: l.homeCreateTitle,
                  subtitle: l.homeCreateSubtitle,
                  onTap: () => _openCreate(self),
                ),
                const SizedBox(height: Tg.s12),
                _HomeActionCard(
                  key: const Key('home_join_card'),
                  icon: Icons.vpn_key_rounded,
                  color: Tg.brand,
                  title: l.homeJoinTitle,
                  subtitle: l.homeJoinSubtitle,
                  onTap: _openJoin,
                ),
                const SizedBox(height: Tg.s20),
                TgHonestyNote(l.homeHonestyNote),
                // Visual Gallery giriş butonu ana ekrandan KALDIRILDI (Faz 6.16):
                // galeri route'ları debug'da hâlâ mevcut (/visual) ama üründe görünmez.
              ],
            ),
          ),
      ),
    );
  }
}

/// Ana ekran aksiyon kartı (create/join) — premium, tıklanabilir TgCard.
class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Tg.radius),
        onTap: onTap,
        child: PaperCard(
          child: Row(
            children: [
              TgIconBox(icon, color: color, size: 46),
              const SizedBox(width: Tg.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontFamily: Tg.fontDisplay,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: Tg.ink)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: const TextStyle(
                            fontFamily: Tg.fontBody,
                            color: Tg.inkMuted,
                            fontSize: 12.5,
                            height: 1.35)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Tg.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

/// Oturum fazlarını (waiting → connecting → active → closed) gerçek ekranlara bağlar.
/// Aktif sohbet + güvenlik-numarası ekranları [SecureScreen] ile FLAG_SECURE korumasına alınır
/// (yalnız view-once medya değil — Faz 6.9 kapsam düzeltmesi).
class SessionFlowScreen extends StatefulWidget {
  const SessionFlowScreen({
    super.key,
    required this.controller,
    this.isOwner = false,
    this.shareToken,
    this.shareQr,
    this.notifier,
    this.permissions,
    this.notificationPrompt,
    this.reviewPolicy,
  });
  final SessionController controller;

  /// 4.15 — oda NORMAL kapandıktan sonra değerlendirme isteği politikası (testte sahte).
  final ReviewPolicy? reviewPolicy;

  /// 2.6 — çalışma zamanı izin köprüsü (testte sahte). Verilmezse native kanal.
  final PermissionGateway? permissions;

  /// 2.6 — lobideki tek seferlik bildirim kartı politikası. Verilmezse güvenli depo.
  final NotificationPromptPolicy? notificationPrompt;

  /// Yerel bildirim köprüsü. Verilmezse gerçek eklenti kullanılır; testler platform
  /// eklentisi olmadan çalışabilsin diye enjekte edilebilir.
  final LocalNotifier? notifier;

  /// Owner mı? (bekleme lobisinde davet token'ını göstermek için).
  final bool isOwner;

  /// Owner'ın paylaşacağı davet token'ı (guest için null).
  final String? shareToken;

  /// Faz 6.15b — davet deep link'i (QR içeriği; guest için null).
  final String? shareQr;

  @override
  State<SessionFlowScreen> createState() => _SessionFlowScreenState();
}

class _SessionFlowScreenState extends State<SessionFlowScreen>
    with WidgetsBindingObserver {
  /// ARKA PLAN TESLİMİ: uygulama önde değilken gelen çağrı/mesaj için YEREL bildirim.
  /// Üçüncü taraf push YOK — bildirim, canlı soketten gelen olaydan cihazda üretilir.
  late final LocalNotifier _notifier = widget.notifier ?? LocalNotifier();

  late final PermissionGateway _permissions =
      widget.permissions ?? MethodChannelPermissions();

  late final NotificationPromptPolicy _notificationPrompt = widget.notificationPrompt ??
      NotificationPromptPolicy(
        permissions: _permissions,
        store: SecureStorageNotificationPromptStore(),
      );

  /// 2.6 — lobide bildirim izni kartı görünür mü (bu oturumda bir kez değerlendirilir).
  bool _showNotificationPrompt = false;

  /// 4.15 — değerlendirme: oturum boyunca görülen en yüksek mesaj sayısı (kapanışta
  /// liste silinse bile), en uzun TAMAMLANAN çağrı ve bu oda için karar verildi mi.
  late final ReviewPolicy _reviewPolicy = widget.reviewPolicy ??
      ReviewPolicy(prompter: InAppReviewPrompter(), store: SecureStorageReviewStateStore());
  int _maxMessagesSeen = 0;
  Duration _longestCall = Duration.zero;
  DateTime? _callActiveSince;
  bool _reviewHandled = false;

  /// Oturum boyunca süreci canlı tutan ön-plan servisi (kalıcı bildirim).
  final SessionKeepAlive _keepAlive = SessionKeepAlive();

  /// İşletim sisteminin paylaşım sayfası (davet linki).
  final ShareSheet _share = ShareSheet();

  /// Harici köprü — kullanıcı bildirimi için e-posta taslağı (mailto).
  final ExternalLinks _links = ExternalLinks();

  /// Uygulama şu an ön planda mı? Öndeyken bildirim GÖSTERİLMEZ (ekranda zaten görünür).
  bool _onPlanda = true;

  /// Bildirim gösterilmiş mesaj sayısı — aynı mesaj için tekrar tekrar uyarmamak için.
  int _bildirilenMesajSayisi = 0;

  // ── Faz 6.16/6.21 — mesh çağrı orkestrasyonu (chat oturumuyla aynı soket) ──
  CallController? _call;

  /// Tüm peer motorlarının PAYLAŞTIĞI yerel medya (mikrofon + kamera). Oda ömürlü:
  /// çağrılar arasında refcount 0'a düşer ve donanım gerçekten serbest kalır.
  SharedLocalMedia? _callMedia;

  /// 4.13 — çağrı bağlandığı an orta şiddette dokunsal geri bildirim (bir kez).
  final CallHaptics _callHaptics =
      CallHaptics(onConnected: () => unawaited(HapticFeedback.mediumImpact()));
  bool _incomingSheetShown = false;
  bool _callScreenOpen = false;
  // M11: peer identity DEĞİŞTİĞİNDE (MITM sinyali) proaktif bloklayıcı sheet bir kez gösterilir.
  // Pasif banner'a ek olarak — kullanıcı chat ekranına bakmıyor olsa (çağrı ekranı vb.) da uyarılır.
  bool _identityChangedSheetShown = false;

  /// Çıkış isteği sürüyor (sunucuya leave/close gidiyor). Bu sırada ikinci bir geri
  /// basışı yeni bir onay açmaz; ekran kısa bir ilerleme çizgisi gösterir.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_notifier.init());
    // Oturum ekranı açıldığı an servis başlar: arka plana geçince soket ölmesin.
    // Bildirim metni kullanıcının dilinde ve içeriksiz (context ilk frame'den sonra hazır).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      unawaited(_keepAlive.start(text: l.notifyKeepAlive, channel: l.notifyKeepAliveChannel));
    });
    widget.controller.addListener(_onTrustChange);
    widget.controller.addListener(_onMesajBildirimi);
    unawaited(_loadNotificationPrompt());
  }

  /// 2.6 — oda kurulduğunda/katılındığında: izin sorulabilir ve ertelenmemişse kart.
  Future<void> _loadNotificationPrompt() async {
    final show = await _notificationPrompt.shouldShow();
    if (!mounted || !show) return;
    setState(() => _showNotificationPrompt = true);
  }

  Future<void> _allowNotifications() async {
    setState(() => _showNotificationPrompt = false);
    await _notificationPrompt.allow();
  }

  Future<void> _dismissNotifications() async {
    setState(() => _showNotificationPrompt = false);
    await _notificationPrompt.notNow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _onPlanda = state == AppLifecycleState.resumed;
    if (_onPlanda) {
      // Kullanıcı geri döndü → bekleyen uyarılar anlamsız, kaldır.
      _bildirilenMesajSayisi = widget.controller.messages.length;
      unawaited(_notifier.temizle());
    }
  }

  /// Arka plandayken yeni mesaj/medya geldiyse İÇERİKSİZ uyarı göster.
  void _onMesajBildirimi() {
    final seen = widget.controller.messages.length;
    if (seen > _maxMessagesSeen) _maxMessagesSeen = seen;
    _maybeAskForReview();
    final toplam = widget.controller.messages.length +
        widget.controller.pendingMedia.length;
    if (toplam <= _bildirilenMesajSayisi) {
      _bildirilenMesajSayisi = toplam; // silinme/temizlenme → sayacı geri al
      return;
    }
    _bildirilenMesajSayisi = toplam;
    if (_onPlanda) return; // ekranda zaten görünüyor
    if (!mounted) return;
    unawaited(_notifier.yeniMesaj(_notifyTexts()));
  }

  /// 4.15 — oda KAPANDIĞINDA (özet ekranı; aktif oda değil) bir kez değerlendirme kararı.
  void _maybeAskForReview() {
    final c = widget.controller;
    if (_reviewHandled || c.phase != SessionPhase.closed) return;
    _reviewHandled = true;
    final outcome = SessionOutcome(
      closeReason: c.errorCode ?? 'ended',
      messageCount: _maxMessagesSeen,
      longestCall: _longestCall,
    );
    // Özet ekranı çizildikten sonra: Play sayfası oda ekranının ÜSTÜNE açılmaz.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_reviewPolicy.onSessionClosed(outcome));
    });
  }

  /// Davet linkini işletim sisteminin paylaşım sayfasıyla gönderir; paylaşım sayfası yoksa
  /// panoya kopyalar. Link ve kod LOGLANMAZ.
  Future<void> _shareInvite(String token) async {
    final l = AppLocalizations.of(context);
    final text = l.lobbyShareMessage(buildInviteLink(token), token);
    final shared = await _share.shareText(text, subject: l.lobbyShareSubject);
    if (shared || !mounted) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.lobbyTokenCopied)));
  }

  /// Bildirim metinleri UI katmanında (context'ten) çözülür ve notifier'a geçilir;
  /// core katmanı l10n'a bağımlı olmaz.
  LocalNotifierTexts _notifyTexts() {
    final l = AppLocalizations.of(context);
    return LocalNotifierTexts(
      callChannelName: l.notifyCallChannelName,
      callChannelDescription: l.notifyCallChannelDescription,
      messageChannelName: l.notifyMessageChannelName,
      messageChannelDescription: l.notifyMessageChannelDescription,
      incomingVoiceCall: l.callIncomingVoice,
      incomingVideoCall: l.callIncomingVideo,
      newMessage: l.notifyNewMessage,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onTrustChange);
    widget.controller.removeListener(_onMesajBildirimi);
    unawaited(_notifier.temizle());
    // Odadan çıkıldı → kalıcı bildirim KALKAR. "Kapattım sandım ama çalışıyormuş"
    // durumu, gizlilik odaklı bir üründe kabul edilemez.
    unawaited(_keepAlive.stop());
    _call?.removeListener(_onCallState);
    _call?.dispose();
    // Ekran yok olurken kamera/mikrofon SON ÇARE olarak zorla kapatılır: bir motor
    // release'i kaçırmış olsa bile donanım açık kalmasın (EPHEMERAL).
    final media = _callMedia;
    _callMedia = null;
    if (media != null) unawaited(media.disposeAll());
    unawaited(widget.controller.dispose());
    super.dispose();
  }

  /// M11: peer identity TrustStatus.changed'e geçince yeniden-doğrulama sheet'ini BİR KEZ göster
  /// (IncomingCallSheet'teki _incomingSheetShown deseniyle aynı). Gönderim engeli zaten core'da
  /// zorlanır (session_controller); bu yalnız proaktif bir kesinti/uyarıdır. Trust değişimden
  /// çıkarsa bayrak sıfırlanır → ileride tekrar değişirse yeniden gösterilir.
  void _onTrustChange() {
    if (!mounted) return;
    final trust = widget.controller.trust;
    if (trust == TrustStatus.changed) {
      if (_identityChangedSheetShown) return;
      _identityChangedSheetShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.controller.trust != TrustStatus.changed) return;
        unawaited(showModalBottomSheet<void>(
          context: context,
          isDismissible: false,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => PeerIdentityChangedSheet(
            onReverify: () {
              Navigator.of(context).pop(); // sheet
              _openSafetyNumber();
            },
          ),
        ));
      });
    } else {
      _identityChangedSheetShown = false;
    }
  }

  /// Aktif oturumda çağrı denetleyicisini (bir kez) kurar ve sinyalleri dinler.
  void _ensureCallController() {
    if (_call != null) return;
    final c = widget.controller;
    final socket = c.callSocket;
    if (socket == null) return; // demo mod / bağlantı yok → çağrı butonları zaten gizli
    // MESH: peer başına AYRI motor kurulur ama yerel medya TEK kaynaktan paylaşılır.
    // Her motor kendi getUserMedia'sını çağırsaydı Android'de kamera ikinci açılışta
    // BAŞARISIZ olurdu (kamera özel kaynaktır) → görüntülü grup çağrısı hiç kurulamazdı.
    // Kaynak oda ömürlüdür; son motor bırakınca kamera/mikrofon gerçekten kapanır.
    _callMedia ??= FlutterWebrtcRtcEngine.sharedMediaSource();
    _call = CallController(
      signaling: CallSignaling(socket, roomId: c.roomId),
      engineFactory: () => FlutterWebrtcRtcEngine(mediaSource: _callMedia),
      api: c.api,
      roomId: c.roomId,
      selfMemberId: c.selfMemberId,
      memberJwt: c.memberJwt,
      // CONTRACT-SDP-AUTH: çağrı imzası METİN YOLUYLA AYNI köke bağlanır — kendi
      // Ed25519 identity key'imiz imzalar, peer'ın anahtarı TrustStore'dan gelir.
      // Böylece kullanıcı safety number'ı bir kez doğruladığında mesaj, medya VE
      // çağrı aynı anda kimlik-doğrulanmış olur; çağrı için ayrı bir güven kökü YOK.
      auth: TrustRootedCallAuthenticator(
        signer: c.self.sign,
        selfMemberId: c.selfMemberId,
        trustStore: c.trustStore,
      ),
      // LOCAL PILOT: TURN yok → doğrudan ICE (peer IP görünür; yalnız pilot).
      allowInsecureDirectIce: AppConfig.fromEnvironment.isLocalPilot,
    )..start();
    _call!.addListener(_onCallState);
  }

  /// Çağrı durum makinesi → UI: gelen çağrı sheet'i, çağrı ekranı, kapanış.
  void _onCallState() {
    final call = _call;
    if (call == null || !mounted) return;
    _callHaptics.onState(call.state);
    _trackCallDuration(call.state);
    // AUDIT_2026-10-05 B5: mikrofon/kamera açıkken servis o tipte olmalı; aksi halde
    // arka plana geçince Android çağrının sesini/görüntüsünü keser.
    final mediaActive = call.state == CallState.connecting || call.state == CallState.active;
    unawaited(_keepAlive.setCallMedia(!mediaActive
        ? KeepAliveMedia.none
        : call.media == CallMediaKind.video
            ? KeepAliveMedia.video
            : KeepAliveMedia.audio));
    if (call.state == CallState.ringing &&
        call.isIncoming &&
        !_incomingSheetShown) {
      _incomingSheetShown = true;
      // Arka plandaysak telefon çalmaz (uygulama içi sheet görünmez) → YEREL bildirim.
      // Arayanın kimliği bildirime KONMAZ: kilit ekranı herkese görünür.
      if (!_onPlanda) {
        unawaited(_notifier.gelenCagri(
            video: call.media == CallMediaKind.video, texts: _notifyTexts()));
      }
      unawaited(IncomingCallSheet.show(
        context,
        peerLabel: AppLocalizations.of(context).callTheOtherPerson,
        media: call.media,
        onAccept: () {
          Navigator.of(context).pop(); // sheet
          unawaited(_answerIncoming(call));
        },
        onDecline: () {
          Navigator.of(context).pop(); // sheet
          call.decline();
        },
      ));
    }
    if (call.state == CallState.ended) {
      // Çağrı bitti: ekran açıksa kapat. Denetleyiciyi DISPOSE ETME — oda-ömürlüdür ve
      // sonraki çağrı için kendini sıfırlar (CallController._resetForNextCall). Böylece
      // ikinci çağrı (giden VEYA gelen) bloklanmaz; sinyal aboneliği canlı kalır → yeni
      // gelen davet çalar. Tam dispose yalnız SessionFlowScreen.dispose'da yapılır.
      if (_callScreenOpen && mounted) {
        Navigator.of(context).maybePop();
        _callScreenOpen = false;
      }
      final reason = call.endReason ?? 'ended';
      _incomingSheetShown = false;
      if (mounted && reason != 'hangup') {
        final l = AppLocalizations.of(context);
        // CONTRACT-SDP-AUTH: kimliği doğrulanamayan bir çağrı, sıradan bir bağlantı
        // hatasıyla AYNI şekilde gösterilemez. "Bağlantı kurulamadı" diyen bir uyarı
        // kullanıcıyı tekrar denemeye iter; oysa olası neden aktif bir MITM'dir ve
        // doğru davranış, karşı tarafla güvenlik numarasını karşılaştırmaktır.
        if (call.hasUnverifiedPeer) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l.callUnverifiedEnded),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: l.commonSafetyNumber,
              onPressed: _openSafetyNumber,
            ),
          ));
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(switch (reason) {
            'declined' => l.callDeclined,
            'unsupported' => l.callTurnRequired,
            'failed' => l.callConnectFailed,
            // Kapasite doluyken katılmaya çalışan taraf bunu alır. Jenerik
            // "çağrı sonlandı" deseydik kullanıcı ürünü bozuk sanardı — sınır
            // cihaz kaynaklı ve bilinçli, bu yüzden açıkça söylenir.
            'busy' => l.callBusy(CallLimitsMobile.limitFor(video: call.isVideo)),
            _ => l.callEnded,
          }),
          duration: const Duration(seconds: 3),
        ));
      }
    }
  }

  /// 4.15 — tamamlanan en uzun çağrı (active → başka durum).
  void _trackCallDuration(CallState state) {
    final since = _callActiveSince;
    if (state == CallState.active) {
      _callActiveSince ??= DateTime.now();
    } else if (since != null) {
      final d = DateTime.now().difference(since);
      if (d > _longestCall) _longestCall = d;
      _callActiveSince = null;
    }
  }

  /// 2.6 — gelen çağrıyı kabul etmeden önce izin; yoksa çağrı nazikçe reddedilir.
  Future<void> _answerIncoming(CallController call) async {
    final outcome = await answerWithPermission(
      ensure: () => ensureCallPermissions(context, _permissions,
          video: call.media == CallMediaKind.video),
      stillRinging: () => mounted && call.state == CallState.ringing,
      accept: () async {
        unawaited(call.accept());
        _openCallScreen();
      },
      decline: call.decline,
    );
    if (outcome != AnswerOutcome.declinedNoPermission || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      key: const Key('call_permission_declined'),
      content: Text(AppLocalizations.of(context).callAnswerNoPermission),
      duration: const Duration(seconds: 4),
    ));
  }

  void _openCallScreen() {
    final call = _call;
    if (call == null || _callScreenOpen) return;
    _callScreenOpen = true;
    unawaited(Navigator.of(context)
        .push(MaterialPageRoute<void>(
          builder: (_) => CallScreen(
            controller: call,
            // Oda kapasitesi (100'e kadar) ile ÇAĞRI kapasitesi (6/4) farklıdır;
            // ekran bu ayrımı gösterebilsin diye oda mevcudu geçilir.
            roomMemberCount: widget.controller.peerCount + 1,
          ),
        ))
        .then((_) => _callScreenOpen = false));
  }

  /// Giden çağrı başlat (audio/video). 2.6: önce izin; yoksa çağrı BAŞLAMAZ.
  Future<void> _startCall(CallMediaKind media) async {
    final video = media == CallMediaKind.video;
    final allowed = await ensureCallPermissions(context, _permissions, video: video);
    if (!mounted) return;
    if (!allowed) {
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        key: const Key('call_permission_missing'),
        content: Text(video ? l.callPermissionMissingVideo : l.callPermissionMissingVoice),
        duration: const Duration(seconds: 4),
      ));
      return;
    }
    _ensureCallController();
    final call = _call;
    if (call == null) return;

    // DÜRÜSTLÜK: oda çağrı kapasitesinden kalabalıksa kullanıcı bunu ÇAĞRIDAN ÖNCE
    // bilmeli — yoksa bazı kişilerin neden katılamadığını ürün hatası sanar.
    // Sınır cihaz kaynaklıdır (mesh'te peer başına ayrı encoder/bağlantı) ve
    // CallLimitsMobile'dan okunur; burada hardcode YOK.
    final odaMevcut = widget.controller.peerCount + 1;
    final sinir = CallLimitsMobile.limitFor(video: media == CallMediaKind.video);
    if (odaMevcut > sinir) {
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          media == CallMediaKind.video
              ? l.callRoomOverLimitVideo(odaMevcut, sinir)
              : l.callRoomOverLimitVoice(odaMevcut, sinir),
        ),
        duration: const Duration(seconds: 5),
      ));
    }

    unawaited(call.invite(media));
    _openCallScreen();
  }

  /// Faz → kullanıcıya bağlam veren durum etiketi (sonsuz-spinner hissini kırar).
  /// Owner peer bağlanmadan connecting/exchangingKeys'te "misafir bekleniyor" gösterir
  /// (owner tek başına bağlanır; gerçek değişim ancak misafir katılınca olur — yanıltmaz).
  String _statusLabel(AppLocalizations l, SessionPhase phase, bool isOwner,
      bool peerConnected) {
    if (isOwner && !peerConnected &&
        (phase == SessionPhase.connecting || phase == SessionPhase.exchangingKeys)) {
      return l.lobbyStatusWaitingGuest;
    }
    switch (phase) {
      case SessionPhase.joining:
        return l.lobbyStatusJoining;
      case SessionPhase.waiting:
        return isOwner ? l.lobbyStatusWaitingGuest : l.lobbyStatusWaitingOwner;
      case SessionPhase.connecting:
        return l.lobbyStatusConnecting;
      case SessionPhase.exchangingKeys:
        return l.lobbyStatusExchangingKeys;
      case SessionPhase.idle:
      case SessionPhase.active:
      case SessionPhase.closed:
      case SessionPhase.error:
        return l.lobbyStatusPreparing;
    }
  }

  /// "+": galeriden görüntü seç → view-once olarak gönder (EXIF strip + E2EE zorunlu).
  Future<void> _attachMedia() async {
    final picked = await GalleryMediaPicker().pickImage();
    if (picked == null) return; // seçilmedi / desteklenmeyen tip
    final ok =
        await widget.controller.sendViewOnceImage(picked.bytes, picked.mimeType);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(friendlyError(AppLocalizations.of(context),
            widget.controller.errorCode ?? 'unknown')),
        duration: const Duration(seconds: 3),
      ));
    }
  }

  /// Gelen view-once medyayı aç: tek-kez claim + indir + bellekte çöz →
  /// FLAG_SECURE viewer'da göster. İkinci açılış server tarafından reddedilir.
  Future<void> _openMedia(IncomingMedia media) async {
    final c = widget.controller;
    final bytes = await c.openIncomingMedia(media);
    if (!mounted) return;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            friendlyError(AppLocalizations.of(context), c.errorCode ?? 'unknown')),
        duration: const Duration(seconds: 3),
      ));
      return;
    }
    // Viewer denetleyicisi: capture/background → black overlay; görüntüleme penceresi 60 sn.
    final viewer = await c.openViewer(
        expiresAtMs: DateTime.now().millisecondsSinceEpoch + 60000);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SecureScreen(
          child: ViewOnceMediaViewer(
            controller: viewer,
            nowMs: DateTime.now().millisecondsSinceEpoch,
            imageBytes: bytes,
          ),
        ),
      ),
    );
    // Altta chat'in SecureScreen'i duruyor → bayrağa dokunmadan viewer'ı ayır.
    c.detachViewer();
  }

  /// Owner odayı HERKES için AÇIKÇA kapatır (CONTRACT-ROOMCLOSE).
  ///
  /// CİHAZ TESTİ BULGUSU (2026-09-01): sohbet ekranında hiçbir kapatma kontrolü YOKTU.
  /// Owner sohbete geçtikten sonra odayı kapatmanın tek yolu uygulamayı arka plana
  /// atmaktı — o da `leave` tetiklemediği için oda AÇIK kalıyordu. `requestClose()`
  /// yazılmış ama hiçbir yerden çağrılmayan ölü koddu. Buton onu devreye alır.
  ///
  /// Yıkıcı ve geri alınamaz olduğu için önce onay sorulur. Onaydan sonra sunucu
  /// `room_closed` yayınlar; ekran geçişini SessionPhase.closed yapar (burada
  /// elle gezinme YOK — tek doğruluk kaynağı sunucudur).
  Future<void> _confirmCloseRoom(SessionController c) async {
    final l = AppLocalizations.of(context);
    final onaylandi = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Tg.paper,
        title: Text(l.closeRoomTitle, style: Tg.title),
        content: Text(
          l.closeRoomBody,
          style: Tg.body,
        ),
        actions: [
          TextButton(
            key: const Key('close_room_cancel'),
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l.commonCancel,
                style: const TextStyle(color: Tg.inkMuted)),
          ),
          TextButton(
            key: const Key('close_room_confirm'),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l.closeRoomButton,
                style: const TextStyle(
                    color: Tg.alert, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (onaylandi != true) return;
    final ok = await c.requestClose();
    if (ok || !mounted) return;
    // Kapatılamadı (çoğunlukla çevrimdışı): sessizce yutulursa owner odanın kapandığını
    // sanır. Ekran değişmez; sunucu room_closed yayınlamadıkça oda açıktır.
    _showActionError(c, fallback: 'network');
  }

  /// 2.5 — metin gönder; RED durumunda (bağlı değil / kimlik değişti) kısa uyarı.
  Future<bool> _sendText(SessionController c, String text) async {
    final ok = await c.sendText(text);
    if (ok) {
      unawaited(HapticFeedback.lightImpact()); // 4.13 — gönderildi hissi
    } else {
      _showSendRejected(c);
    }
    return ok;
  }

  /// 2.5 — başarısız baloncuğa dokunuldu → yeniden gönder; başlatılamazsa söyle.
  Future<void> _retryText(SessionController c, String cid) async {
    final ok = await c.retryMessage(cid);
    // Neden yoksa (baloncuk zaten yeniden gönderiliyor / süresi doldu) söylenecek bir şey yok.
    if (!ok && c.sendRejectReason != null) _showSendRejected(c);
  }

  void _showSendRejected(SessionController c) {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      key: const Key('send_rejected_notice'),
      content: Text(c.sendRejectReason == 'trust_changed'
          ? l.chatSendBlocked
          : l.chatSendNotConnected),
      duration: const Duration(seconds: 3),
    ));
  }

  /// Owner eylemi (onay / ret / kapatma) başarısız oldu → kısa, içeriksiz uyarı.
  void _showActionError(SessionController c, {String fallback = 'unknown'}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(friendlyError(AppLocalizations.of(context), c.errorCode ?? fallback)),
      duration: const Duration(seconds: 4),
    ));
  }

  /// Lobi kararını uygula; ağ yoksa owner'a söyle (aday listede kalır, tekrar denenebilir).
  Future<void> _decide(SessionController c, Future<bool> Function() action) async {
    unawaited(HapticFeedback.selectionClick()); // 4.13 — onay/ret dokunuşu
    final ok = await action();
    if (!ok) _showActionError(c);
  }

  /// Bu fazda odadan çıkmak için onay gerekir mi? Oda kapanmış/hata ekranında yoktur:
  /// orada çıkılacak bir oturum kalmadı, geri tuşu doğrudan ana sayfaya döner.
  static bool _needsLeaveConfirm(SessionPhase phase) =>
      phase != SessionPhase.closed && phase != SessionPhase.error;

  /// Misafir artık üye mi (onaylanmış, bağlanıyor/aktif)? Değilse onay bekliyordur.
  static bool _isMemberPhase(SessionPhase phase) =>
      phase == SessionPhase.connecting ||
      phase == SessionPhase.exchangingKeys ||
      phase == SessionPhase.active;

  /// TEK çıkış akışı — sistem geri tuşu, AppBar geri/kapat, lobideki "Vazgeç" ve
  /// sohbetteki "Odadan çık" hepsi buraya gelir.
  ///
  ///  - Owner: çıkmak odayı HERKES için kapatır (sunucuda owner leave == close), bu
  ///    yüzden doğrudan `requestClose` kullanılır; "yalnız ben çıkayım" seçeneği yoktur.
  ///  - Misafir: `requestLeave` (onay bekliyorsa sunucuya bildirilecek üyelik yoktur).
  ///
  /// YEREL ÇIKIŞ HER ZAMAN OLUR: ağ isteği başarısız olsa da ekran kapanır. Sunucuya
  /// ulaşılamadıysa önceki ekranda neyin olmadığını dürüstçe söyleyen bir uyarı çıkar.
  Future<void> _confirmLeave() async {
    if (_leaving) return;
    final c = widget.controller;
    final kind = widget.isOwner
        ? LeaveKind.ownerClose
        : _isMemberPhase(c.phase)
            ? LeaveKind.guestLeave
            : LeaveKind.guestWaiting;
    final ok = await confirmLeaveRoom(context, kind);
    if (!ok || !mounted || _leaving) return;
    setState(() => _leaving = true);
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    String? notice;
    if (widget.isOwner) {
      final closed = await c.requestClose();
      // Oda sunucuda zaten kapalı/yoksa söylenecek bir şey yok; aksi halde kapatılamadı.
      const alreadyGone = {'room_closed', 'room_not_found', 'not_found'};
      if (!closed && !alreadyGone.contains(c.errorCode)) notice = l.leaveOfflineOwner;
    } else {
      final outcome = await c.requestLeave();
      if (outcome == LeaveOutcome.notConfirmed) notice = l.leaveOfflineGuest;
    }
    if (!mounted) return;
    navigator.pop();
    if (notice != null) {
      messenger.showSnackBar(SnackBar(
        key: const Key('leave_offline_notice'),
        content: Text(notice),
        duration: const Duration(seconds: 8),
      ));
    }
  }

  /// Sohbetteyken gelen adayların onay sayfası. Owner karar verdikçe liste küçülür;
  /// son aday da karara bağlanınca sayfa kendini kapatır (boş sayfada bırakmaz).
  void _openApprovalSheet(SessionController c) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Tg.paper,
      builder: (sheetCtx) => AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final pending = c.pendingCandidates;
          if (pending.isEmpty) {
            // Karar verilen son adaydan sonra kendiliğinden kapan.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (Navigator.of(sheetCtx).canPop()) Navigator.of(sheetCtx).pop();
            });
            return const SizedBox(height: 1);
          }
          return CandidateApprovalSheet(
            candidates: pending,
            onApprove: (id) => unawaited(_decide(c, () => c.approveCandidate(id))),
            onReject: (id) => unawaited(_decide(c, () => c.rejectCandidate(id))),
          );
        },
      ),
    );
  }

  /// Play UGC — bildir (e-posta taslağı), engelle (yerel), odadan çıkar (owner, REST).
  ModerationFlow _moderationFlow(
      SessionController c, String Function(String id) memberLabel) {
    return ModerationFlow(
      isOwner: widget.isOwner,
      roomId: c.roomId,
      labelFor: memberLabel,
      isBlocked: c.isBlocked,
      composeEmail: _links.composeEmail,
      onBlock: c.blockMember,
      onRemove: (id) async {
        final ok = await c.removeMember(id);
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(friendlyError(
                AppLocalizations.of(context), c.errorCode ?? 'remove_failed')),
          ));
        }
        return ok;
      },
    );
  }

  void _openSafetyNumber() {
    final sn = widget.controller.safetyNumber;
    if (sn == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SecureScreen(
          child: SafetyNumberScreen(
            safetyNumber: sn,
            onMarkVerified: () {
              widget.controller.markVerified();
              Navigator.of(context).maybePop();
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final phase = widget.controller.phase;
        // GERİ TUŞU: aktif lobi/sohbetten sessizce düşmek oda sahibinin odayı (ve
        // misafirin konuşmayı) habersizce kaybetmesi demekti. Artık sistem geri tuşu ve
        // AppBar geri oku (maybePop) aynı onay akışına gider.
        return PopScope(
          canPop: !_needsLeaveConfirm(phase),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_confirmLeave());
          },
          child: Stack(
            children: [
              Positioned.fill(child: _buildPhase(context)),
              if (_leaving) ...[
                const Positioned.fill(
                  child: ModalBarrier(dismissible: false, color: Color(0x33000000)),
                ),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: LinearProgressIndicator(
                        key: Key('leaving_progress'), color: Tg.brand, minHeight: 3),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildPhase(BuildContext context) {
    final c = widget.controller;
    final l = AppLocalizations.of(context);
    switch (c.phase) {
      case SessionPhase.active:
        // Çağrı sinyallerini kaçırmamak için denetleyici aktif oturumla kurulur
        // (gelen çağrılar butonsuz da çalmalı).
        _ensureCallController();
        // Faz 6.19: kapasite HER ZAMAN 100; özellikler ANLIK katılımcı sayısına göre.
        //  - Şu an tam 2 kişi (peerCount==1) → 1:1: sesli/görüntülü arama + view-once açık.
        //  - 3+ kişi (peerCount>1) → grup: gönderen etiketi, arama/medya gizli.
        final isGroup = c.peerCount > 1;
        String memberLabel(String id) {
          final short = id.replaceFirst('m_', '');
          return l.commonMemberLabel(
              short.length > 4 ? short.substring(0, 4) : short);
        }

        final msgs = c.messages
            .map((m) => ChatMessage(
                  m.text,
                  m.mine,
                  ts: m.ts,
                  senderLabel:
                      isGroup && !m.mine ? memberLabel(m.senderId) : null,
                  senderId: m.mine ? null : m.senderId,
                  cid: m.cid,
                  delivery: m.delivery,
                  deliveredCount: m.deliveredCount,
                  failure: m.failure,
                ))
            .toList(growable: false);
        final moderation = _moderationFlow(c, memberLabel);
        // Hassas sohbet ekranı FLAG_SECURE altında.
        //
        // ONAY ŞERİDİ: Owner sohbete geçtikten sonra lobi ekranından çıkmış olur.
        // Grup odasında sonradan katılmak isteyen birini görebileceği başka yer YOK —
        // aday sunucuda bekler, owner haberdar olmazdı. Şerit sohbeti kesmeden uyarır.
        return SecureScreen(
          child: Column(
            children: [
              Expanded(
                // 2.7: alt sistem inseti (hareket çubuğu) aşağıdaki düğmelere aittir;
                // sohbet ekranı onu bir daha uygulamaz (yazma alanı altında boşluk kalmaz).
                child: MediaQuery.removePadding(
                  context: context,
                  removeBottom: true,
                  child: ZeroTraceChatScreen(
            messages: msgs,
            trustStatus: c.trust,
            // 2.5: reddedilirse (bağlı değil) composer metni KORUR ve neden söylenir;
            // kabul edilirse metin baloncukta yaşar (iletilemezse oradan yeniden denenir).
            onSend: (t) => _sendText(c, t),
            onRetry: (cid) => unawaited(_retryText(c, cid)),
            onOpenSafetyNumber: _openSafetyNumber,
            incomingMedia: c.pendingMedia,
            outgoingMedia: c.outgoingMedia,
            onOpenMedia: (m) => unawaited(_openMedia(m)),
            // Faz 6.24: view-once medya GRUPTA da açık. Blob tek anahtarla
            // şifrelenir, anahtar zarfı sender-key ile bir kez yayınlanır.
            // Medya, alıcıların hepsi açınca silinir; açmayan kalırsa TTL'de.
            onAttach: () => unawaited(_attachMedia()),
            // ÇAĞRI: 1:1 ve grup AYNI mesh yoludur — kapı yok. Kapasite çağrı
            // kurulurken CallRoster tarafından uygulanır (sesli 6 / görüntülü 4);
            // sınırı aşan kişi sessizce yutulmaz, 'busy' ile dürüstçe reddedilir.
            onVoiceCall: c.callSocket != null
                ? () => unawaited(_startCall(CallMediaKind.audio))
                : null,
            onVideoCall: c.callSocket != null
                ? () => unawaited(_startCall(CallMediaKind.video))
                : null,
            // Play UGC: gelen mesaja uzun bas → bildir / engelle / (owner) çıkar.
            onSenderActions: moderation.open,
            directPeerId: c.peerCount == 1 ? c.peerIds.first : null,
            blockedCount: c.blockedPeerCount,
                  ),
                ),
              ),
              // 2.7 — alt kontroller SafeArea İÇİNDE: "Odayı kapat" hareket çubuğunun /
              // 3 düğmeli gezinme çubuğunun altına girmez (cihaz testi bulgusu).
              SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
              // ONAY ŞERİDİ EN ALTTA: karar düğmeleri başparmakla rahat
              // ulaşılan bölgede olmalı. Üstteyken tek elle basmak zordu ve
              // onaylamak üç adım sürüyordu (cihaz testi bulgusu).
              if (widget.isOwner)
                PendingApprovalBanner(
                  count: c.pendingCandidates.length,
                  onTap: () => _openApprovalSheet(c),
                  // Tek aday varsa sayfa hiç açılmaz — yerinde karar.
                  onApproveFirst: c.pendingCandidates.length == 1
                      ? () => unawaited(_decide(
                          c,
                          () => c.approveCandidate(
                              c.pendingCandidates.first.candidateId)))
                      : null,
                  onRejectFirst: c.pendingCandidates.length == 1
                      ? () => unawaited(_decide(
                          c,
                          () => c.rejectCandidate(
                              c.pendingCandidates.first.candidateId)))
                      : null,
                ),
              // ODAYI KAPAT — yalnız owner. Odanın kapanması artık kullanıcının
              // AÇIK kararıdır; uygulamayı arka plana atmak oda kapatmaz.
              if (widget.isOwner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Tg.s20, Tg.s8, Tg.s20, Tg.s12),
                  child: TgSecondaryButton(
                    key: const Key('close_room_button'),
                    label: l.closeRoomButton,
                    icon: Icons.lock_outline_rounded,
                    foreground: Tg.alert,
                    borderColor: Tg.alert.withValues(alpha: 0.45),
                    onPressed: () => unawaited(_confirmCloseRoom(c)),
                  ),
                ),
              // ODADAN ÇIK — misafir. Geri tuşu dışında GÖRÜNÜR bir çıkış yolu;
              // owner'ın kapat düğmesiyle aynı yer ve dil (onay akışı ortak).
              if (!widget.isOwner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      Tg.s20, Tg.s8, Tg.s20, Tg.s12),
                  child: TgSecondaryButton(
                    key: const Key('leave_room_button'),
                    label: l.leaveRoomButton,
                    icon: Icons.logout_rounded,
                    foreground: Tg.alert,
                    borderColor: Tg.alert.withValues(alpha: 0.45),
                    onPressed: () => unawaited(_confirmLeave()),
                  ),
                ),
                  ],
                ),
              ),
            ],
          ),
        );
      case SessionPhase.closed:
        return WipeSummaryScreen(
          reason: c.errorCode ?? 'ended',
          onHome: () => Navigator.of(context).popUntil((r) => r.isFirst),
        );
      case SessionPhase.error:
        return SessionErrorScreen(
          code: c.errorCode ?? 'unknown',
          onHome: () => Navigator.of(context).popUntil((r) => r.isFirst),
        );
      case SessionPhase.idle:
      case SessionPhase.joining:
      case SessionPhase.waiting:
      case SessionPhase.connecting:
      case SessionPhase.exchangingKeys:
        // Bağlantı/onay bekleme. Owner davet token'ını görür (paylaşmak için); token hassas
        // olduğundan ekran FLAG_SECURE altında (screenshot engellenir, app-switcher gizlenir).
        return SecureScreen(
          child: WaitingLobby(
            isOwner: widget.isOwner,
            shareToken: widget.shareToken,
            // QR de paylaşılan linkle AYNI https linkini taşır: sistem kamerasıyla
            // taranınca uygulama (kuruluysa) ya da davet sayfası açılır.
            shareQr: widget.shareToken == null
                ? widget.shareQr
                : buildInviteLink(widget.shareToken!),
            onShare: widget.shareToken == null
                ? null
                : () => unawaited(_shareInvite(widget.shareToken!)),
            statusLabel:
                _statusLabel(l, c.phase, widget.isOwner, c.peerConnected),
            // Davet metni kapasiteye göre kurulur (grup odasında token çok kullanımlıdır).
            maxMembers: c.maxMembers,
            // ONAY KAPISI — karar owner'ındır; otomatik onay YOK.
            pendingCandidates: c.pendingCandidates,
            onApproveCandidate: (id) =>
                unawaited(_decide(c, () => c.approveCandidate(id))),
            onRejectCandidate: (id) =>
                unawaited(_decide(c, () => c.rejectCandidate(id))),
            // Açık çıkış TEK onay akışından geçer (geri tuşuyla aynı). Owner için
            // çıkmak odayı kapatır; misafir için leave (onay bekliyorsa yalnız yerel).
            onExit: () => unawaited(_confirmLeave()),
            showNotificationPrompt: _showNotificationPrompt,
            onAllowNotifications: () => unawaited(_allowNotifications()),
            onDismissNotifications: () => unawaited(_dismissNotifications()),
          ),
        );
    }
  }
}

/// Oturum hata ekranı — dost mesaj + ana sayfaya dönüş CTA'sı (dev "code" dökümü değil).
class SessionErrorScreen extends StatelessWidget {
  const SessionErrorScreen({super.key, required this.code, required this.onHome});
  final String code;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tg.paper,
      appBar: AppBar(
        backgroundColor: Tg.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(l.sessionTitle,
            style: const TextStyle(
                fontFamily: Tg.fontDisplay,
                color: Tg.ink,
                fontSize: 18,
                fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Tg.s24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                  child: TgIconBox(Icons.error_outline_rounded,
                      color: Tg.alert, size: 56)),
              const SizedBox(height: Tg.s20),
              Text(friendlyError(l, code),
                  key: const Key('error_message'),
                  style: Tg.title,
                  textAlign: TextAlign.center),
              const SizedBox(height: Tg.s8),
              Text(
                l.sessionErrorNote,
                style: Tg.caption,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Tg.s24),
              TgPrimaryButton(
                key: const Key('error_home_button'),
                label: l.commonBackHome,
                icon: Icons.home_rounded,
                onPressed: onHome,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dürüst transport rozeti: LOCAL PILOT (production değil) / CANLI backend / DEMO (ağsız).
class _TransportBadge extends StatelessWidget {
  const _TransportBadge({
    required this.isLive,
    required this.isLocalPilot,
    required this.host,
  });
  final bool isLive;
  final bool isLocalPilot;
  final String host;

  @override
  Widget build(BuildContext context) {
    // LOCAL PILOT: production CANLI rozetiyle KARIŞTIRILMAZ (dürüstlük: production değil).
    // Swiss Vault: "beklemede/production değil" bir durum → gold (yeşil/mor YOK).
    // Canlı bağlı bir bilgi satırı → nötr mürekkep. Kırmızı burada KULLANILMAZ
    // (brand sınır çizer, alert yalnız tam-genişlik uyarı bandına aittir).
    final l = AppLocalizations.of(context);
    final Color color;
    final String label;
    final IconData icon;
    if (isLocalPilot) {
      color = Tg.gold; // kağıt üstünde bekleme/uyarı tonu
      label = l.badgeLocalPilot;
      icon = Icons.science_outlined;
    } else if (isLive) {
      color = Tg.inkMuted; // nötr bilgi — durum rengi değil
      label = l.badgeLive(host);
      icon = Icons.cloud_done_outlined;
    } else {
      color = Tg.gold; // DEMO: backend yok → gold (nötr/uyarı)
      label = l.badgeDemo;
      icon = Icons.cloud_off_outlined;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontFamily: Tg.fontBody,
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
