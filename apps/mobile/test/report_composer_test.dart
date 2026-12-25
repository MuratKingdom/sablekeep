import 'package:flutter_test/flutter_test.dart';
import 'package:tokengate_mobile/core/moderation/report_composer.dart';

// Play UGC — kullanıcı bildirimi. Sunucu E2EE içeriği okuyamadığı için rapor KULLANICININ
// e-posta uygulamasıyla gider; içerik yalnız bildiren kişinin SEÇTİKLERİDİR. Bu dosya
// mailto URI'sinin doğru kodlandığını, seçim dışı hiçbir şey taşımadığını ve e-posta
// uygulamalarının kaldırabileceği boyutta kaldığını çivler.

/// mailto sorgusunu RFC 6068'e göre (ham % kodlamasından) çözer — Uri.queryParameters
/// '+' işaretini boşluğa çevirdiği için burada KULLANILMAZ.
Map<String, String> _mailtoQuery(Uri uri) {
  final out = <String, String>{};
  for (final part in uri.query.split('&')) {
    final i = part.indexOf('=');
    out[part.substring(0, i)] = Uri.decodeComponent(part.substring(i + 1));
  }
  return out;
}

ReportedMessage _m(String text, {int ts = 1759672980000}) =>
    ReportedMessage(senderLabel: 'Member 3f2a', ts: ts, text: text);

ReportDraft _draft({
  List<ReportedMessage> messages = const [],
  String note = '',
  ReportReason reason = ReportReason.spamOrScam,
  bool mediaFlagged = false,
}) =>
    ReportDraft(
      reason: reason,
      roomId: 'room-42',
      memberLabel: 'Member 3f2a',
      messages: messages,
      note: note,
      mediaFlagged: mediaFlagged,
    );

void main() {
  test('varsayılan moderasyon adresi abuse@sablekeep.com', () {
    expect(kAbuseEmail, 'abuse@sablekeep.com');
  });

  test('mailto: alıcı, konu ve gövde doğru; boşluk %20 (asla +)', () {
    final uri = buildReportMailto(_draft(messages: [_m('buy cheap followers')]));
    final raw = uri.toString();

    expect(uri.scheme, 'mailto');
    expect(uri.path, kAbuseEmail);
    expect(raw, startsWith('mailto:abuse@sablekeep.com?subject=Sablekeep%20report%3A%20Spam%20or%20scam&body='));
    expect(raw.contains(' '), isFalse);
    expect(raw.contains('+'), isFalse);

    final q = _mailtoQuery(uri);
    expect(q['subject'], 'Sablekeep report: Spam or scam');
    expect(q['body'], contains('reason: spam_or_scam'));
    expect(q['body'], contains('room_id: room-42'));
    expect(q['body'], contains('reported_member: Member 3f2a'));
    expect(q['body'], contains('Member 3f2a: buy cheap followers'));
    expect(q['body'], contains('[2025-10-05 14:03 UTC]'));
  });

  test('gövde, bildirenin kendi cihazından paylaştığını ve içeriği okuyamadığımızı söyler', () {
    final body = buildReportBody(_draft(messages: [_m('x')]));
    expect(body, contains('shared by the reporter from their own device'));
    expect(body, contains('Sablekeep cannot read room content'));
  });

  test('kodlama: emoji, Türkçe, satır sonu, & ? = + # bozulmadan gider; satır sonu CRLF', () {
    const tricky = 'Selam 👋 çğıöşü İĞ & ? = + # %\nikinci satır';
    final uri = buildReportMailto(_draft(
      messages: [_m(tricky)],
      note: 'not: a&b?c=d\n🙂',
    ));
    final raw = uri.toString();

    // Ham URI'de ayırıcı karakterler yalnız yapısal yerlerde.
    expect('&'.allMatches(raw).length, 1, reason: 'yalnız subject&body ayırıcısı');
    expect('?'.allMatches(raw).length, 1, reason: 'yalnız sorgu başlangıcı');
    expect(raw.contains('#'), isFalse);
    expect(raw.contains('\n'), isFalse);
    expect(raw.contains('%0D%0A'), isTrue, reason: 'RFC 6068 satır sonu CRLF');

    final body = _mailtoQuery(uri)['body']!;
    // Mesaj içi satır sonu tek satıra indirgenir (bir mesaj = bir satır).
    expect(body, contains('Selam 👋 çğıöşü İĞ & ? = + # % ikinci satır'));
    expect(body, contains('not: a&b?c=d 🙂'));
    expect(body.replaceAll('\r\n', '\n'), buildReportBody(_draft(
      messages: [_m(tricky)],
      note: 'not: a&b?c=d\n🙂',
    )));
  });

  test('yalnız verilen (seçilen) mesajlar gövdeye girer', () {
    final body = buildReportBody(_draft(messages: [_m('chosen one')]));
    expect(body, contains('chosen one'));
    expect(body, contains('selected_messages: 1'));
  });

  test('mesaj yoksa gövde bunu açıkça söyler', () {
    final body = buildReportBody(_draft(note: 'he threatened me'));
    expect(body, contains('selected_messages: 0'));
    expect(body, contains('reporter_note: he threatened me'));
  });

  test('en fazla 20 EN YENİ seçili mesaj eklenir (eskiler düşer)', () {
    final msgs = [
      for (var i = 0; i < 30; i++) _m('msg-${i.toString().padLeft(2, '0')}', ts: 1759672980000 + i * 60000),
    ];
    final body = buildReportBody(_draft(messages: msgs));
    expect(body, contains('selected_messages: 20'));
    expect(body, isNot(contains('msg-09')));
    expect(body, contains('msg-10'));
    expect(body, contains('msg-29'));
    // Kronolojik sıra korunur.
    expect(body.indexOf('msg-10'), lessThan(body.indexOf('msg-29')));
  });

  test('gövde ~1800 karakteri aşmaz; işaretle kırpılır, en yeni mesaj ve dipnot kalır', () {
    final msgs = [
      for (var i = 0; i < 20; i++) _m('m$i ${'x' * 300}', ts: 1759672980000 + i * 60000),
    ];
    final body = buildReportBody(_draft(messages: msgs, note: 'n' * 2000));
    expect(body.length, lessThanOrEqualTo(kReportMaxBodyChars));
    expect(body, contains(kReportTruncatedMarker));
    expect(body, contains('m19 '), reason: 'en yeni mesaj korunmalı');
    expect(body, isNot(contains('m0 ')), reason: 'en eski mesaj kırpılmalı');
    expect(body, contains('Sablekeep cannot read room content'), reason: 'dipnot asla kırpılmaz');
  });

  test('tek dev mesaj da sınıra sığdırılır', () {
    final body = buildReportBody(_draft(messages: [_m('y' * 5000)]));
    expect(body.length, lessThanOrEqualTo(kReportMaxBodyChars));
    expect(body, contains(kReportTruncatedMarker));
  });

  test('emoji sınırda kırpılınca yarım surrogate kalmaz (URI kodlaması patlamaz)', () {
    final draft = _draft(messages: [_m('😀' * 3000)], note: '🙂' * 900);
    final body = buildReportBody(draft);
    for (var i = 0; i < body.length; i++) {
      final c = body.codeUnitAt(i);
      final isHigh = c >= 0xD800 && c <= 0xDBFF;
      final isLow = c >= 0xDC00 && c <= 0xDFFF;
      if (isHigh) {
        expect(i + 1 < body.length, isTrue);
        final n = body.codeUnitAt(i + 1);
        expect(n >= 0xDC00 && n <= 0xDFFF, isTrue, reason: 'yarım surrogate @$i');
        i++;
      } else {
        expect(isLow, isFalse, reason: 'öksüz low surrogate @$i');
      }
    }
    expect(() => buildReportMailto(draft), returnsNormally);
  });

  test('view-once medya işaretlenmişse içeriğin EKLENMEDİĞİ yazılır', () {
    final body = buildReportBody(_draft(mediaFlagged: true));
    expect(body, contains('reported_media: view-once photo flagged by reporter; contents not included'));
    expect(buildReportBody(_draft()), isNot(contains('reported_media')));
  });

  test('her sebebin makine anahtarı ve İngilizce konu etiketi var', () {
    expect(ReportReason.values.map((r) => r.key), [
      'spam_or_scam',
      'harassment_or_threats',
      'illegal_content',
      'child_safety',
      'something_else',
    ]);
    expect(buildReportSubject(ReportReason.childSafety), 'Sablekeep report: Child safety');
  });

  test('pano yedeği: alıcı, konu ve gövde düz metinde', () {
    final text = reportPlainText(_draft(messages: [_m('hello')]));
    expect(text, startsWith('To: abuse@sablekeep.com\nSubject: Sablekeep report: Spam or scam\n\n'));
    expect(text, contains('Member 3f2a: hello'));
  });
}
