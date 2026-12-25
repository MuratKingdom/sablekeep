import 'dart:convert';

import 'group_sender_key.dart';
import 'client_crypto_bridge.dart';

/// View-once medya anahtarını peer'a taşıyan E2EE zarf payload'u.
/// TS `packages/client-crypto/src/media.ts` `{mk, meta}` profiliyle BİREBİR:
///   plaintext = JSON({ mk: <base64 media key>, meta: {mediaId, mimeType, sizeBytes, viewOnce, ttlSec} })
/// Server bu payload'u GÖREMEZ (Session ile sealed, opak CryptoEnvelope olarak relay edilir).
class MediaEnvelopePayload {
  final String mediaKey; // base64 XChaCha20-Poly1305 media key
  final String mediaId;
  final String mimeType;
  final int sizeBytes;
  final bool viewOnce;
  final int ttlSec;

  const MediaEnvelopePayload({
    required this.mediaKey,
    required this.mediaId,
    required this.mimeType,
    required this.sizeBytes,
    required this.viewOnce,
    required this.ttlSec,
  });
}

/// Zarfın DÜZ METİN gövdesi. Pairwise ve grup yolları AYNI gövdeyi kullanır —
/// yalnız mühürleme anahtarı farklıdır. Tek kaynak: iki yol arasında şema kayması olamaz.
String encodeMediaPayload(MediaEnvelopePayload payload) => jsonEncode({
      'mk': payload.mediaKey,
      'meta': {
        'mediaId': payload.mediaId,
        'mimeType': payload.mimeType,
        'sizeBytes': payload.sizeBytes,
        'viewOnce': payload.viewOnce,
        'ttlSec': payload.ttlSec,
      },
    });

/// Media key + metadata'yı Session ile mühürler → opak [CryptoEnvelope]. (1:1)
Future<CryptoEnvelope> createMediaEnvelope(
  E2eeSession session,
  SealParams params,
  MediaEnvelopePayload payload,
) =>
    session.seal(params, encodeMediaPayload(payload));

/// GRUP: media key + metadata'yı SENDER KEY ile mühürler (bir kez şifrele, odaya yayınla).
///
/// Blob zaten simetrik `mediaKey` ile şifrelidir; grupta çoğaltılması gereken tek şey
/// ANAHTAR ZARFIDIR. Sender-key ile mühürlendiğinde o da bir kez üretilip yayınlanır —
/// 100 kişilik odada bile O(1). Peer başına zarf çoğaltmaya gerek yoktur.
Future<CryptoEnvelope> createGroupMediaEnvelope(
  SenderKeyState senderKey,
  SealParams params,
  MediaEnvelopePayload payload, {
  required SigningKeyPair signer,
}) =>
    sealGroup(senderKey, params, encodeMediaPayload(payload), signer: signer);

/// GRUP: gönderenin sender key'iyle zarfı çözer; iç imza [signerPub] ile doğrulanır.
Future<MediaEnvelopePayload> openGroupMediaEnvelope(
  SenderKeyState senderKey,
  CryptoEnvelope env, {
  required String signerPub,
}) async =>
    _parseMediaPayload(await openGroup(senderKey, env, signerPub: signerPub));

/// Zarftan media key + metadata çözer (CLIENT-ONLY). Şema-dışı/eksik alan →
/// [DecryptError] (TS `openMediaEnvelope` gibi fail-closed; view-once/TTL bypass reddi).
Future<MediaEnvelopePayload> openMediaEnvelope(
  E2eeSession session,
  CryptoEnvelope env,
) async =>
    _parseMediaPayload(await session.open(env));

/// Düz metin gövdeyi ŞEMA DOĞRULAYARAK çözer (fail-closed). Pairwise ve grup ortak.
MediaEnvelopePayload _parseMediaPayload(String json) {
  final Object? obj;
  try {
    obj = jsonDecode(json);
  } on FormatException {
    throw DecryptError('malformed media envelope');
  }
  if (obj is! Map<String, dynamic>) throw DecryptError('malformed media envelope');
  final mk = obj['mk'];
  if (mk is! String || mk.isEmpty) throw DecryptError('malformed media envelope');
  final meta = obj['meta'];
  if (meta is! Map<String, dynamic>) {
    throw DecryptError('media metadata schema violation');
  }
  final mediaId = meta['mediaId'];
  final mimeType = meta['mimeType'];
  final sizeBytes = meta['sizeBytes'];
  final viewOnce = meta['viewOnce'];
  final ttlSec = meta['ttlSec'];
  if (mediaId is! String ||
      mediaId.isEmpty ||
      mimeType is! String ||
      mimeType.isEmpty ||
      sizeBytes is! int ||
      sizeBytes < 0 ||
      viewOnce is! bool ||
      ttlSec is! int ||
      ttlSec < 0) {
    throw DecryptError('media metadata schema violation');
  }
  return MediaEnvelopePayload(
    mediaKey: mk,
    mediaId: mediaId,
    mimeType: mimeType,
    sizeBytes: sizeBytes,
    viewOnce: viewOnce,
    ttlSec: ttlSec,
  );
}
