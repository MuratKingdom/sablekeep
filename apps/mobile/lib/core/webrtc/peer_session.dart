import 'dart:async';

import '../safe_log.dart';
import 'rtc_engine.dart';

/// Mesh çağrısında TEK bir peer'la olan bağlantı: kendi motoru, kendi ICE tamponu,
/// kendi durumu.
///
/// NEDEN AYRI SINIF: Grup çağrısında her peer bağımsızdır — biri düşerse diğerleri
/// devam etmeli, birinin ICE'ı gecikirse diğerini bekletmemeli. Tek bir `_engine` +
/// tek `_remoteDescriptionSet` alanıyla bu izolasyon kurulamaz; durumlar birbirine
/// karışır ve bir peer'ın adayları başka bir peer'ın bağlantısına uygulanmaya çalışılır.
///
/// 1:1 çağrı bu yapının N=2 özel hâlidir — ayrı kod yolu YOKTUR.
class PeerSession {
  PeerSession({required this.peerId, required this.engine});

  /// Karşı tarafın sunucu-bilinen kimliği.
  final String peerId;

  /// Bu peer'a ayrılmış WebRTC motoru (peer başına bir PeerConnection).
  final RtcEngine engine;

  /// Uzak açıklama (offer/answer) motora uygulandı mı?
  /// WebRTC, remote description set edilmeden gelen adayları kabul etmez.
  bool remoteDescriptionSet = false;

  /// Motor/uzak-açıklama hazır olmadan gelen adaylar burada bekler.
  /// PEER BAŞINA ayrıdır: A'nın adayları B'nin bağlantısına uygulanamaz.
  final IceCandidateBuffer pendingCandidates = IceCandidateBuffer();

  /// Bu peer'la bağlantı kuruldu mu?
  bool connected = false;

  /// Karşı taraftan video akışı geliyor mu?
  bool remoteVideoAvailable = false;

  bool _disposed = false;
  bool get isDisposed => _disposed;

  /// Uzak açıklama uygulandıktan sonra bekleyen adayları motora aktarır.
  ///
  /// Bu çağrılmazsa peer hiç uzak aday görmez ve `relay` politikasında karşı tarafın
  /// relay adresine TURN izni açılamaz → ICE tamamlanmaz, çağrı "bağlanıyor"da kalır.
  /// (Üretimde tam olarak bu yaşandı.)
  Future<void> flushPendingCandidates() async {
    remoteDescriptionSet = true;
    final bekleyenler = pendingCandidates.drain();
    if (bekleyenler.isEmpty) return;
    // İçerik ASLA loglanmaz — yalnız sayı.
    SafeLog.event('ice_buffer_flushed', {'count': bekleyenler.length});
    for (final c in bekleyenler) {
      if (_disposed) return;
      await engine.addRemoteCandidate(c);
    }
  }

  /// Gelen uzak adayı uygular; hazır değilse TAMPONLAR (düşürmez).
  Future<void> addRemoteCandidate(RtcIceCandidate candidate) async {
    if (_disposed) return;
    if (!remoteDescriptionSet) {
      pendingCandidates.add(candidate);
      return;
    }
    await engine.addRemoteCandidate(candidate);
  }

  /// Bu peer'la bağlantıyı kapatır. EPHEMERAL: bekleyen adaylar da silinir.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    pendingCandidates.clear();
    remoteDescriptionSet = false;
    connected = false;
    remoteVideoAvailable = false;
    await engine.dispose();
  }
}
