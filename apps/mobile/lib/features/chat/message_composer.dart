import 'dart:async';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';

/// Gönder geri çağırımı. Sonuç (senkron ya da Future) TAM OLARAK `false` ise gönderim
/// REDDEDİLDİ (bağlı değil / kimlik değişti): metin kutuda KALIR. Başka her sonuç (`true`,
/// eski `void` geri çağırımlar) kabul sayılır ve kutu temizlenir — metin artık giden
/// baloncukta yaşar; iletilemezse oradan yeniden denenir.
/// Tip bilerek `FutureOr<void>`: `Future<bool> Function(String)` da `(_) {}` da atanabilir.
typedef ComposerSend = FutureOr<void> Function(String text);

/// Mesaj yazma çubuğu. onSend → plaintext CLIENT'ta encrypt edilip envelope olarak gönderilir.
/// KASA sunum (Swiss Vault): koyu grafit alan + brand dolu gönder butonu + dürüstlük notu.
/// [onAttach] verilirse "+" (view-once medya gönder) butonu görünür.
class MessageComposer extends StatefulWidget {
  final ComposerSend onSend;
  final VoidCallback? onAttach;
  const MessageComposer({super.key, required this.onSend, this.onAttach});

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  final _controller = TextEditingController();

  Future<void> _send() async {
    final t = _controller.text.trim();
    if (t.isEmpty) return;
    final Object? accepted = await (widget.onSend(t) as FutureOr<Object?>);
    if (accepted == false || !mounted) return; // reddedildi → metin kaybolmasın
    // Beklerken kullanıcı yeni bir şey yazdıysa onu silme.
    if (_controller.text.trim() == t) _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: Tg.vaultBg,
        border: Border(top: BorderSide(color: Tg.vaultBorder)),
      ),
      padding: const EdgeInsets.fromLTRB(Tg.s16, 10, Tg.s16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (widget.onAttach != null) ...[
                IconButton(
                  key: const Key('attach_button'),
                  onPressed: widget.onAttach,
                  tooltip: l.composerAttach,
                  style: IconButton.styleFrom(
                    backgroundColor: Tg.vaultSurfaceAlt,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.add_rounded,
                      color: Tg.vaultInkMuted),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Tg.s16),
                  decoration: BoxDecoration(
                    color: Tg.vaultSurface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Tg.vaultBorder),
                  ),
                  child: TextField(
                    key: const Key('composer_field'),
                    controller: _controller,
                    style: const TextStyle(
                        color: Tg.vaultInk, fontSize: 14.5),
                    cursorColor: Tg.brand,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: l.composerHint,
                      hintStyle: const
                          TextStyle(color: Tg.vaultInkMuted, fontSize: 14.5),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 46,
                height: 46,
                child: IconButton(
                  key: const Key('send_button'),
                  onPressed: _send,
                  style: IconButton.styleFrom(
                    backgroundColor: Tg.brand,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.send_rounded,
                      color: Tg.onBrand, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TgHonestyNote(l.composerHonesty),
        ],
      ),
    );
  }
}
