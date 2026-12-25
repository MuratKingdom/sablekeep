import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'client_crypto_bridge.dart';

/// Faz 6.18 — SENDER-KEYS grup E2EE (GROUP_ROOM_SPEC §6, "Secure Group ≤100").
///
/// NEDEN: pairwise E2EE N² maliyetlidir (100 üye → mesaj başı ~4950 şifreleme).
/// Sender-keys ile her gönderen KENDİ simetrik "sender key"iyle mesajı BİR KEZ şifreler
/// ve odaya YAYINLAR → mesaj başı maliyet O(1). Sender key, var olan PAIRWISE kanal
/// üzerinden her üyeye güvenle dağıtılır (Signal grup modeliyle aynı; custom protokol YOK).
///
/// GÜVENLİK MODELİ (dürüst):
///  - Sender key epoch-başınadır (per-message ratchet DEĞİL — MVP). Aynı epoch'ta her mesaj
///    RASTGELE 24-byte XChaCha nonce kullanır (nonce çakışması pratikte imkânsız).
///  - Forward secrecy: Zero-Trace'te mesaj PERSIST EDİLMEZ; yeni üye geçmiş ciphertext'i
///    hiç almadığından okuyamaz. Üye ÇIKINCA epoch rotasyonu (yeni sender key) ile çıkan
///    üye sonraki mesajları okuyamaz (post-compromise) — [SenderKeyState.rotate].
///  - AEAD AAD = roomId|epoch|senderId|ts → replay/cross-epoch karıştırma reddi.
///  - GÖNDEREN KİMLİĞİ (AUDIT_2026-10-05 B2): sender key odadaki her üyede olduğundan AEAD
///    tek başına "bu zarfı odadan BİRİ üretti" der, KİM ürettiğini söylemez. Bu yüzden iç yük,
///    gönderenin uzun-ömürlü Ed25519 `identitySignSec`'iyle imzalanır (çağrı SDP'si ve ephPub ile
///    AYNI kök). Alıcı TrustStore'daki `identitySignPub` ile doğrular; imza yoksa/bozuksa
///    zarf DÜŞER. İmza şifreli yükün İÇİNDEDİR → zarf şeması, gateway ve sunucu değişmez,
///    ve imza dışarıdan gözlemlenemez (yalnız oda üyeleri görür).
const String groupCipherAlg = 'senderkey-xchacha20poly1305';

/// İmzalı iç yükün başlığı. Başka bir imza bağlamıyla (SDP, ephPub) karışmasın diye imzalanan
/// yük de ayrı bir domain etiketiyle başlar.
const String _signedInnerTag = 'gs1';
const String groupSigDomain = 'sablekeep-group-msg-v1';

/// İmzalanan alan-ayrımlı yük. [plaintext] EN SONA konur (satır sonu içerebilir); önceki
/// alanlar satır sonu içermeyen opak kimlik/sayı/base64'tür.
String buildGroupSigPayload({
  required String roomId,
  required int epoch,
  required String senderId,
  required int ts,
  required String nonceB64,
  required String plaintext,
}) =>
    [groupSigDomain, roomId, '$epoch', senderId, '$ts', nonceB64, plaintext].join('\n');
const int _senderKeyLen = 32;
final _aead = Xchacha20.poly1305Aead();

/// Bir üyenin belirli epoch'taki sender key'i (32-byte simetrik AEAD anahtarı).
class SenderKeyState {
  final int epoch;
  final Uint8List key; // 32 byte; ASLA loglanmaz/serialize edilmez (dağıtım hariç)
  const SenderKeyState(this.epoch, this.key);

  /// Yeni epoch için taze sender key (üyelik değişiminde rotasyon).
  static Future<SenderKeyState> generate(int epoch) async {
    final sk = await _aead.newSecretKey();
    final bytes = await sk.extractBytes();
    return SenderKeyState(epoch, Uint8List.fromList(bytes));
  }

  /// Ham 32-byte anahtardan (pairwise kanaldan gelen dağıtım için).
  static SenderKeyState fromBytes(int epoch, Uint8List key) {
    if (key.length != _senderKeyLen) {
      throw CryptoError('invalid sender key length');
    }
    return SenderKeyState(epoch, key);
  }

  String get keyB64 => base64.encode(key);
  static Uint8List keyFromB64(String b64) => base64.decode(b64);
}

Uint8List _groupAd(String roomId, int epoch, String senderId, int ts) =>
    Uint8List.fromList(utf8.encode('$roomId|$epoch|$senderId|$ts'));

/// Grup mesajını GÖNDERENİN sender key'iyle mühürler → opak [CryptoEnvelope]
/// (alg=senderkey, epoch=sender key epoch'u). Bir kez şifrele, odaya yayınla.
/// İç yük [signer] (gönderenin kimlik imza çifti) ile imzalanır — zorunlu.
Future<CryptoEnvelope> sealGroup(
  SenderKeyState sk,
  SealParams p,
  String plaintext, {
  required SigningKeyPair signer,
  List<int>? fixedNonce,
}) async {
  final nonce = fixedNonce ?? _aead.newNonce();
  final sig = await signer.signPayload(buildGroupSigPayload(
    roomId: p.roomId,
    epoch: sk.epoch,
    senderId: p.senderId,
    ts: p.ts,
    nonceB64: base64.encode(nonce),
    plaintext: plaintext,
  ));
  return _seal(sk, p, '$_signedInnerTag\n$sig\n$plaintext', nonce);
}

/// YALNIZ TEST: imzasız eski formatta zarf üretir (imza düşürme saldırısının reddini kanıtlamak için).
@visibleForTesting
Future<CryptoEnvelope> debugSealGroupUnsigned(
  SenderKeyState sk,
  SealParams p,
  String plaintext,
) =>
    _seal(sk, p, plaintext, _aead.newNonce());

Future<CryptoEnvelope> _seal(
  SenderKeyState sk,
  SealParams p,
  String inner,
  List<int> nonce,
) async {
  final ad = _groupAd(p.roomId, sk.epoch, p.senderId, p.ts);
  final box = await _aead.encrypt(
    utf8.encode(inner),
    secretKey: SecretKey(sk.key),
    nonce: nonce,
    aad: ad,
  );
  final ct = Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
  return CryptoEnvelope(
    v: envelopeVersion,
    roomId: p.roomId,
    senderId: p.senderId,
    epoch: sk.epoch,
    alg: groupCipherAlg,
    ephPub: null,
    nonce: base64.encode(nonce),
    ct: base64.encode(ct),
    ad: base64.encode(ad),
    ts: p.ts,
  );
}

const int _macLen = 16; // Poly1305

/// Grup zarfını gönderenin sender key'iyle açar ve iç imzayı gönderenin [signerPub]'ıyla
/// (TrustStore'daki Ed25519 identitySignPub) doğrular. Epoch uyuşmazsa / yanlış anahtar /
/// bozuk ct / imza yok ya da tutmuyor → [DecryptError] (fail-closed; kısmi çıktı YOK).
Future<String> openGroup(
  SenderKeyState sk,
  CryptoEnvelope env, {
  required String signerPub,
}) async {
  final inner = await _open(sk, env);
  // Biçim: "gs1\n<imza b64>\n<plaintext>". İmzasız/başka biçim → red (geriye uyum YOK:
  // imzasız kabul etmek, saldırganın imzayı düşürerek korumayı kapatması demektir).
  final first = inner.indexOf('\n');
  final second = first < 0 ? -1 : inner.indexOf('\n', first + 1);
  if (second < 0 || inner.substring(0, first) != _signedInnerTag) {
    throw DecryptError('group signature missing');
  }
  final sig = inner.substring(first + 1, second);
  final plaintext = inner.substring(second + 1);
  final ok = await verifyPayloadSignature(
    buildGroupSigPayload(
      roomId: env.roomId,
      epoch: env.epoch,
      senderId: env.senderId,
      ts: env.ts,
      nonceB64: env.nonce,
      plaintext: plaintext,
    ),
    sig,
    signerPub,
  );
  if (!ok) throw DecryptError('group signature invalid');
  return plaintext;
}

Future<String> _open(SenderKeyState sk, CryptoEnvelope env) async {
  if (env.epoch != sk.epoch) {
    // Farklı epoch (rotasyon sonrası eski/yeni karışması) → sessizce reddet.
    throw DecryptError('sender key epoch mismatch');
  }
  final ad = _groupAd(env.roomId, env.epoch, env.senderId, env.ts);
  final ctMac = base64.decode(env.ct);
  if (ctMac.length < _macLen) throw DecryptError('ct too short');
  final cipherText = ctMac.sublist(0, ctMac.length - _macLen);
  final mac = Mac(ctMac.sublist(ctMac.length - _macLen));
  final box = SecretBox(cipherText, nonce: base64.decode(env.nonce), mac: mac);
  try {
    final clear = await _aead.decrypt(box, secretKey: SecretKey(sk.key), aad: ad);
    return utf8.decode(clear);
  } on SecretBoxAuthenticationError {
    throw DecryptError('group decryption failed');
  } on FormatException {
    throw DecryptError('group decryption failed');
  }
}
