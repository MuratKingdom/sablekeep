import 'dart:async';

/// Yerel medyayı (mikrofon + opsiyonel kamera) TEK KEZ açan, sayaçlı paylaşılan kaynak.
///
/// NEDEN VAR: Mesh grup çağrısında peer BAŞINA bir `PeerConnection` (dolayısıyla bir
/// motor) kurulur. Her motor kendi `getUserMedia`'sını çağırsaydı kamera N kez açılmaya
/// çalışılırdı — Android'de kamera ÖZEL bir kaynaktır, ikinci açılış BAŞARISIZ olur ve
/// görüntülü grup çağrısı hiç kurulamaz. Mikrofon bazı cihazlarda çoklu açılışa izin
/// verse de garanti değildir ve gereksiz pil/işlemci harcar.
///
/// Bu yüzden akış bir kez açılır, tüm peer bağlantıları AYNI track'leri paylaşır.
/// Son kullanan bırakınca (refcount 0) kaynak gerçekten serbest bırakılır — kamera
/// ışığı açık kalmaz (EPHEMERAL ilkesi).
///
/// [T] platform akış tipidir; test edilebilirlik için soyut tutulur (gerçek kodda
/// `MediaStream`, testte sahte bir nesne).
class LocalMediaSource<T> {
  LocalMediaSource({required Future<T> Function({required bool video}) open, required Future<void> Function(T) close})
      : _open = open,
        _close = close;

  final Future<T> Function({required bool video}) _open;
  final Future<void> Function(T) _close;

  T? _stream;
  int _refCount = 0;
  bool _hasVideo = false;
  Future<T>? _acilisIslemi; // eşzamanlı acquire'lar tek açılışı paylaşsın

  /// Kaç kullanıcı tutuyor (test/gözlem için).
  int get refCount => _refCount;

  /// Kaynak şu an açık mı?
  bool get isOpen => _stream != null;

  /// Açık akışın videosu var mı?
  bool get hasVideo => _hasVideo;

  /// Akışı alır (ilk çağrıda açar, sonrakilerde AYNI akışı döner).
  ///
  /// Video gerektiren bir çağrı, KİMSE TUTMUYORKEN sesli açılmış kaynağı YÜKSELTİR:
  /// kaynak kapatılıp video ile yeniden açılır.
  ///
  /// TUTAN VARKEN YÜKSELTME YASAK — [StateError] atar. Nedeni: yükseltme eski akışın
  /// track'lerini gerçekten durdurur; o track'ler zaten peer bağlantılarına
  /// `addTrack` ile bağlanmış olabilir. Sessizce yapılsaydı devam eden çağrıda
  /// karşı tarafların sesi/görüntüsü aniden kesilir ve motorlar bunu hiç öğrenmezdi.
  /// Çağrı ortasında görüntüye geçiş isteniyorsa doğru yol track DEĞİŞTİRMEKtir
  /// (peer bağlantısı başına `replaceTrack`), kaynağı yeniden açmak değil.
  Future<T> acquire({required bool video}) async {
    // Süren bir açılış varsa önce onu bekle — eşzamanlı acquire'lar tek açılışı paylaşır.
    if (_acilisIslemi != null) {
      await _acilisIslemi!;
    }

    final mevcutAkis = _stream;
    if (mevcutAkis != null) {
      if (!video || _hasVideo) {
        _refCount++;
        return mevcutAkis;
      }
      if (_refCount > 0) {
        throw StateError(
          'Kaynağı $_refCount kullanıcı tutarken sesliden görüntülüye yükseltilemez: '
          'mevcut track\'ler durdurulursa bağlı peer bağlantılarının medyası sessizce '
          'kesilir. Çağrı ortasında video için peer başına replaceTrack kullanın.',
        );
      }
      // Kimse tutmuyor → güvenle kapatıp video ile yeniden aç.
      await _close(mevcutAkis);
      _stream = null;
    }

    final future = _open(video: video);
    _acilisIslemi = future;
    try {
      final acilan = await future;
      _stream = acilan;
      _hasVideo = video;
      _refCount++;
      return acilan;
    } finally {
      _acilisIslemi = null;
    }
  }

  /// Kullanımı bırakır. Son kullanan bırakınca kaynak GERÇEKTEN kapanır
  /// (kamera ışığı açık kalmaz).
  Future<void> release() async {
    if (_refCount == 0) return; // fazladan release güvenli (idempotent)
    _refCount--;
    if (_refCount > 0) return;
    final akis = _stream;
    _stream = null;
    _hasVideo = false;
    if (akis != null) await _close(akis);
  }

  /// Çağrı toptan sonlandığında zorla kapatır (sayaç ne olursa olsun).
  Future<void> disposeAll() async {
    _refCount = 0;
    final akis = _stream;
    _stream = null;
    _hasVideo = false;
    if (akis != null) await _close(akis);
  }
}
