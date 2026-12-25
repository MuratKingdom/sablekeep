import 'package:flutter/material.dart';

import '../../core/moderation/report_composer.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';
import '../chat/message_bubble.dart';
import 'vault_sheet_frame.dart';

/// Listede gösterilecek en fazla mesaj (sayfa yönetilebilir kalsın). Rapora giren
/// üst sınır ayrıca [kReportMaxMessages]'tır.
const int _kListedMessages = 50;

/// Bildirim sayfası: sebep + kanıt seçimi + not → [ReportDraft] ile kapanır.
///
/// İLKE: rapor yalnız bildirenin İŞARETLEDİĞİ mesajları taşır. Basılan mesaj ön-seçili,
/// diğerleri değil — kullanıcı bilinçli olarak eklemedikçe hiçbir şey gitmez.
class ReportSheet extends StatefulWidget {
  const ReportSheet({
    super.key,
    required this.memberLabel,
    required this.roomId,
    required this.messages,
    this.pressed,
    this.mediaFlagged = false,
  });

  final String memberLabel;
  final String roomId;

  /// Bu kişiden gelen mesajlar, KRONOLOJİK (eskiden yeniye).
  final List<ChatMessage> messages;
  final ChatMessage? pressed;
  final bool mediaFlagged;

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  ReportReason? _reason;
  late final Set<int> _selected;
  final TextEditingController _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final i = widget.pressed == null ? -1 : widget.messages.indexOf(widget.pressed!);
    _selected = {if (i >= 0) i};
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reason;
    if (reason == null) return;
    final ordered = _selected.toList()..sort();
    Navigator.of(context).pop(ReportDraft(
      reason: reason,
      roomId: widget.roomId,
      memberLabel: widget.memberLabel,
      note: _note.text,
      mediaFlagged: widget.mediaFlagged,
      messages: [
        for (final i in ordered)
          ReportedMessage(
            senderLabel: widget.memberLabel,
            text: widget.messages[i].text,
            ts: widget.messages[i].ts,
          ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
        child: VaultSheetFrame(
          key: const Key('report_sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(l),
              const Divider(height: 1, color: Tg.vaultBorder),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: Tg.s16),
                  children: [
                    _SectionHeading(l.reportReasonHeading),
                    _reasons(l),
                    if (_reason == ReportReason.childSafety)
                      _Note(icon: Icons.emergency_outlined, text: l.reportChildSafetyNote),
                    _SectionHeading(l.reportMessagesHeading),
                    ..._messageRows(l),
                    if (widget.mediaFlagged)
                      _Note(icon: Icons.visibility_outlined, text: l.reportMediaFlag),
                    if (_selected.length > kReportMaxMessages)
                      _Note(
                          icon: Icons.info_outline_rounded,
                          text: l.reportMessagesCap(kReportMaxMessages)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s16, Tg.s24, 0),
                      child: TextField(
                        key: const Key('report_note'),
                        controller: _note,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: kReportMaxNoteChars,
                        style: const TextStyle(
                            fontFamily: Tg.fontBody, color: Tg.vaultInk, fontSize: 14.5),
                        cursorColor: Tg.goldVault,
                        decoration: InputDecoration(
                          labelText: l.reportNoteLabel,
                          labelStyle: const TextStyle(color: Tg.vaultInkMuted),
                          counterStyle: const TextStyle(color: Tg.vaultInkMuted),
                          filled: true,
                          fillColor: Tg.vaultBg,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Tg.vaultBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Tg.goldVault),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _footer(l),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(AppLocalizations l) => Padding(
        padding: const EdgeInsets.fromLTRB(Tg.s24, 0, Tg.s8, Tg.s8),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(l.reportTitle(widget.memberLabel),
                    style: Tg.title.copyWith(color: Tg.vaultInk, fontSize: 19)),
              ),
            ),
            IconButton(
              tooltip: l.commonCancel,
              icon: const Icon(Icons.close_rounded, color: Tg.vaultInkMuted),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );

  Widget _reasons(AppLocalizations l) {
    final labels = {
      ReportReason.spamOrScam: l.reportReasonSpam,
      ReportReason.harassmentOrThreats: l.reportReasonHarassment,
      ReportReason.illegalContent: l.reportReasonIllegal,
      ReportReason.childSafety: l.reportReasonChildSafety,
      ReportReason.somethingElse: l.reportReasonOther,
    };
    return RadioGroup<ReportReason>(
      groupValue: _reason,
      onChanged: (r) => setState(() => _reason = r),
      child: Column(
        children: [
          for (final r in ReportReason.values)
            RadioListTile<ReportReason>(
              key: Key('report_reason_${r.key}'),
              value: r,
              dense: true,
              activeColor: Tg.goldVault,
              contentPadding: const EdgeInsets.symmetric(horizontal: Tg.s12),
              title: Text(labels[r]!,
                  style: const TextStyle(
                      fontFamily: Tg.fontBody, fontSize: 14.5, color: Tg.vaultInk)),
            ),
        ],
      ),
    );
  }

  List<Widget> _messageRows(AppLocalizations l) {
    final count = widget.messages.length;
    if (count == 0) return [_Note(icon: Icons.chat_bubble_outline_rounded, text: l.reportMessagesEmpty)];
    final first = count > _kListedMessages ? count - _kListedMessages : 0;
    // En yeni üstte: basılan mesaj çoğunlukla son mesajlardandır.
    return [
      for (var i = count - 1; i >= first; i--)
        CheckboxListTile(
          key: Key('report_msg_$i'),
          value: _selected.contains(i),
          onChanged: (v) => setState(() => v == true ? _selected.add(i) : _selected.remove(i)),
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: Tg.goldVault,
          checkColor: Tg.vaultBg,
          side: const BorderSide(color: Tg.vaultInkMuted, width: 1.5),
          contentPadding: const EdgeInsets.symmetric(horizontal: Tg.s12),
          title: _Quote(widget.messages[i], selected: _selected.contains(i)),
        ),
    ];
  }

  Widget _footer(AppLocalizations l) {
    final ready = _reason != null;
    return Container(
      decoration: const BoxDecoration(
        color: Tg.vaultSurface,
        border: Border(top: BorderSide(color: Tg.vaultBorder)),
      ),
      padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s12, Tg.s24, Tg.s16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.lock_outline_rounded, size: 14, color: Tg.vaultInkMuted),
              ),
              const SizedBox(width: Tg.s8),
              Expanded(
                child: Text(
                  ready ? l.reportHonesty : l.reportPickReason,
                  style: Tg.caption.copyWith(color: Tg.vaultInkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: Tg.s12),
          FilledButton.icon(
            key: const Key('report_send'),
            onPressed: ready ? _submit : null,
            icon: const Icon(Icons.outgoing_mail, size: 18),
            label: Text(l.reportSend),
            style: FilledButton.styleFrom(
              backgroundColor: Tg.brand,
              foregroundColor: Tg.onBrand,
              disabledBackgroundColor: Tg.vaultBorder,
              disabledForegroundColor: Tg.vaultInkMuted,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(
                  fontFamily: Tg.fontBody, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Seçilebilir kanıt: gelen baloncuğun küçültülmüş alıntısı — kullanıcı neyi
/// gönderdiğini sohbetteki haliyle tanır. Seçilince kenar altına döner.
class _Quote extends StatelessWidget {
  const _Quote(this.message, {required this.selected});
  final ChatMessage message;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final ts = message.ts;
    String? time;
    if (ts != null) {
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      time = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: Tg.s4),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      decoration: BoxDecoration(
        color: Tg.vaultBg,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(14),
          topRight: Radius.circular(14),
          bottomRight: Radius.circular(14),
          bottomLeft: Radius.circular(4),
        ),
        border: Border.all(color: selected ? Tg.goldVault : Tg.vaultBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message.text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontFamily: Tg.fontBody, color: Tg.vaultInk, fontSize: 14, height: 1.35)),
          if (time != null) ...[
            const SizedBox(height: 2),
            Text(time, style: const TextStyle(color: Tg.vaultInkMuted, fontSize: 10.5)),
          ],
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s20, Tg.s24, Tg.s4),
        child: Semantics(
          header: true,
          child: Text(text,
              style: const TextStyle(
                  fontFamily: Tg.fontDisplay,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Tg.vaultInk)),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Tg.s24, Tg.s8, Tg.s24, Tg.s4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: Tg.goldVault),
            const SizedBox(width: Tg.s8),
            Expanded(
              child: Text(text, style: Tg.caption.copyWith(color: Tg.vaultInkMuted)),
            ),
          ],
        ),
      );
}
