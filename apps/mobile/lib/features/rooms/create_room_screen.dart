import 'package:flutter/material.dart';
import '../../core/api/http_token_gate_api.dart' show ApiException;
import '../../core/api/token_gate_api.dart';
import '../../core/safe_log.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/friendly_error.dart';
import '../../ui/visual_kit.dart';

/// Owner'ın oda kurarken seçtiği politikalar.
/// DECISION_2026-08-16_NO_TIME_LIMITS.md — oda/davet SÜRESİ KALDIRILDI.
/// Geriye tek kısıt kaldı: kişi sayısı (elle girilir). Süreli mesaj opsiyonel kalır.
class RoomPolicySelection {
  /// Odaya kabul edilecek toplam kişi sayısı (owner dahil). Elle girilir; 2..100.
  final int maxMembers;

  /// Süreli mesaj (null = kapalı). Oda süresiyle İLGİSİ YOKTUR.
  final int? messageTtlSec;

  const RoomPolicySelection({required this.maxMembers, this.messageTtlSec});
}

/// Owner Zero-Trace oda oluşturma — premium Tg sunumu. Token/QR BİR KEZ gösterilir.
/// (Canlı akışta token bekleme lobisinde gösterilir; buradaki sonuç görünümü
/// demo/mock akışının yedeğidir.)
class CreateRoomScreen extends StatefulWidget {
  final TokenGateApi api;
  final Future<String> Function()
      ownerPublicKey; // RETAIN edilen owner identity pub
  // Oda oluşturulunca çağrılır (owner JWT + roomId ile connect→chat akışını başlatmak için).
  final void Function(CreateRoomResult result, RoomPolicySelection policy)?
      onCreated;
  const CreateRoomScreen({
    super.key,
    required this.api,
    required this.ownerPublicKey,
    this.onCreated,
  });

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  CreateRoomResult? _result;
  bool _busy = false;

  /// Süreli mesaj seçenekleri (saniye → yerelleştirilmiş etiket). Oda süresiyle ilgisi yok.
  static List<(int, String)> _msgTtls(AppLocalizations l) => [
        (0, l.createRoomTtlOff),
        (30, l.createRoomTtlSeconds(30)),
        (60, l.createRoomTtlMinutes(1)),
        (300, l.createRoomTtlMinutes(5)),
      ];

  /// Kapasitede alt sınır 2 (birebir).
  static const int _minMembers = 2;

  /// Üst sınır — sunucunun ROOM_MAX_MEMBERS'ı (apps/api rooms/dto.ts) ile AYNI. İstemci
  /// önceden uygular; aksi halde owner jenerik bir sunucu hatası görürdü.
  static const int maxMembers = 100;

  final _membersCtl = TextEditingController(text: '2');
  int _msgTtlSec = 0; // 0 = kapalı
  String? _membersError;

  /// Son oluşturma denemesinin İÇERİKSİZ hata kodu (null = hata yok). Mesaj build'de
  /// kullanıcının dilinde çözülür ([friendlyError]); ham istisna asla gösterilmez.
  String? _createErrorCode;

  @override
  void dispose() {
    _membersCtl.dispose();
    super.dispose();
  }

  /// Elle girilen kişi sayısını doğrular: (sayı, null) ya da (null, hata mesajı).
  (int?, String?) _validatedMembers(AppLocalizations l) {
    final n = int.tryParse(_membersCtl.text.trim());
    if (n == null || n < _minMembers) return (null, l.createRoomMembersError(_minMembers));
    if (n > maxMembers) return (null, l.createRoomMembersMaxError(maxMembers));
    return (n, null);
  }

  Future<void> _create() async {
    final (members, membersError) = _validatedMembers(AppLocalizations.of(context));
    if (members == null) {
      setState(() => _membersError = membersError);
      return;
    }
    setState(() {
      _membersError = null;
      _createErrorCode = null;
      _busy = true;
    });
    final CreateRoomResult r;
    try {
      final pub = await widget.ownerPublicKey();
      r = await widget.api.createRoom(
        mode: 'zero_trace',
        ownerPublicKey: pub,
        maxMembers: members,
      );
    } on ApiException catch (e) {
      // Çevrimdışı/TLS → 'network', zaman aşımı → 'timeout' (HttpRestTransport).
      _fail(e.serverCode ?? e.code);
      return;
    } on Object catch (e) {
      // Beklenmeyen hata — yükleniyor durumunda TAKILI KALINMAZ. Yalnız tür loglanır.
      SafeLog.event('create_room_failed', {'type': e.runtimeType.toString()});
      _fail('unknown');
      return;
    }
    if (!mounted) return;
    setState(() {
      _result = r;
      _busy = false;
    });
    widget.onCreated?.call(
      r,
      RoomPolicySelection(
        maxMembers: members,
        messageTtlSec: _msgTtlSec > 0 ? _msgTtlSec : null,
      ),
    );
  }

  void _fail(String code) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _createErrorCode = code;
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final l = AppLocalizations.of(context);
    // Giriş görünümünde başlık gövdedeki H1'dir; app bar'da tekrar edilmez.
    return PaperScaffold(
      title: r == null ? '' : l.createRoomTitle,
      child: r != null
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s20),
              child: _created(l, r),
            )
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding:
                        const EdgeInsets.fromLTRB(Tg.s20, 0, Tg.s20, Tg.s20),
                    child: _intro(l),
                  ),
                ),
                // Sabit alt CTA (güvenlik-numarası ekranıyla aynı desen):
                // "Oda oluştur" kaydırmadan erişilebilir.
                _BottomActionBar(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_createErrorCode != null && !_busy) ...[
                        _CreateErrorNote(
                          message: friendlyError(l, _createErrorCode!),
                          headline: l.createRoomFailed,
                          retryLabel: l.commonRetry,
                          onRetry: _create,
                        ),
                        const SizedBox(height: Tg.s12),
                      ],
                      _busy
                          ? const Center(
                              child: SizedBox(
                                height: 50,
                                child: Center(
                                  child: CircularProgressIndicator(color: Tg.brand),
                                ),
                              ),
                            )
                          : TgPrimaryButton(
                              key: const Key('create_button'),
                              label: l.createRoomButton,
                              icon: Icons.lock_rounded,
                              onPressed: _create,
                            ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _intro(AppLocalizations l) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.createRoomTitle, style: Tg.display),
          const SizedBox(height: Tg.s8),
          Text(
            l.createRoomIntro,
            style: Tg.body,
          ),
          const SizedBox(height: Tg.s24),
          PaperCard(
            color: Tg.paperAlt,
            shadow: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FeatureRow(
                    Icons.lock_outline_rounded,
                    l.createRoomFeatureE2eeTitle,
                    l.createRoomFeatureE2eeDetail),
                const SizedBox(height: 14),
                // G1: eski "İz bırakmaz" başlığı dürüstlük çizgisine aykırıydı
                // (l10n_test yasak ifade listesi) → "Geçici mesajlar".
                _FeatureRow(
                    Icons.visibility_off_outlined,
                    l.createRoomFeatureEphemeralTitle,
                    l.createRoomFeatureEphemeralDetail),
                const SizedBox(height: 14),
                _FeatureRow(
                    Icons.vpn_key_outlined,
                    l.createRoomFeatureApprovalTitle,
                    l.createRoomFeatureApprovalDetail),
              ],
            ),
          ),
          const SizedBox(height: Tg.s20),
          // ── Kişi sayısı: TEK kısıt, elle girilir (üst sınır yok) ──
          TgSectionLabel(l.createRoomSectionMembers),
          const SizedBox(height: Tg.s12),
          PaperCard(
            shadow: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.groups_outlined,
                        size: 18, color: Tg.inkMuted),
                    const SizedBox(width: 8),
                    Text(l.createRoomMembersQuestion,
                        style: const TextStyle(
                            color: Tg.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  l.createRoomMembersHelp,
                  style: Tg.caption,
                ),
                const SizedBox(height: Tg.s12),
                TextField(
                  key: const Key('max_members_field'),
                  controller: _membersCtl,
                  keyboardType: TextInputType.number,
                  style: Tg.mono.copyWith(fontSize: 16, color: Tg.ink),
                  decoration: InputDecoration(
                    hintText: l.createRoomMembersHint,
                    errorText: _membersError,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: Tg.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide:
                          BorderSide(color: Tg.brand.withValues(alpha: 0.45)),
                    ),
                  ),
                  onChanged: (_) {
                    if (_membersError != null) {
                      setState(() => _membersError = null);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: Tg.s20),
          TgSectionLabel(l.createRoomSectionMessages),
          const SizedBox(height: Tg.s12),
          PaperCard(
            shadow: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TtlPicker(
                  key: const Key('msg_ttl_picker'),
                  icon: Icons.hourglass_bottom_rounded,
                  label: l.createRoomTimedMessages,
                  detail: l.createRoomTimedMessagesDetail,
                  options: _msgTtls(l),
                  value: _msgTtlSec,
                  onChanged: (v) => setState(() => _msgTtlSec = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: Tg.s16),
          TgHonestyNote(l.createRoomCaptureNote),
        ],
      );

  Widget _created(AppLocalizations l, CreateRoomResult r) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Tg.s8),
          TgBanner(
            icon: Icons.check_circle_rounded,
            label: l.commonRoomCreated,
            color: Tg.ok,
            sub: l.createRoomTokenShownOnce,
          ),
          const SizedBox(height: Tg.s16),
          // Davet kodu kartı — lobideki kod kartıyla aynı dil (marka tonlu
          // çerçeve; kartın dışındaki sol çizgi kaldırıldı).
          PaperCard(
            borderColor: Tg.brand.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.vpn_key_rounded,
                        size: 18, color: Tg.brand),
                    const SizedBox(width: 8),
                    TgSectionLabel(l.createRoomTokenLabel),
                  ],
                ),
                const SizedBox(height: Tg.s12),
                SelectableText(
                  r.token,
                  key: const Key('token_value'),
                  style: Tg.mono.copyWith(
                      fontSize: 17,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: Tg.ink),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: Tg.s12),
          TgHonestyNote(l.createRoomTokenNote),
        ],
      );
}

/// Süre seçici satırı: etiket + açıklama + tek-seçim chip'leri.
class _TtlPicker extends StatelessWidget {
  const _TtlPicker({
    super.key,
    required this.icon,
    required this.label,
    required this.detail,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String label;
  final String detail;
  final List<(int, String)> options;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: Tg.inkMuted),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    color: Tg.ink, fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 3),
        Text(detail, style: Tg.caption),
        const SizedBox(height: Tg.s8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (sec, lbl) in options)
              Semantics(
                button: true,
                selected: sec == value,
                child: InkWell(
                  // Dilden bağımsız anahtar (G1): etiket yerel ayara göre değişir.
                  key: Key('ttl_$sec'),
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onChanged(sec),
                  child: Container(
                    // ≥48dp dokunma alanı (erişilebilirlik).
                    constraints:
                        const BoxConstraints(minHeight: 48, minWidth: 56),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: sec == value
                          ? Tg.brand.withValues(alpha: 0.10)
                          : Tg.paper,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                          color: sec == value
                              ? Tg.brand.withValues(alpha: 0.45)
                              : Tg.hairline),
                    ),
                    // Column(min): genişlik metne sarılır, yükseklik 48'e
                    // tamamlanır ve metin dikeyde ortalanır.
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(lbl,
                            style: TextStyle(
                              color: sec == value ? Tg.brand : Tg.inkMuted,
                              fontSize: 13,
                              fontWeight: sec == value
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            )),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow(this.icon, this.label, this.detail);
  final IconData icon;
  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Tg.brand),
        const SizedBox(width: Tg.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Tg.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 1),
              Text(detail, style: Tg.caption),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sabit alt eylem çubuğu — kağıt zemin + üst hairline (güvenlik-numarası
/// ekranıyla aynı desen).
class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s12, Tg.s20, Tg.s16),
      decoration: const BoxDecoration(
        color: Tg.paper,
        border: Border(top: BorderSide(color: Tg.hairline)),
      ),
      child: child,
    );
  }
}

/// Oda oluşturulamadı notu — eylem çubuğunun hemen üstünde, başparmak bölgesinde.
/// Hata kırmızısı yalnız ikon/başlıkta; gövde mürekkep tonunda (alarm değil, bilgi).
class _CreateErrorNote extends StatelessWidget {
  const _CreateErrorNote({
    required this.message,
    required this.headline,
    required this.retryLabel,
    required this.onRetry,
  });
  final String message;
  final String headline;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('create_error'),
      padding: const EdgeInsets.fromLTRB(Tg.s12, Tg.s12, Tg.s8, Tg.s12),
      decoration: BoxDecoration(
        color: Tg.alert.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Tg.alert.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.wifi_off_rounded, size: 18, color: Tg.alert),
          ),
          const SizedBox(width: Tg.s8),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(headline,
                      style: const TextStyle(
                          fontFamily: Tg.fontBody,
                          color: Tg.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(message, style: Tg.caption),
                ],
              ),
            ),
          ),
          TextButton(
            key: const Key('create_retry'),
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: Tg.brand,
              minimumSize: const Size(48, 40),
            ),
            child: Text(retryLabel,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
