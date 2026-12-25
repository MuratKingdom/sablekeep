import 'dart:collection';

/// AUDIT_2026-10-05 H3 — grup zarfları için replay koruması.
///
/// Pairwise kanalda her session kendi görülen-nonce kümesini tutar; sender-key grup yolunda
/// böyle bir kontrol yoktu: gateway (veya bir üye) yakalanmış bir grup zarfını tekrar
/// gönderebilir, alıcı mesajı ikinci kez gösterirdi.
///
/// Anahtar (gönderen, epoch). Her anahtar için en fazla [maxPerSender] nonce tutulur; bellek
/// sınırlıdır. Pencereden düşen en büyük ts "taban" olarak saklanır: tabanın altında veya
/// eşitinde ts taşıyan bir zarf, nonce'u artık hatırlanmasa da reddedilir.
///
/// SIRALAMA: [accept] YALNIZ imzası doğrulanmış zarf için çağrılmalı. Aksi halde sahte
/// zarflar kümeyi doldurup gerçek nonce'ları pencereden itebilir.
class GroupReplayGuard {
  final int maxPerSender;
  final Map<String, _Window> _windows = {};

  GroupReplayGuard({this.maxPerSender = 4096});

  /// Zarf ilk kez görülüyorsa true ve kaydeder; replay ise false.
  bool accept(String senderId, int epoch, String nonce, int ts) {
    final w = _windows.putIfAbsent(_key(senderId, epoch), _Window.new);
    if (ts <= w.floorTs) return false;
    if (w.nonces.containsKey(nonce)) return false;
    w.nonces[nonce] = ts;
    while (w.nonces.length > maxPerSender) {
      final oldest = w.nonces.keys.first;
      final evictedTs = w.nonces.remove(oldest)!;
      if (evictedTs > w.floorTs) w.floorTs = evictedTs;
    }
    return true;
  }

  /// Üye ayrıldığında o üyenin tüm epoch'larını unut.
  void forget(String senderId) {
    _windows.removeWhere((k, _) => k.startsWith('$senderId|'));
  }

  /// Test/teşhis: (gönderen, epoch) için tutulan nonce sayısı.
  int trackedFor(String senderId, int epoch) =>
      _windows[_key(senderId, epoch)]?.nonces.length ?? 0;

  static String _key(String senderId, int epoch) => '$senderId|$epoch';
}

class _Window {
  // Ekleme sırası korunur → ilk anahtar en eski nonce'tur.
  final LinkedHashMap<String, int> nonces = LinkedHashMap();
  int floorTs = -1 << 53;
}
