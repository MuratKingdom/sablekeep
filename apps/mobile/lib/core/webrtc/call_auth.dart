import '../crypto/client_crypto_bridge.dart';
import '../trust/trust_store.dart';

/// CONTRACT-SDP-AUTH — çağrı sinyalizasyonunun kimlik doğrulaması.
///
/// SORUN: WebRTC medyası DTLS-SRTP ile uçtan uca şifrelidir, ama DTLS parmak izini
/// (`a=fingerprint`) taşıyan SDP imzasız relay edilirse gateway'i işleten taraf iki
/// peer'ın arasına girip (aktif MITM) çağrıyı düz duyabilir. Şifreleme vardı, KİMLİK
/// DOĞRULAMASI yoktu — teslim denetiminde iddia 3'ün açık kalan yanı buydu.
///
/// ÇÖZÜM: SDP, metin yolundaki `ephPubSig` ile AYNI kökten (uzun-ömürlü Ed25519
/// `identitySignSec`) imzalanır; alıcı [TrustStore]'da o peer için kayıtlı
/// `identitySignPub` ile doğrular. Gateway imzayı ÜRETEMEZ (özel anahtar cihazdan
/// çıkmaz) — SDP'yi değiştirirse imza tutmaz ve çağrı DÜŞER.
///
/// FAIL-CLOSED: imza yoksa, bozuksa, peer anahtarı bilinmiyorsa veya anahtar değişmişse
/// doğrulama BAŞARISIZ olur. Geriye uyum YOKTUR — imzasız bir çağrıya izin vermek,
/// saldırganın imzayı düşürerek korumayı kapatmasına izin vermek demektir.
enum SdpKind { offer, answer }

/// İmzalanan yükün domain etiketi. Cross-protocol replay'e karşı: bu etiketle başlayan
/// bir yük, ephPub imzası veya başka bir imza bağlamıyla ASLA karışamaz.
const String sdpAuthDomain = 'sablekeep-sdp-auth-v1';

/// İmzalanan alan-ayrımlı yük.
///
/// Her alan saldırıyı ayrı bir yönden kapatır:
///  - [roomId]  → başka bir odada yakalanan imza buraya taşınamaz
///  - [from]    → gateway göndereni yeniden etiketleyemez (imza yanlış anahtarla düşer)
///  - [to]      → gateway A'nın teklifini C'ye yansıtamaz (reflection)
///  - [kind]    → offer imzası answer yerine geçemez
///  - [sdp]     → `a=fingerprint` dahil TEK BİR karakter bile değiştirilemez
///
/// [sdp] EN SONA konur: içinde satır sonu vardır, sonda olduğu için ayraç belirsizliği
/// yaratamaz (önceki alanlar satır sonu içermeyen opak kimliklerdir).
String buildSdpAuthPayload({
  required String roomId,
  required String from,
  required String to,
  required SdpKind kind,
  required String sdp,
}) =>
    [sdpAuthDomain, roomId, from, to, kind.name, sdp].join('\n');

/// Çağrı sinyalizasyonunu imzalar ve doğrular.
abstract interface class CallAuthenticator {
  /// [peerId]'ye gidecek SDP için detached imza (base64) üretir.
  Future<String> sign({
    required String roomId,
    required String to,
    required SdpKind kind,
    required String sdp,
  });

  /// [from]'dan gelen SDP'nin imzasını doğrular. Başarısızlıkta FALSE — istisna atmaz.
  Future<bool> verify({
    required String roomId,
    required String from,
    required SdpKind kind,
    required String sdp,
    required String sdpSig,
  });
}

/// [TrustStore]'a kökleşen üretim uygulaması.
///
/// Doğrulama anahtarı, metin yolunun güvendiği anahtarın AYNISIDIR: `key_bundle` ile
/// gelen `identitySignPub`, `SessionController` tarafından `trustStore.observe` ile
/// kaydedilir. Böylece safety number karşılaştırması çağrıyı da doğrular — kullanıcı
/// tek bir sayıyı doğruladığında mesaj, medya VE çağrı aynı anda kimlik-doğrulanmış olur.
class TrustRootedCallAuthenticator implements CallAuthenticator {
  /// Kendi Ed25519 imza çiftimiz. Özel anahtar CİHAZDAN ÇIKMAZ.
  final SigningKeyPair signer;

  /// Sunucunun bize atadığı üye kimliği — imzaladığımız yükteki `from`.
  final String selfMemberId;

  /// Peer'ların `identitySignPub`'ını taşıyan mağaza (metin yoluyla ORTAK).
  final TrustStore trustStore;

  const TrustRootedCallAuthenticator({
    required this.signer,
    required this.selfMemberId,
    required this.trustStore,
  });

  @override
  Future<String> sign({
    required String roomId,
    required String to,
    required SdpKind kind,
    required String sdp,
  }) =>
      signer.signPayload(buildSdpAuthPayload(
        roomId: roomId,
        from: selfMemberId,
        to: to,
        kind: kind,
        sdp: sdp,
      ));

  @override
  Future<bool> verify({
    required String roomId,
    required String from,
    required SdpKind kind,
    required String sdp,
    required String sdpSig,
  }) async {
    final peer = trustStore.get(from);

    // Anahtar bilinmiyor → doğrulanamaz. Bu, key_bundle'dan ÖNCE gelen bir çağrıyı da
    // kapsar: bilinmeyen bir peer'la çağrı kurmak, tam da engellemeye çalıştığımız şey.
    if (peer == null) return false;

    // Anahtar değişmiş ve kullanıcı henüz onaylamamış → çağrı kurulmaz. Metin yolu da
    // ('changed' iken) mesajı beklemeye alır; çağrıda bekletme yoktur, düşürülür.
    if (peer.status == TrustStatus.changed) return false;

    return verifyPayloadSignature(
      buildSdpAuthPayload(
        roomId: roomId,
        from: from,
        to: selfMemberId,
        kind: kind,
        sdp: sdp,
      ),
      sdpSig,
      peer.identityPub, // CONTRACT-C3: burada tutulan Ed25519 identitySignPub'dır
    );
  }
}
