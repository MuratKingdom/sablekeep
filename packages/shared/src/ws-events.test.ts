import { describe, it, expect } from 'vitest';
import { parseClientEvent } from './ws-events.js';
import { CIPHER_ALG } from './crypto-envelope.js';

function validEnvelope() {
  return {
    v: 1,
    roomId: 'r1',
    senderId: 's1',
    epoch: 1,
    alg: CIPHER_ALG,
    nonce: 'bm9uY2U=',
    ct: 'Y2lwaGVydGV4dA==',
    ad: 'YWQ=',
    ts: 1234567890,
  };
}

describe('parseClientEvent', () => {
  it('geçerli auth event kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'auth', jwt: 'x.y.z', roomId: 'r1' }));
    expect(r.ok).toBe(true);
  });

  it('geçerli msg event (envelope yapısı) kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env: validEnvelope() }));
    expect(r.ok).toBe(true);
  });

  // ── CONTRACT-C3: key_bundle imzalı ephemeral alanları ZORUNLU ──────────────
  it('geçerli key_bundle (identitySignPub + ephPubSig ile) kabul edilir', () => {
    const r = parseClientEvent(
      JSON.stringify({
        t: 'key_bundle',
        roomId: 'r1',
        identityPub: 'aWRlbnRpdHlQdWI=',
        identitySignPub: 'c2lnblB1Yg==',
        ephPub: 'ZXBoUHVi',
        ephPubSig: 'c2ln',
      }),
    );
    expect(r.ok).toBe(true);
  });

  it('identitySignPub eksik key_bundle reddedilir (imzasız kimlik)', () => {
    const r = parseClientEvent(
      JSON.stringify({
        t: 'key_bundle',
        roomId: 'r1',
        identityPub: 'aWRlbnRpdHlQdWI=',
        ephPub: 'ZXBoUHVi',
        ephPubSig: 'c2ln',
      }),
    );
    expect(r.ok).toBe(false);
  });

  it('ephPubSig eksik key_bundle reddedilir (imzasız ephemeral)', () => {
    const r = parseClientEvent(
      JSON.stringify({
        t: 'key_bundle',
        roomId: 'r1',
        identityPub: 'aWRlbnRpdHlQdWI=',
        identitySignPub: 'c2lnblB1Yg==',
        ephPub: 'ZXBoUHVi',
      }),
    );
    expect(r.ok).toBe(false);
  });

  // ── CONTRACT-SIZECAPS: aşırı boyutlu key_bundle kripto alanları YAPISAL reddedilir ──
  it('boyut sınırını aşan key_bundle alanı reddedilir (DoS koruması)', () => {
    const r = parseClientEvent(
      JSON.stringify({
        t: 'key_bundle',
        roomId: 'r1',
        identityPub: 'A'.repeat(129), // identityPub.max(128) aşılır
        identitySignPub: 'c2lnblB1Yg==',
        ephPub: 'ZXBoUHVi',
        ephPubSig: 'c2ln',
      }),
    );
    expect(r.ok).toBe(false);
  });

  it('boyut sınırını aşan ephPubSig içeren key_bundle reddedilir (DoS koruması)', () => {
    const r = parseClientEvent(
      JSON.stringify({
        t: 'key_bundle',
        roomId: 'r1',
        identityPub: 'aWRlbnRpdHlQdWI=',
        identitySignPub: 'c2lnblB1Yg==',
        ephPub: 'ZXBoUHVi',
        ephPubSig: 'A'.repeat(257), // ephPubSig.max(256) aşılır
      }),
    );
    expect(r.ok).toBe(false);
  });

  it('sınır içindeki key_bundle alanları kabul edilir', () => {
    const r = parseClientEvent(
      JSON.stringify({
        t: 'key_bundle',
        roomId: 'r1',
        identityPub: 'A'.repeat(128), // tam sınır
        identitySignPub: 'A'.repeat(128),
        ephPub: 'A'.repeat(128),
        ephPubSig: 'A'.repeat(256), // tam sınır
      }),
    );
    expect(r.ok).toBe(true);
  });

  // ── CONTRACT-SIZECAPS: aşırı boyutlu envelope alanları YAPISAL reddedilir ───
  it('boyut sınırını aşan ct envelope reddedilir (DoS koruması)', () => {
    const env: any = validEnvelope();
    env.ct = 'A'.repeat(1_000_001); // ct.max(1_000_000) aşılır
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env }));
    expect(r.ok).toBe(false);
  });

  it('sınır içindeki büyük ct envelope kabul edilir', () => {
    const env: any = validEnvelope();
    env.ct = 'A'.repeat(1_000_000); // tam sınır
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env }));
    expect(r.ok).toBe(true);
  });

  it('boyut sınırını aşan nonce envelope reddedilir', () => {
    const env: any = validEnvelope();
    env.nonce = 'A'.repeat(65); // nonce.max(64) aşılır
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env }));
    expect(r.ok).toBe(false);
  });

  it('bilinmeyen event tipi reddedilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'unknown' }));
    expect(r.ok).toBe(false);
    if (!r.ok) expect(r.error).toBe('invalid_event');
  });

  it('kaldırılan join_waiting (tokenPlain) artık reddedilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'join_waiting', roomId: 'r1', tokenPlain: 'tg_secret' }));
    expect(r.ok).toBe(false);
  });

  it('bozuk JSON reddedilir', () => {
    const r = parseClientEvent('{not json');
    expect(r.ok).toBe(false);
    if (!r.ok) expect(r.error).toBe('invalid_json');
  });

  it('eksik alanlı msg (ct yok) reddedilir', () => {
    const env: any = validEnvelope();
    delete env.ct;
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env }));
    expect(r.ok).toBe(false);
  });

  it('geçerli media_offer (opak envelope) kabul edilir', () => {
    const r = parseClientEvent(
      JSON.stringify({ t: 'media_offer', roomId: 'r1', mediaId: 'm1', storageRef: 'media/r1/m1', env: validEnvelope() }),
    );
    expect(r.ok).toBe(true);
  });

  it('storageRef eksik media_offer reddedilir', () => {
    const r = parseClientEvent(
      JSON.stringify({ t: 'media_offer', roomId: 'r1', mediaId: 'm1', env: validEnvelope() }),
    );
    expect(r.ok).toBe(false);
  });

  it('media_opened/expired/deleted kabul edilir', () => {
    for (const t of ['media_opened', 'media_expired', 'media_deleted']) {
      const r = parseClientEvent(JSON.stringify({ t, roomId: 'r1', mediaId: 'm1' }));
      expect(r.ok).toBe(true);
    }
  });

  // ── CONTRACT-SIGNALING: V2 çağrı sinyalleşmesi (opak relay; sdp/candidate açılmaz) ──
  it('geçerli call_invite (audio) kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_invite', roomId: 'r1', media: 'audio' }));
    expect(r.ok).toBe(true);
  });

  it('geçerli call_invite (video) kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_invite', roomId: 'r1', media: 'video' }));
    expect(r.ok).toBe(true);
  });

  it('geçersiz media türlü call_invite reddedilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_invite', roomId: 'r1', media: 'hologram' }));
    expect(r.ok).toBe(false);
  });

  it('geçerli call_offer (opak sdp) kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_offer', roomId: 'r1', sdp: 'v=0\r\no=- 1 2 IN IP4 0.0.0.0\r\n', sdpSig: 'SIG_OPAQUE_MARKER' }));
    expect(r.ok).toBe(true);
  });

  it('boyut sınırını aşan sdp içeren call_offer reddedilir (.max DoS koruması)', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_offer', roomId: 'r1', sdp: 'A'.repeat(20001), sdpSig: 'SIG_OPAQUE_MARKER' }));
    expect(r.ok).toBe(false);
  });

  it('tam sınırdaki sdp içeren call_offer kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_offer', roomId: 'r1', sdp: 'A'.repeat(20000), sdpSig: 'SIG_OPAQUE_MARKER' }));
    expect(r.ok).toBe(true);
  });

  it('boş sdp içeren call_offer reddedilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_offer', roomId: 'r1', sdp: '', sdpSig: 'SIG_OPAQUE_MARKER' }));
    expect(r.ok).toBe(false);
  });

  it('geçerli call_answer (opak sdp) kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_answer', roomId: 'r1', sdp: 'v=0\r\no=- 3 4 IN IP4 0.0.0.0\r\n', sdpSig: 'SIG_OPAQUE_MARKER' }));
    expect(r.ok).toBe(true);
  });

  it('boyut sınırını aşan sdp içeren call_answer reddedilir (.max DoS koruması)', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_answer', roomId: 'r1', sdp: 'A'.repeat(20001), sdpSig: 'SIG_OPAQUE_MARKER' }));
    expect(r.ok).toBe(false);
  });

  it('geçerli ice_candidate (opak candidate) kabul edilir', () => {
    const r = parseClientEvent(
      JSON.stringify({ t: 'ice_candidate', roomId: 'r1', candidate: 'candidate:1 1 UDP 2130706431 10.0.0.1 54321 typ host' }),
    );
    expect(r.ok).toBe(true);
  });

  it('boyut sınırını aşan candidate içeren ice_candidate reddedilir (.max DoS koruması)', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'ice_candidate', roomId: 'r1', candidate: 'A'.repeat(4001) }));
    expect(r.ok).toBe(false);
  });

  it('tam sınırdaki candidate içeren ice_candidate kabul edilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'ice_candidate', roomId: 'r1', candidate: 'A'.repeat(4000) }));
    expect(r.ok).toBe(true);
  });

  it('geçerli call_end (her neden) kabul edilir', () => {
    for (const reason of ['hangup', 'declined', 'busy', 'failed', 'unsupported']) {
      const r = parseClientEvent(JSON.stringify({ t: 'call_end', roomId: 'r1', reason }));
      expect(r.ok).toBe(true);
    }
  });

  it('geçersiz neden içeren call_end reddedilir', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'call_end', roomId: 'r1', reason: 'exploded' }));
    expect(r.ok).toBe(false);
  });

  it('roomId eksik çağrı eventleri reddedilir', () => {
    expect(parseClientEvent(JSON.stringify({ t: 'call_invite', media: 'audio' })).ok).toBe(false);
    expect(parseClientEvent(JSON.stringify({ t: 'call_offer', sdp: 'v=0', sdpSig: 'SIG_OPAQUE_MARKER' })).ok).toBe(false);
    expect(parseClientEvent(JSON.stringify({ t: 'ice_candidate', candidate: 'candidate:1' })).ok).toBe(false);
  });
});

// ── CONTRACT-TARGETED-SIGNALING (grup mesh çağrısı) ────────────────────────
//
// Mesh'te A'nın B'ye yolladığı teklif C ve D'ye GİTMEMELİ (hepsi cevaplamaya kalkar).
// Bu yüzden çağrı sinyallerine OPSİYONEL `to` alanı eklendi.
//
// GERİYE UYUM ZORUNLU: `to` YOKSA eski yayın davranışı aynen sürer — sahadaki 1:1
// istemciler kırılmamalı. Bu testler hem yeni alanı hem geriye uyumu çiviler.
describe('çağrı sinyallerinde opsiyonel `to` (hedefli mesh yönlendirmesi)', () => {
  const örnekler: Array<Record<string, unknown>> = [
    { t: 'call_invite', roomId: 'r1', media: 'audio' },
    { t: 'call_offer', roomId: 'r1', sdp: 'v=0\r\n', sdpSig: 'SIG_OPAQUE_MARKER' },
    { t: 'call_answer', roomId: 'r1', sdp: 'v=0\r\n', sdpSig: 'SIG_OPAQUE_MARKER' },
    { t: 'ice_candidate', roomId: 'r1', candidate: 'candidate:1 1 UDP 1 1.2.3.4 1 typ relay' },
    { t: 'call_end', roomId: 'r1', reason: 'hangup' },
  ];

  for (const base of örnekler) {
    it(`${base.t}: \`to\` OLMADAN kabul edilir (1:1 geriye uyum)`, () => {
      expect(parseClientEvent(JSON.stringify(base)).ok).toBe(true);
    });

    it(`${base.t}: \`to\` İLE kabul edilir`, () => {
      const r = parseClientEvent(JSON.stringify({ ...base, to: 'member-123' }));
      expect(r.ok).toBe(true);
      if (r.ok) expect((r.event as { to?: string }).to).toBe('member-123');
    });

    it(`${base.t}: BOŞ \`to\` reddedilir`, () => {
      expect(parseClientEvent(JSON.stringify({ ...base, to: '' })).ok).toBe(false);
    });

    it(`${base.t}: aşırı uzun \`to\` reddedilir (DoS/şişirme koruması)`, () => {
      expect(parseClientEvent(JSON.stringify({ ...base, to: 'x'.repeat(65) })).ok).toBe(false);
    });
  }
});
