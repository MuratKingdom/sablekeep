import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Guest token ile odaya giriş ekranı — Swiss Vault KAĞIT katmanı.
/// Açık, editöryel "gizli-evrak" dili. Token API'ye gider; gateway'e GİTMEZ.
class JoinRoomScreen extends StatefulWidget {
  final void Function(String token) onJoin;
  const JoinRoomScreen({super.key, required this.onJoin});

  @override
  State<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends State<JoinRoomScreen> {
  final _controller = TextEditingController();
  String? _error;

  void _submit() {
    final token = _controller.text.trim();
    final l = AppLocalizations.of(context);
    if (token.isEmpty) {
      setState(() => _error = l.joinErrorEmpty);
      return;
    }
    if (!token.startsWith('tg_')) {
      setState(() => _error = l.joinErrorPrefix);
      return;
    }
    setState(() => _error = null);
    widget.onJoin(token);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    _controller.text = text;
    setState(() => _error = null);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final l = AppLocalizations.of(context);
    return PaperScaffold(
      title: l.joinTitle,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Tg.s20, Tg.s8, Tg.s20, Tg.s20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Tg.s8),
            // Align: stretch kolonunda ikon kutusunun tam genişliğe
            // yayılmasını önler.
            const Align(
              alignment: Alignment.centerLeft,
              child: TgIconBox(Icons.shield_outlined, size: 52),
            ),
            const SizedBox(height: Tg.s16),
            Text(l.joinHeading, style: Tg.display),
            const SizedBox(height: Tg.s8),
            Text(
              l.joinIntro,
              style: Tg.body,
            ),
            const SizedBox(height: Tg.s24),
            TgSectionLabel(l.joinSectionToken),
            const SizedBox(height: Tg.s8),
            // Token girişi — hata durumunda ince gold/danger çizgi ile
            // işaretlenir; tam-genişlik uyarı bandı DEĞİL (o yalnız TgAlertSlab).
            Container(
              padding: const EdgeInsets.symmetric(horizontal: Tg.s16),
              decoration: BoxDecoration(
                color: Tg.paperAlt,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: error != null ? Tg.gold : Tg.hairline,
                  width: error != null ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.vpn_key_rounded,
                      color: Tg.inkFaint, size: 18),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const Key('token_field'),
                      controller: _controller,
                      autocorrect: false,
                      style: Tg.mono.copyWith(fontSize: 14.5, color: Tg.ink),
                      cursorColor: Tg.brand,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: const InputDecoration(
                        hintText: 'tg_...',
                        hintStyle:
                            TextStyle(color: Tg.inkFaint, fontSize: 14.5),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('paste_button'),
                    icon: const Icon(Icons.content_paste_rounded,
                        color: Tg.inkFaint, size: 19),
                    tooltip: l.joinPaste,
                    onPressed: _paste,
                  ),
                ],
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: Tg.s8),
              Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 14, color: Tg.goldInk),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      error,
                      style: const TextStyle(
                        color: Tg.goldInk,
                        fontFamily: Tg.fontBody,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: Tg.s24),
            // "Kodunuz nasıl kullanılır" bağlam kartı — kağıt yüzey.
            PaperCard(
              color: Tg.paperAlt,
              shadow: false,
              padding: const EdgeInsets.all(Tg.s16),
              child: Row(
                children: [
                  const TgIconBox(Icons.login_rounded, size: 36),
                  const SizedBox(width: Tg.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.joinGatewayTitle,
                          style: const TextStyle(
                            color: Tg.ink,
                            fontFamily: Tg.fontDisplay,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          l.joinGatewayBody,
                          style: const TextStyle(
                            color: Tg.inkMuted,
                            fontFamily: Tg.fontBody,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Tg.s12),
            TgHonestyNote(l.joinHonestyNote),
            const SizedBox(height: Tg.s16),
            TgPrimaryButton(
              key: const Key('join_button'),
              label: l.joinButton,
              icon: Icons.lock_rounded,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
