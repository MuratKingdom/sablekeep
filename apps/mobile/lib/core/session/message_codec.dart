import 'dart:convert';

/// Faz 6.15 — E2EE mesaj TELİ formatı v2 (plaintext JSON; server bunu ASLA görmez,
/// yalnız sealed envelope içinde taşınır).
///
///   text   : {"v":1,"kind":"text","body":"...","ttlSec":N?}   — N verilirse süreli mesaj
///   policy : {"v":1,"kind":"policy","msgTtlSec":N?,"maxMembers":M?}
///            — owner'ın oda politikası (guest'e oturum başında iletilir).
///            Oda SÜRESİ yoktur (DECISION_2026-08-16_NO_TIME_LIMITS.md); eski
///            istemcilerin gönderdiği roomExpiresAtMs alanı YOK SAYILIR.
///
/// GERİYE UYUM: JSON olmayan (veya şema-dışı) plaintext DÜZ METİN sayılır (eski istemci).
/// Bu bir güvenlik sınırı DEĞİL sunum sözleşmesidir; bütünlük zaten AEAD'dendir.
sealed class DecodedMessage {
  const DecodedMessage();
}

class TextPayload extends DecodedMessage {
  final String body;
  final int? ttlSec; // null → kalıcı (oda kapanana dek)
  const TextPayload(this.body, {this.ttlSec});
}

class PolicyPayload extends DecodedMessage {
  final int? msgTtlSec;
  final int? maxMembers; // Faz 6.18: guest grup modunu buradan öğrenir
  const PolicyPayload({this.msgTtlSec, this.maxMembers});
}

/// Faz 6.18 — SENDER-KEY dağıtımı: bir üyenin epoch'una ait sender key'ini pairwise
/// kanal üzerinden peer'a iletir (grup mesajları bu anahtarla açılır). key ASLA loglanmaz.
class SenderKeyPayload extends DecodedMessage {
  final int epoch;
  final String keyB64;
  const SenderKeyPayload(this.epoch, this.keyB64);
}

/// Süreli/normal metin mesajını tel formatına kodlar.
String encodeTextMessage(String body, {int? ttlSec}) => jsonEncode({
      'v': 1,
      'kind': 'text',
      'body': body,
      if (ttlSec != null && ttlSec > 0) 'ttlSec': ttlSec,
    });

/// Oda politikası mesajını kodlar (owner → guest, oturum başında).
String encodePolicyMessage({int? msgTtlSec, int? maxMembers}) => jsonEncode({
      'v': 1,
      'kind': 'policy',
      if (msgTtlSec != null && msgTtlSec > 0) 'msgTtlSec': msgTtlSec,
      if (maxMembers != null && maxMembers > 0) 'maxMembers': maxMembers,
    });

/// Sender key dağıtım mesajını kodlar (pairwise kanal içinde).
String encodeSenderKeyMessage(int epoch, String keyB64) => jsonEncode({
      'v': 1,
      'kind': 'sender_key',
      'epoch': epoch,
      'key': keyB64,
    });

/// Açılmış plaintext'i çözer. JSON değil / bilinmeyen şema → düz metin (geriye uyum).
DecodedMessage decodeMessage(String plaintext) {
  final Object? obj;
  try {
    obj = jsonDecode(plaintext);
  } on FormatException {
    return TextPayload(plaintext);
  }
  if (obj is! Map<String, dynamic> || obj['v'] != 1) return TextPayload(plaintext);
  switch (obj['kind']) {
    case 'text':
      final body = obj['body'];
      if (body is! String) return TextPayload(plaintext);
      final ttl = obj['ttlSec'];
      return TextPayload(body, ttlSec: ttl is int && ttl > 0 ? ttl : null);
    case 'policy':
      final ttl = obj['msgTtlSec'];
      final mm = obj['maxMembers'];
      // roomExpiresAtMs (eski istemci) bilinçli olarak YOK SAYILIR — oda süresi kalktı.
      return PolicyPayload(
        msgTtlSec: ttl is int && ttl > 0 ? ttl : null,
        maxMembers: mm is int && mm > 0 ? mm : null,
      );
    case 'sender_key':
      final epoch = obj['epoch'];
      final key = obj['key'];
      if (epoch is! int || epoch < 1 || key is! String || key.isEmpty) {
        return TextPayload(plaintext); // şema-dışı → düz metin (kırılmaz)
      }
      return SenderKeyPayload(epoch, key);
    default:
      return TextPayload(plaintext);
  }
}
