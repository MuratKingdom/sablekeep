/// Mesh çağrısında katılımcı listesi, teklif yönü (glare) ve kapasite kapısı.
///
/// Bu sınıf SAF mantıktır — ağ, WebRTC veya UI bilmez; bu yüzden N-taraflı senaryolar
/// cihazsız test edilebilir.
class CallRoster {
  CallRoster({required this.selfMemberId, required this.maxParticipants});

  /// Bu cihazın server-bilinen kimliği.
  final String selfMemberId;

  /// Kendisi DAHİL en fazla kaç kişi (medya türüne göre gelir).
  final int maxParticipants;

  final Set<String> _peers = {};

  /// Çağrıdaki DİĞER katılımcılar (kendisi hariç).
  Set<String> get peers => Set.unmodifiable(_peers);

  /// Kendisi dahil toplam katılımcı sayısı.
  int get participantCount => _peers.length + 1;

  /// Bu cihazın kurabileceği peer bağlantısı üst sınırı.
  int get maxPeers => maxParticipants - 1;

  /// Yeni bir peer için yer var mı?
  bool get hasRoom => _peers.length < maxPeers;

  /// Peer'ı çağrıya ekler. Kapasite doluysa EKLEMEZ ve false döner —
  /// sessizce yutmak yerine çağıran açık bir `busy` yanıtı üretir.
  bool add(String peerId) {
    if (peerId == selfMemberId) return false; // kendini ekleyemez
    if (_peers.contains(peerId)) return true; // idempotent
    if (!hasRoom) return false;
    _peers.add(peerId);
    return true;
  }

  /// Peer ayrıldı/düştü. Kalanların çağrısı SÜRER — mesh'te her bağlantı bağımsızdır.
  bool remove(String peerId) => _peers.remove(peerId);

  bool contains(String peerId) => _peers.contains(peerId);

  void clear() => _peers.clear();

  /// GLARE ÇÖZÜMÜ: iki taraf aynı anda teklif ederse iki bağlantı kurulur ve ikisi de
  /// bozulur. Bunu ÖNLEMEK için her çift için teklifi KİMİN yapacağı deterministik
  /// belirlenir: memberId'si sözlük sırasında KÜÇÜK olan taraf teklif eder, diğeri bekler.
  ///
  /// Her iki cihaz da aynı iki kimliği gördüğü için aynı sonuca varır — merkezî
  /// koordinasyon veya zaman damgası gerekmez, yarış yapısal olarak ortadan kalkar.
  bool shouldOfferTo(String peerId) => selfMemberId.compareTo(peerId) < 0;

  /// Bu cihazın teklif edeceği peer'lar (diğerleri bizden teklif bekler).
  Set<String> get peersToOffer =>
      _peers.where(shouldOfferTo).toSet();
}

/// Kapasite sabitlerinin mobil tarafındaki karşılığı.
/// Sunucu/paylaşılan paket TypeScript olduğu için sayılar burada AYNEN yansıtılır;
/// tek kaynak `packages/shared/src/call-limits.ts` — değişirse ikisi birlikte değişir
/// ve `call_limits_parity_test.dart` kayması yakalar.
class CallLimitsMobile {
  /// Sesli grup çağrısında en fazla kişi (arayan dahil).
  static const int maxAudioParticipants = 6;

  /// Görüntülü grup çağrısında en fazla kişi (arayan dahil).
  /// Video mesh'te peer başına AYRI encoder açılır; orta segment Android'de eşzamanlı
  /// donanım encoder sayısı tipik 2-4'tür, sonrasında ısınma ve kare düşmesi başlar.
  static const int maxVideoParticipants = 4;

  static int limitFor({required bool video}) =>
      video ? maxVideoParticipants : maxAudioParticipants;
}
