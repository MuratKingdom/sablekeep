import 'package:tokengate_mobile/core/crypto/client_crypto_bridge.dart';
import 'package:tokengate_mobile/core/trust/trust_store.dart';
import 'package:tokengate_mobile/core/webrtc/call_auth.dart';

/// CONTRACT-SDP-AUTH test donanımı — GERÇEK Ed25519 anahtarlarıyla.
///
/// Sahte bir "her şeyi doğrula" authenticator KASITLI olarak kullanılmaz: çağrı
/// testlerinin imza yolunu gerçekten çalıştırması gerekir, yoksa imzalama bozulduğunda
/// testler yeşil kalır ve teslimdeki tek güvenlik işi sessizce çürür.
///
/// Her üye için bir imza çifti üretir ve HERKESİN TrustStore'una diğerlerinin
/// `identitySignPub`'ını yazar — üretimde bunu `key_bundle` akışı yapar.
class CallAuthFixture {
  final Map<String, SigningKeyPair> keys;
  final Map<String, TrustStore> stores;

  CallAuthFixture._(this.keys, this.stores);

  /// [memberIds] için karşılıklı güvenen kimlikler kurar.
  static Future<CallAuthFixture> create(List<String> memberIds) async {
    final keys = <String, SigningKeyPair>{};
    for (final id in memberIds) {
      keys[id] = await SigningKeyPair.generate();
    }
    final stores = <String, TrustStore>{};
    for (final id in memberIds) {
      final store = TrustStore();
      for (final other in memberIds) {
        if (other == id) continue;
        // TrustStore.observe'a verilen anahtar identitySignPub'dır (CONTRACT-C3).
        await store.observe(other, keys[other]!.publicKey, 0);
      }
      stores[id] = store;
    }
    return CallAuthFixture._(keys, stores);
  }

  /// [memberId] adına imzalayan, diğer üyeleri doğrulayabilen authenticator.
  CallAuthenticator authFor(String memberId) => TrustRootedCallAuthenticator(
        signer: keys[memberId]!,
        selfMemberId: memberId,
        trustStore: stores[memberId]!,
      );

  /// Peer'ın anahtarını DEĞİŞTİRİR — aktif MITM benzetimi. Bundan sonra o peer'ın
  /// imzaları [memberId] tarafında doğrulanmaz.
  Future<void> corruptPeerKeyFor(String memberId, String peerId) async {
    final sahte = await SigningKeyPair.generate();
    await stores[memberId]!.observe(peerId, sahte.publicKey, 1);
  }
}
