import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// CLIENT-SIDE E2EE köprüsü — resmi **TG-WIRE-V1** profili.
/// Custom crypto YOK; yalnız `package:cryptography` standart primitive'leri:
///   X25519 (ECDH) + BLAKE2b-512 KDF (libsodium `crypto_kx` eşdeğeri) + XChaCha20-Poly1305
///   + Ed25519 (identity signing — CONTRACT-C3 ephemeral kimlik-doğrulaması).
/// MUTLAK: private key & shared secret CİHAZDAN ÇIKMAZ; server yalnız public key + opak ct görür.
///
/// KDF (TS `packages/client-crypto` referansı ile birebir; kanıt: interop.test.ts):
///   q       = X25519(selfEphSk, peerEphPub)                         // 32B ham scalarmult
///   keys64  = BLAKE2b-512( q ‖ clientEphPub ‖ serverEphPub )        // unkeyed
///   client: rx=keys64[0:32], tx=keys64[32:64]   server: yön ters
///   encrypt → tx, decrypt → rx
/// Rol: identityPub base64 karşılaştırması (küçük = client).
///
/// CONTRACT-C3 (MITM CRITICAL kapanışı): ephemeral değişimi uzun-ömürlü Ed25519 identity
/// SIGNING anahtarına bağlanır. `derive` türetmeden ÖNCE peer.ephPubSig'i doğrular ve
/// all-zero/low-order shared secret'i (libsodium gibi) fail-closed reddeder.
const String cipherAlg = 'x25519-xchacha20poly1305';
const int envelopeVersion = 1;
const int _keyLen = 32;
const int _macLen = 16; // Poly1305

final _x25519 = X25519();
final _aead = Xchacha20.poly1305Aead();
final _blake2b = Blake2b(); // 64 byte çıktı (BLAKE2b-512), unkeyed
final _ed25519 = Ed25519(); // identity signing (CONTRACT-C3)

String _b64(List<int> b) => base64.encode(b);
Uint8List _unb64(String s) => base64.decode(s);

/// Sabit-zamanlı all-zero kontrolü (erken çıkış YOK) — düşük-mertebe nokta tespiti.
bool _isAllZeroCt(List<int> b) {
  var acc = 0;
  for (final x in b) {
    acc |= x;
  }
  return acc == 0;
}

/// Identity/ephemeral X25519 anahtar çifti. publicKey paylaşılır; keyPair (private) yalnız bellekte.
class ClientKeyPair {
  final SimpleKeyPair keyPair;
  final String publicKey; // base64

  ClientKeyPair(this.keyPair, this.publicKey);

  static Future<ClientKeyPair> generate() async {
    final kp = await _x25519.newKeyPair();
    final pub = await kp.extractPublicKey();
    return ClientKeyPair(kp, _b64(pub.bytes));
  }

  /// Var olan private key'den (raw 32 byte) çift kurar — restore / interop test fixture.
  /// publicKey RFC 7748 X25519 ile yeniden türetilir (libsodium ile uyumlu).
  static Future<ClientKeyPair> fromPrivateKey(List<int> privateKey) async {
    final kp = await _x25519.newKeyPairFromSeed(privateKey);
    final pub = await kp.extractPublicKey();
    return ClientKeyPair(kp, _b64(pub.bytes));
  }
}

/// Uzun-ömürlü Ed25519 identity SIGNING çifti (CONTRACT-C3).
/// publicKey (identitySignPub) paylaşılır; private key CİHAZDAN ÇIKMAZ.
/// ephemeral X25519 key'i imzalayarak MITM ephemeral substitution'ı kapatır.
class SigningKeyPair {
  final SimpleKeyPair keyPair;
  final String publicKey; // base64 Ed25519 public signing key

  SigningKeyPair(this.keyPair, this.publicKey);

  static Future<SigningKeyPair> generate() async {
    final kp = await _ed25519.newKeyPair();
    final pub = await kp.extractPublicKey();
    return SigningKeyPair(kp, _b64(pub.bytes));
  }

  /// Sabit 32-byte seed'den çift kurar (interop test fixture / restore).
  static Future<SigningKeyPair> fromSeed(List<int> seed) async {
    final kp = await _ed25519.newKeyPairFromSeed(seed);
    final pub = await kp.extractPublicKey();
    return SigningKeyPair(kp, _b64(pub.bytes));
  }

  /// ephPub'ın HAM (decoded) baytlarını imzalar → detached 64B signature (base64).
  /// libsodium `crypto_sign_detached(rawBytes(ephPub), identitySignSec)` eşdeğeri.
  Future<String> signEphPub(String ephPubB64) async {
    final raw = _unb64(ephPubB64);
    final sig = await _ed25519.sign(raw, keyPair: keyPair);
    return _b64(sig.bytes);
  }

  /// CONTRACT-SDP-AUTH: alan-ayrımlı bir metin yükünü imzalar → detached 64B (base64).
  /// Çağrı sinyalizasyonu (SDP) bunu kullanır; imzalanan yük ephPub imzasıyla ASLA
  /// karışmaz çünkü yük kendi domain etiketiyle başlar (cross-protocol replay kapalı).
  Future<String> signPayload(String payload) async {
    final sig = await _ed25519.sign(utf8.encode(payload), keyPair: keyPair);
    return _b64(sig.bytes);
  }
}

/// CONTRACT-SDP-AUTH: [payload] üzerindeki detached imzayı peer'ın Ed25519 signing
/// public key'iyle doğrular. Bozuk base64 / geçersiz materyal → FALSE (fail-closed),
/// istisna sızdırmaz: çağıran her başarısızlığı aynı şekilde (çağrıyı düşürerek) işler.
Future<bool> verifyPayloadSignature(
  String payload,
  String sigB64,
  String signPubB64,
) async {
  try {
    final pub = SimplePublicKey(_unb64(signPubB64), type: KeyPairType.ed25519);
    final sig = Signature(_unb64(sigB64), publicKey: pub);
    return await _ed25519.verify(utf8.encode(payload), signature: sig);
  } on Object {
    return false;
  }
}

/// Kendi anahtar materyali: identity kx (rol için) + Ed25519 signing (CONTRACT-C3) + ephemeral.
/// TS `SelfKeys` ile aynı şekil (identitySignPub eklendi).
class SelfKeys {
  final String identityPub; // X25519 identity kx pub (rol)
  final ClientKeyPair eph; // X25519 ephemeral (KDF + ECDH)
  final String identitySignPub; // Ed25519 identity signing pub (base64)
  final SigningKeyPair sign; // Ed25519 signing çifti (CLIENT-ONLY)

  const SelfKeys({
    required this.identityPub,
    required this.eph,
    required this.identitySignPub,
    required this.sign,
  });

  /// Kalıcı TOHUMLARDAN kurar (SelfKeyStore): kimlik uzun ömürlüdür, ephemeral TAZEDİR.
  /// Ephemeral bilerek tohumlanmaz — ileri gizlilik her oturumda yeni ephemeral'a dayanır.
  static Future<SelfKeys> fromSeeds({
    required List<int> idSeed,
    required List<int> signSeed,
  }) async {
    final id = await ClientKeyPair.fromPrivateKey(idSeed);
    final sign = await SigningKeyPair.fromSeed(signSeed);
    final eph = await ClientKeyPair.generate();
    return SelfKeys(
      identityPub: id.publicKey,
      eph: eph,
      identitySignPub: sign.publicKey,
      sign: sign,
    );
  }

  /// Tüm kimlik+imza+ephemeral materyalini BİR KEZ üretir (app.dart bunu RETAIN eder).
  /// Kalıcılık İSTENİYORSA SelfKeyStore.loadOrCreate() kullanılır; bu yol demo/test içindir.
  static Future<SelfKeys> generate() async {
    final id = await ClientKeyPair.generate();
    final eph = await ClientKeyPair.generate();
    final sign = await SigningKeyPair.generate();
    return SelfKeys(
      identityPub: id.publicKey,
      eph: eph,
      identitySignPub: sign.publicKey,
      sign: sign,
    );
  }

  /// Bu tarafın PUBLIC key bundle'ı — ephPub kendi Ed25519 signing key'iyle imzalanır (CONTRACT-C3).
  /// key_bundle event'iyle relay üzerinden peer'a taşınır (private/shared İÇERMEZ).
  Future<PublicKeyBundle> publicBundle() async {
    final ephPubSig = await sign.signEphPub(eph.publicKey);
    return PublicKeyBundle(
      identityPub,
      eph.publicKey,
      identitySignPub: identitySignPub,
      ephPubSig: ephPubSig,
    );
  }
}

/// WS key_bundle ile taşınan PUBLIC veriler (private/shared İÇERMEZ).
/// CONTRACT-C3: identitySignPub + ephPubSig eklendi (imzalı ephemeral).
class PublicKeyBundle {
  final String identityPub;
  final String ephPub;
  final String identitySignPub; // base64 Ed25519 public signing key
  final String ephPubSig; // base64 detached sig = sign(rawBytes(ephPub), identitySignSec)

  const PublicKeyBundle(
    this.identityPub,
    this.ephPub, {
    required this.identitySignPub,
    required this.ephPubSig,
  });
}

class SealParams {
  final String roomId;
  final String senderId;
  final int epoch;
  final int ts;
  final String? ephPub; // gönderenin session ephemeral public key'i (opsiyonel taşıma)
  const SealParams({
    required this.roomId,
    required this.senderId,
    required this.epoch,
    required this.ts,
    this.ephPub,
  });
}

/// Server'ın TAŞIYACAĞI opak envelope. `ct` server tarafından AÇILAMAZ.
class CryptoEnvelope {
  final int v;
  final String roomId;
  final String senderId;
  final int epoch;
  final String alg;
  final String? ephPub;
  final String nonce;
  final String ct;
  final String ad;
  final int ts;

  const CryptoEnvelope({
    required this.v,
    required this.roomId,
    required this.senderId,
    required this.epoch,
    required this.alg,
    this.ephPub,
    required this.nonce,
    required this.ct,
    required this.ad,
    required this.ts,
  });

  Map<String, dynamic> toJson() => {
        'v': v,
        'roomId': roomId,
        'senderId': senderId,
        'epoch': epoch,
        'alg': alg,
        if (ephPub != null) 'ephPub': ephPub,
        'nonce': nonce,
        'ct': ct,
        'ad': ad,
        'ts': ts,
      };

  static CryptoEnvelope fromJson(Map<String, dynamic> j) => CryptoEnvelope(
        v: j['v'] as int,
        roomId: j['roomId'] as String,
        senderId: j['senderId'] as String,
        epoch: j['epoch'] as int,
        alg: j['alg'] as String,
        ephPub: j['ephPub'] as String?,
        nonce: j['nonce'] as String,
        ct: j['ct'] as String,
        ad: j['ad'] as String,
        ts: j['ts'] as int,
      );
}

class DecryptError implements Exception {
  final String message;
  DecryptError([this.message = 'decryption failed']);
  @override
  String toString() => 'DecryptError: $message';
}

class CryptoError implements Exception {
  final String message;
  CryptoError(this.message);
  @override
  String toString() => 'CryptoError: $message';
}

/// Oturum: libsodium `crypto_kx` eşdeğeri yönlü anahtarlar. tx ile şifrele, rx ile çöz.
/// Shared secret CİHAZDA kalır; rx/tx asla serialize edilmez.
class E2eeSession {
  final SecretKey _rx;
  final SecretKey _tx;
  final Set<String> _seenNonces = {};
  E2eeSession._(this._rx, this._tx);

  static Future<E2eeSession> derive(SelfKeys self, PublicKeyBundle peer) async {
    if (self.identityPub == peer.identityPub) {
      throw CryptoError('self and peer identity must differ');
    }

    // ── CONTRACT-C3 (1): peer ephemeral key'ini uzun-ömürlü Ed25519 identity SIGNING
    // key ile doğrula. İmza rawBytes(ephPub) üzerinedir. BAŞARISIZ → türetme YOK
    // (imzasız/MITM ephemeral reddi; relay artık ephPub'ı sessizce değiştiremez).
    final bool ephAuthentic;
    try {
      final peerSignPub =
          SimplePublicKey(_unb64(peer.identitySignPub), type: KeyPairType.ed25519);
      final sig = Signature(_unb64(peer.ephPubSig), publicKey: peerSignPub);
      ephAuthentic = await _ed25519.verify(_unb64(peer.ephPub), signature: sig);
    } on Object {
      // Bozuk base64 / geçersiz imza materyali → fail-closed (kimliksiz peer).
      throw CryptoError('unauthenticated peer ephemeral key');
    }
    if (!ephAuthentic) {
      throw CryptoError('unauthenticated peer ephemeral key');
    }

    final isClient = self.identityPub.compareTo(peer.identityPub) < 0;

    final selfEphPub = _unb64(self.eph.publicKey);
    final peerEphPub = _unb64(peer.ephPub);

    // q = X25519(selfEphSk, peerEphPub) — ham shared secret (cihazda kalır).
    final List<int> q;
    try {
      final sharedKey = await _x25519.sharedSecretKey(
        keyPair: self.eph.keyPair,
        remotePublicKey: SimplePublicKey(peerEphPub, type: KeyPairType.x25519),
      );
      q = await sharedKey.extractBytes();
    } on Object {
      // libsodium fail-closed: geçersiz/düşük-mertebe nokta → türetme reddi.
      throw CryptoError('low-order/all-zero shared secret');
    }

    // ── CONTRACT-C3 (2): all-zero / low-order shared secret reddi (libsodium gibi).
    // q sıfırsa peer düşük-mertebe nokta yolladı → oturum türetme (contributory KDF sızıntısı).
    if (_isAllZeroCt(q)) {
      throw CryptoError('low-order/all-zero shared secret');
    }

    final clientEphPub = isClient ? selfEphPub : peerEphPub;
    final serverEphPub = isClient ? peerEphPub : selfEphPub;

    final msg = Uint8List(q.length + clientEphPub.length + serverEphPub.length)
      ..setRange(0, q.length, q)
      ..setRange(q.length, q.length + clientEphPub.length, clientEphPub)
      ..setRange(q.length + clientEphPub.length,
          q.length + clientEphPub.length + serverEphPub.length, serverEphPub);

    final digest = await _blake2b.hash(msg);
    final keys64 = digest.bytes;
    if (keys64.length != 2 * _keyLen) {
      throw CryptoError('unexpected kdf length: ${keys64.length}');
    }
    final k0 = keys64.sublist(0, _keyLen);
    final k1 = keys64.sublist(_keyLen, 2 * _keyLen);

    final rx = isClient ? k0 : k1;
    final tx = isClient ? k1 : k0;

    // CONTRACT-C3 (2, sözleşme lafzı): yönlü anahtarları 32 sıfır bayta sabit-zaman karşılaştır.
    if (_isAllZeroCt(rx) || _isAllZeroCt(tx)) {
      throw CryptoError('low-order/all-zero shared secret');
    }

    return E2eeSession._(SecretKey(rx), SecretKey(tx));
  }

  Uint8List _ad(String roomId, int epoch, String senderId, int ts) =>
      Uint8List.fromList(utf8.encode('$roomId|$epoch|$senderId|$ts'));

  /// `fixedNonce` YALNIZ deterministik interop test vektörü içindir; üretimde verilmez (CSPRNG).
  Future<CryptoEnvelope> seal(SealParams p, String plaintext, {List<int>? fixedNonce}) async {
    final ad = _ad(p.roomId, p.epoch, p.senderId, p.ts);
    final nonce = fixedNonce ?? _aead.newNonce(); // 24 byte XChaCha
    final box = await _aead.encrypt(
      utf8.encode(plaintext),
      secretKey: _tx,
      nonce: nonce,
      aad: ad,
    );
    // ct = cipherText ‖ mac (libsodium combined mode ile birebir)
    final ct = Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
    return CryptoEnvelope(
      v: envelopeVersion,
      roomId: p.roomId,
      senderId: p.senderId,
      epoch: p.epoch,
      alg: cipherAlg,
      ephPub: p.ephPub,
      nonce: _b64(nonce),
      ct: _b64(ct),
      ad: _b64(ad),
      ts: p.ts,
    );
  }

  Future<String> open(CryptoEnvelope env) async {
    final nonceKey = env.nonce;
    if (_seenNonces.contains(nonceKey)) throw DecryptError('nonce replay');
    final ad = _ad(env.roomId, env.epoch, env.senderId, env.ts);
    final ctMac = _unb64(env.ct);
    if (ctMac.length < _macLen) throw DecryptError('ct too short');
    final cipherText = ctMac.sublist(0, ctMac.length - _macLen);
    final mac = Mac(ctMac.sublist(ctMac.length - _macLen));
    final box = SecretBox(cipherText, nonce: _unb64(env.nonce), mac: mac);
    try {
      final clear = await _aead.decrypt(box, secretKey: _rx, aad: ad);
      _seenNonces.add(nonceKey);
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      throw DecryptError();
    } on FormatException {
      throw DecryptError();
    }
  }
}
