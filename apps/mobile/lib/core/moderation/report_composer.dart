/// Kullanıcı bildirimi (Play UGC politikası) — saf, platformsuz.
///
/// Sunucu E2EE içeriği OKUYAMAZ; bu yüzden rapor bildiren kişinin KENDİ e-posta
/// uygulamasıyla moderasyon adresine gider ve yalnız onun seçtiği mesajları taşır.
/// Sunucuda hiçbir şey saklanmaz. Gövde İngilizce makine-okunur anahtarlarla kurulur
/// (moderasyon ekibi dil bağımsız ayrıştırabilsin).
library;

/// Moderasyon adresi. Derlemede değiştirilebilir: --dart-define=TG_ABUSE_EMAIL=…
const String kAbuseEmail =
    String.fromEnvironment('TG_ABUSE_EMAIL', defaultValue: 'abuse@sablekeep.com');

/// Rapora en fazla bu kadar (EN YENİ) seçili mesaj girer.
const int kReportMaxMessages = 20;

/// Gövde üst sınırı (kodlanmadan önce). mailto URI'leri bazı e-posta uygulamalarında
/// birkaç KB'ta kesilir; sınır, emoji/Türkçe genişlemesiyle bile güvenli kalır.
const int kReportMaxBodyChars = 1800;

/// Bildirenin notu için üst sınır (gövde bütçesini tek başına tüketmesin).
const int kReportMaxNoteChars = 400;

/// Kırpılan bölümün işareti.
const String kReportTruncatedMarker = '[…truncated]';

const String _disclosure =
    'This report was shared by the reporter from their own device. '
    'Sablekeep cannot read room content; it contains only the messages '
    'the reporter chose to include.';

enum ReportReason {
  spamOrScam('spam_or_scam', 'Spam or scam'),
  harassmentOrThreats('harassment_or_threats', 'Harassment or threats'),
  illegalContent('illegal_content', 'Illegal content'),
  childSafety('child_safety', 'Child safety'),
  somethingElse('something_else', 'Something else');

  const ReportReason(this.key, this.englishLabel);

  /// Makine-okunur anahtar (gövdede).
  final String key;

  /// Konu satırındaki İngilizce etiket.
  final String englishLabel;
}

/// Rapora eklenecek tek mesaj (bildirenin cihazında çözülmüş düz metin).
class ReportedMessage {
  const ReportedMessage({required this.senderLabel, required this.text, this.ts});
  final String senderLabel;
  final String text;
  final int? ts;
}

/// Bildiren kişinin hazırladığı rapor. [messages] KRONOLOJİK (eskiden yeniye) ve
/// YALNIZ işaretlenenlerdir — seçim UI'dadır, burada filtre yapılmaz.
class ReportDraft {
  const ReportDraft({
    required this.reason,
    required this.roomId,
    required this.memberLabel,
    this.messages = const [],
    this.note = '',
    this.mediaFlagged = false,
  });
  final ReportReason reason;
  final String roomId;
  final String memberLabel;
  final List<ReportedMessage> messages;
  final String note;

  /// Rapor bir view-once medya kartından başlatıldıysa (içerik EKLENMEZ).
  final bool mediaFlagged;
}

String buildReportSubject(ReportReason reason) => 'Sablekeep report: ${reason.englishLabel}';

/// Rapor gövdesi ('\n' satır sonlu). Toplam uzunluk [kReportMaxBodyChars]'ı aşmaz;
/// mesajlar sığmazsa EN ESKİLER düşer ve işaret konur. Dipnot asla kırpılmaz.
String buildReportBody(ReportDraft d) {
  final selected = d.messages.length > kReportMaxMessages
      ? d.messages.sublist(d.messages.length - kReportMaxMessages)
      : d.messages;
  final note = _oneLine(d.note.trim());
  final header = StringBuffer()
    ..writeln('Sablekeep user report')
    ..writeln('reason: ${d.reason.key} (${d.reason.englishLabel})')
    ..writeln('room_id: ${d.roomId}')
    ..writeln('reported_member: ${d.memberLabel}');
  if (d.mediaFlagged) {
    header.writeln('reported_media: view-once photo flagged by reporter; contents not included');
  }
  header
    ..writeln('reporter_note: ${note.isEmpty ? '(none)' : _cut(note, kReportMaxNoteChars)}')
    ..writeln('selected_messages: ${selected.length}')
    ..writeln();
  const footer = '\n$_disclosure';

  final lines = selected.map(_formatLine).toList(growable: false);
  final budget = kReportMaxBodyChars - header.length - footer.length;
  final (kept, truncated) = _fitNewestFirst(lines, budget);

  final out = StringBuffer(header.toString());
  if (truncated) out.writeln(kReportTruncatedMarker);
  for (final line in kept.reversed) {
    out.writeln(line);
  }
  // Son mesaj satırının '\n'i footer'ın baştaki '\n'iyle birleşir → tek boş satır.
  return '${out.toString().trimRight()}\n$footer';
}

/// RFC 6068 mailto: boşluk %20 (asla '+'), satır sonu %0D%0A. `Uri(queryParameters:)`
/// form-kodlaması yapar ('+') — bu yüzden elle kurulur.
Uri buildReportMailto(ReportDraft d, {String to = kAbuseEmail}) {
  final subject = Uri.encodeComponent(buildReportSubject(d.reason));
  final body = Uri.encodeComponent(buildReportBody(d).replaceAll('\n', '\r\n'));
  return Uri.parse('mailto:$to?subject=$subject&body=$body');
}

/// E-posta uygulaması yoksa panoya kopyalanan düz metin.
String reportPlainText(ReportDraft d, {String to = kAbuseEmail}) =>
    'To: $to\nSubject: ${buildReportSubject(d.reason)}\n\n${buildReportBody(d)}';

/// Satırları (her biri + '\n') [budget]'a sığdırır → (EN YENİDEN eskiye satırlar, kırpıldı mı).
/// Hepsi sığmazsa kırpma işaretine yer ayrılır ve EN ESKİLER düşer — basılan/son mesaj
/// en değerli kanıttır. Tek dev mesaj bile sığmıyorsa kendisi kırpılır.
(List<String>, bool) _fitNewestFirst(List<String> lines, int budget) {
  final total = lines.fold<int>(0, (sum, l) => sum + l.length + 1);
  if (total <= budget) return (lines.reversed.toList(growable: false), false);

  final room = budget - kReportTruncatedMarker.length - 1;
  final kept = <String>[];
  var used = 0;
  for (final line in lines.reversed) {
    if (used + line.length + 1 > room) break;
    kept.add(line);
    used += line.length + 1;
  }
  if (kept.isEmpty) kept.add(_cut(lines.last, room - 1));
  return (kept, true);
}

String _formatLine(ReportedMessage m) {
  final ts = m.ts;
  final when = ts == null ? 'unknown time' : _utc(ts);
  return '[$when] ${m.senderLabel}: ${_oneLine(m.text)}';
}

String _utc(int ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)} UTC';
}

/// Bir mesaj = bir satır (gövdede satır yapısı anahtar ayrıştırmasını bozmasın).
String _oneLine(String s) => s.replaceAll(RegExp(r'[\r\n]+'), ' ');

/// [max] kod birimine kırpar; yarım UTF-16 surrogate bırakmaz (Uri kodlaması patlamasın).
String _cut(String s, int max) {
  if (s.length <= max) return s;
  if (max <= 1) return '…';
  var end = max - 1;
  final last = s.codeUnitAt(end - 1);
  if (last >= 0xD800 && last <= 0xDBFF) end--; // yüksek surrogate'i eşi olmadan bırakma
  return '${s.substring(0, end)}…';
}
