import 'dart:convert' show base64Url;
import 'dart:math' show Random;

/// 2.5 — giden mesajın teslim durumu.
///
/// DÜRÜSTLÜK: [sent] "karşı taraf(lar)ın ŞU AN açık olan cihazına iletildi" demektir —
/// OKUNDU değildir. Sunucu mesajı saklamadığı için çevrimdışı kimseye sonradan
/// ulaşmaz; bu yüzden "gönderildi ama bekliyor" diye bir ara durum YOKTUR.
enum MessageDelivery { sending, sent, failed }

/// Başarısızlığın içeriksiz nedeni (UI metnini seçer).
enum DeliveryFailure {
  /// Sunucu: odada başka çevrimiçi kimse yok (msg_ack delivered 0 / peer_offline).
  offline,

  /// Süre içinde sunucudan teslim onayı gelmedi.
  timeout,

  /// Bağlantı gönderim anında kapalıydı ya da onay beklenirken koptu.
  connection,

  /// Sunucu akış sınırı (rate_limited).
  rateLimited,

  /// Diğer (invalid_event / not_member …).
  other,
}

DeliveryFailure deliveryFailureFromReason(String reason) => switch (reason) {
      'peer_offline' => DeliveryFailure.offline,
      'rate_limited' => DeliveryFailure.rateLimited,
      _ => DeliveryFailure.other,
    };

final Random _secure = Random.secure();

/// İstemci mesaj kimliği (cid): 16 RASTGELE bayt → base64url, dolgusuz (22 karakter).
/// İçerikten türetilmez; yalnız sunucunun ack'ini baloncukla eşleştirmeye yarar.
/// Şifreli zarfın DIŞINDA taşınır (gateway görür ama içeriğe dair hiçbir şey söylemez).
String newClientMessageId() {
  final bytes = List<int>.generate(16, (_) => _secure.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}
