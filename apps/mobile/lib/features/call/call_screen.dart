import 'package:flutter/material.dart';

import '../../core/security/capture_guard.dart';
import '../../core/webrtc/call_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/visual_kit.dart';
import 'call_honesty_banner.dart';

/// Sesli/görüntülü çağrı ekranı — MESH (1 kişiden [CallLimitsMobile] sınırına kadar).
///
/// - Kalıcı DÜRÜSTLÜK bannerı: "Bu çağrı karşı tarafça kaydedilebilir".
/// - FLAG_SECURE (enableSecure) [SecureScreen] ile uygulanır (yerel screenshot/kayıt
///   engellemeye ÇALIŞIR; karşı tarafın kaydını ENGELLEMEZ — banner bunu dürüstçe söyler).
/// - Video renderer'ları [RtcEngine] arayüzü arkasından gelir (impl gizli).
/// - Tek peer varken tam ekran, çok peer varken ızgara — 1:1 ayrı bir kod yolu DEĞİL,
///   mesh'in N=2 hâlidir.
class CallScreen extends StatelessWidget {
  final CallController controller;
  final CaptureGuard? captureGuard;

  /// Odadaki toplam kişi sayısı (çağrıdaki değil). Kapasite AYRIMINI göstermek için:
  /// oda 100 kişiye kadar çıkabilir ama çağrı cihaz sınırına tabidir.
  final int? roomMemberCount;

  const CallScreen({
    super.key,
    required this.controller,
    this.captureGuard,
    this.roomMemberCount,
  });

  @override
  Widget build(BuildContext context) {
    // SecureScreen: mount → enableSecure (FLAG_SECURE), unmount → disableSecure.
    return SecureScreen(
      guard: captureGuard,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => _CallScaffold(
          controller: controller,
          roomMemberCount: roomMemberCount,
        ),
      ),
    );
  }
}

/// Peer kimliğinden kısa, okunur etiket. Kimlik ham hâliyle gösterilmez.
String peerLabel(AppLocalizations l, String memberId) {
  final kisa = memberId.replaceFirst('m_', '');
  return l.commonMemberLabel(kisa.length > 4 ? kisa.substring(0, 4) : kisa);
}

class _CallScaffold extends StatelessWidget {
  final CallController controller;
  final int? roomMemberCount;
  const _CallScaffold({required this.controller, this.roomMemberCount});

  @override
  Widget build(BuildContext context) {
    final peers = controller.participants;
    final cokKatilimci = peers.length > 1;

    return Scaffold(
      backgroundColor: Tg.vaultBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Ana yüzey ──
          if (cokKatilimci)
            _MeshStage(controller: controller, peers: peers)
          else
            _SinglePeerStage(controller: controller),

          // ── Yerel önizleme (PiP) — yalnız görüntülü çağrı ──
          if (controller.isVideo && controller.engine != null)
            Positioned(
              top: 72,
              right: 16,
              width: 110,
              height: 160,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  key: const Key('local_video'),
                  decoration: BoxDecoration(
                    color: Tg.vaultBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Tg.vaultBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: controller.engine!.localVideoView(),
                ),
              ),
            ),

          // ── Kalıcı dürüstlük bannerı (üstte, her zaman görünür) ──
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(bottom: false, child: CallHonestyBanner()),
          ),

          // ── Durum + kapasite ──
          Positioned(
            top: 112,
            left: 0,
            right: 0,
            child: Column(
              children: [
                _StateLabel(controller: controller),
                const SizedBox(height: Tg.s4),
                _CapacityLine(
                  controller: controller,
                  roomMemberCount: roomMemberCount,
                ),
              ],
            ),
          ),

          // ── Kontroller (alt) ──
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: _CallControls(controller: controller),
            ),
          ),
        ],
      ),
    );
  }
}

/// ODA kapasitesi ile ÇAĞRI kapasitesini AYIRAN satır.
///
/// Bu ayrım gizlenirse kullanıcı 12 kişilik odada 7. kişinin çağrıya neden
/// alınmadığını anlamaz ve ürünü bozuk sanır. Sayılar [CallLimitsMobile]'dan gelir —
/// hardcode YOK; sınır değişirse metin kendiliğinden değişir.
class _CapacityLine extends StatelessWidget {
  final CallController controller;
  final int? roomMemberCount;
  const _CapacityLine({required this.controller, this.roomMemberCount});

  @override
  Widget build(BuildContext context) {
    if (controller.state == CallState.ended) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final sayac = controller.isVideo
        ? l.callCapacityVideo(
            controller.participantCount, controller.participantLimit)
        : l.callCapacityVoice(
            controller.participantCount, controller.participantLimit);
    final oda = roomMemberCount;
    final odaMetni = (oda != null && oda > controller.participantLimit)
        ? l.callCapacityRoomSuffix(oda)
        : '';
    return Text(
      '$sayac$odaMetni',
      key: const Key('call_capacity_label'),
      style: Tg.caption.copyWith(color: Tg.vaultInkMuted),
    );
  }
}

/// Tek peer (1:1) sahnesi — tam ekran uzak video ya da sesli placeholder.
class _SinglePeerStage extends StatelessWidget {
  final CallController controller;
  const _SinglePeerStage({required this.controller});

  @override
  Widget build(BuildContext context) {
    final engine = controller.engine;
    final showRemoteVideo =
        controller.isVideo && controller.remoteVideoAvailable && engine != null;
    if (showRemoteVideo) {
      return Positioned.fill(
        key: const Key('remote_video'),
        child: engine.remoteVideoView(),
      );
    }
    final l = AppLocalizations.of(context);
    return Center(
      child: _PeerAvatar(
        label: controller.peerId == null
            ? l.callPeerFallback
            : peerLabel(l, controller.peerId!),
        isVideo: controller.isVideo,
        big: true,
      ),
    );
  }
}

/// Çok katılımcılı sahne — peer BAŞINA döşeme.
///
/// Her döşeme kendi [PeerSession]'ının renderer'ını kullanır: mesh'te akışlar
/// birleştirilmez (SFU yok), her peer ayrı bağlantıdır. Bir peer düşerse yalnız onun
/// döşemesi kaybolur; diğerleri etkilenmez.
class _MeshStage extends StatelessWidget {
  final CallController controller;
  final List<String> peers;
  const _MeshStage({required this.controller, required this.peers});

  /// Katılımcı sayısına göre sütun sayısı. Sesli sınırı 6 (→ en fazla 5 döşeme)
  /// olduğu için 2 sütun her durumda yeter; 2 kişide dikey yığma daha okunur.
  static int _sutunSayisi(int n) => n <= 2 ? 1 : 2;

  @override
  Widget build(BuildContext context) {
    final sutun = _sutunSayisi(peers.length);
    final satirlar = <List<String>>[];
    for (var i = 0; i < peers.length; i += sutun) {
      satirlar.add(peers.sublist(i, (i + sutun).clamp(0, peers.length)));
    }

    // ESNEK yerleşim, kaydırılabilir ızgara DEĞİL: çağrı sırasında bir katılımcıyı
    // görmek için kaydırmak gerekmemeli — ve kaydırmalı ızgarada ekran dışındaki
    // döşemeler hiç inşa edilmediği için katılımcı "yok olmuş" gibi görünür.
    return Padding(
      key: const Key('mesh_grid'),
      padding: const EdgeInsets.fromLTRB(Tg.s12, 160, Tg.s12, 120),
      child: Column(
        children: [
          for (final satir in satirlar)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: Tg.s8),
                child: Row(
                  children: [
                    for (final p in satir)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: Tg.s8),
                          child: _PeerTile(
                            key: Key('peer_tile_$p'),
                            peerId: p,
                            controller: controller,
                          ),
                        ),
                      ),
                    // Tek kalan döşeme satırı doldurmasın diye boşluk bırakılır
                    // (aksi halde son katılımcı iki kat büyük görünür).
                    if (satir.length < sutun)
                      Expanded(flex: sutun - satir.length, child: const SizedBox()),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PeerTile extends StatelessWidget {
  final String peerId;
  final CallController controller;
  const _PeerTile({super.key, required this.peerId, required this.controller});

  @override
  Widget build(BuildContext context) {
    final session = controller.sessionFor(peerId);
    final videoVar =
        controller.isVideo && session != null && session.remoteVideoAvailable;
    final l = AppLocalizations.of(context);

    return Container(
      decoration: BoxDecoration(
        color: Tg.vaultSurface,
        borderRadius: BorderRadius.circular(Tg.radius),
        border: Border.all(
          // Bağlı peer marka çizgisiyle ayrışır; henüz bağlanmayan sönük kalır.
          color: (session?.connected ?? false) ? Tg.brand : Tg.vaultBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (videoVar)
            session.engine.remoteVideoView()
          else
            Center(
              child: _PeerAvatar(
                label: peerLabel(l, peerId),
                isVideo: controller.isVideo,
                big: false,
              ),
            ),
          // Etiket şeridi — video akarken de kimin olduğu görünsün.
          if (videoVar)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Tg.vaultBg.withValues(alpha: 0.62),
                padding: const EdgeInsets.symmetric(
                    horizontal: Tg.s8, vertical: Tg.s4),
                child: Text(
                  peerLabel(l, peerId),
                  style: Tg.caption.copyWith(color: Tg.vaultInk),
                ),
              ),
            ),
          // Henüz bağlanmadıysa dürüst durum: "bağlanıyor".
          if (!(session?.connected ?? false))
            Positioned(
              top: Tg.s8,
              left: Tg.s8,
              child: Text(
                l.callTileConnecting,
                style: Tg.caption.copyWith(color: Tg.vaultInkMuted),
              ),
            ),
        ],
      ),
    );
  }
}

class _PeerAvatar extends StatelessWidget {
  final String label;
  final bool isVideo;
  final bool big;
  const _PeerAvatar({
    required this.label,
    required this.isVideo,
    required this.big,
  });

  @override
  Widget build(BuildContext context) {
    final boyut = big ? 96.0 : 56.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: boyut,
          height: boyut,
          decoration: BoxDecoration(
            color: Tg.brand.withValues(alpha: 0.13),
            shape: BoxShape.circle,
            border: Border.all(color: Tg.brand.withValues(alpha: 0.30)),
          ),
          child: Icon(
            isVideo ? Icons.videocam_off_rounded : Icons.person_rounded,
            color: Tg.brand,
            size: big ? 44 : 26,
          ),
        ),
        SizedBox(height: big ? Tg.s16 : Tg.s8),
        Text(
          label,
          style: big
              ? Tg.title.copyWith(color: Tg.vaultInk, fontSize: 20)
              : Tg.caption.copyWith(color: Tg.vaultInk),
        ),
      ],
    );
  }
}

class _StateLabel extends StatelessWidget {
  final CallController controller;
  const _StateLabel({required this.controller});

  String _text(AppLocalizations l) => switch (controller.state) {
        CallState.idle => '',
        CallState.ringing =>
          controller.isIncoming ? l.callStateIncoming : l.callStateRinging,
        CallState.connecting => l.callStateConnecting,
        CallState.active => l.callStateConnected,
        CallState.ended => l.callEnded,
      };

  @override
  Widget build(BuildContext context) {
    return Text(
      _text(AppLocalizations.of(context)),
      key: const Key('call_state_label'),
      style: Tg.label.copyWith(color: Tg.vaultInkMuted),
    );
  }
}

class _CallControls extends StatelessWidget {
  final CallController controller;
  const _CallControls({required this.controller});

  @override
  Widget build(BuildContext context) {
    final ended = controller.state == CallState.ended;
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // MİKROFON — giden sesi keser (karşı taraf bizi duymaz).
          _ControlButton(
            key: const Key('mute_button'),
            icon: controller.isMuted ? Icons.mic_off : Icons.mic,
            label: controller.isMuted ? l.callUnmute : l.callMute,
            active: !controller.isMuted,
            onTap: ended
                ? null
                : () => controller.setMuted(!controller.isMuted),
          ),
          // HOPARLÖR — gelen sesin nereden çıkacağı. Mikrofondan AYRI bir karardır:
          // tek düğmeye bağlansaydı "sesi aç" derken mikrofon da açılırdı.
          _ControlButton(
            key: const Key('speaker_button'),
            icon: controller.isSpeakerphoneOn
                ? Icons.volume_up_rounded
                : Icons.hearing_rounded,
            label: controller.isSpeakerphoneOn
                ? l.callSpeakerOff
                : l.callSpeakerOn,
            active: controller.isSpeakerphoneOn,
            onTap: ended
                ? null
                : () =>
                    controller.setSpeakerphoneOn(!controller.isSpeakerphoneOn),
          ),
          // Sonlandır (kapat) — birincil eylem: brand dolu + en büyük
          _ControlButton(
            key: const Key('hangup_button'),
            icon: Icons.call_end,
            label: l.callHangup,
            color: Tg.brand,
            iconColor: Tg.onBrand,
            big: true,
            onTap: ended ? null : () => controller.hangup(),
          ),
          // KAMERA AÇ/KAPAT — sesi kesmeden görüntüyü durdurur.
          if (controller.isVideo)
            _ControlButton(
              key: const Key('video_toggle_button'),
              icon: controller.isVideoEnabled
                  ? Icons.videocam_rounded
                  : Icons.videocam_off_rounded,
              label: controller.isVideoEnabled
                  ? l.callCameraOff
                  : l.callCameraOn,
              active: controller.isVideoEnabled,
              onTap: ended
                  ? null
                  : () =>
                      controller.setVideoEnabled(!controller.isVideoEnabled),
            ),
          // Kamera değiştir — kamera kapalıyken anlamsız, o yüzden gizlenir.
          if (controller.isVideo && controller.isVideoEnabled)
            _ControlButton(
              key: const Key('camera_flip_button'),
              icon: Icons.cameraswitch,
              label: l.callFlipCamera,
              active: true,
              onTap: ended ? null : () => controller.switchCamera(),
            ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;

  /// Ekran okuyucu etiketi. Bu düğmeler YALNIZ ikondan oluşur; etiket olmadan
  /// görme engelli kullanıcı "sustur" ile "kapat"ı ayırt edemez — çağrı ekranında
  /// yanlış düğmeye basmanın bedeli yüksektir.
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Color? iconColor;
  final bool active;
  final bool big;

  const _ControlButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.color,
    this.iconColor,
    this.active = false,
    this.big = false,
  });

  @override
  Widget build(BuildContext context) {
    // KASA: nötr kontroller vault yüzeyi; birincil (hangup) brand dolu.
    final bg = color ?? (active ? Tg.vaultSurfaceAlt : Tg.vaultSurface);
    final fg = iconColor ?? Tg.vaultInk;
    final border = color == null ? Tg.vaultBorder : Colors.transparent;
    final pad = big ? 22.0 : 18.0;
    final iconSize = big ? 30.0 : 26.0;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Material(
          color: bg,
          shape: CircleBorder(
            side: BorderSide(color: border),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(pad),
              child: Icon(icon, color: fg, size: iconSize),
            ),
          ),
        ),
      ),
    );
  }
}
