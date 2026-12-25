import '../../core/webrtc/call_controller.dart' show CallState;

/// 4.13 — çağrı BAĞLANDIĞI an (active'e GEÇİŞ) bir kez dokunsal geri bildirim.
/// Aynı durumun tekrar bildirilmesi (dinleyici her değişimde çağrılır) titreşim üretmez.
class CallHaptics {
  CallHaptics({required this.onConnected});

  final void Function() onConnected;
  CallState? _last;

  void onState(CallState state) {
    if (state == CallState.active && _last != CallState.active) onConnected();
    _last = state;
  }
}
