import { describe, it, expect } from 'vitest';
import {
  parseClientEvent,
  msgAckEventSchema,
  deliveryFailedEventSchema,
  CLIENT_MSG_ID_MAX,
} from './ws-events.js';
import { CIPHER_ALG } from './crypto-envelope.js';

// 2.5 — teslim durumu: istemci mesaj kimliği (cid) + msg_ack sözleşmesi.
// cid ŞİFRELİ ZARFIN DIŞINDA durur (rastgele, içeriksiz). Geriye uyum için OPSİYONEL.

function env() {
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

// 16 rastgele bayt → base64url (dolgusuz) = 22 karakter.
const CID = 'q83vEjRWeJq83vEjRWeJqw';

describe('msg.cid (istemci mesaj kimliği)', () => {
  it('cid OLMADAN msg hâlâ geçerli (eski istemci / review-bot geriye uyum)', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env: env() }));
    expect(r.ok).toBe(true);
  });

  it('base64url cid ile msg kabul edilir ve cid korunur', () => {
    const r = parseClientEvent(JSON.stringify({ t: 'msg', env: env(), cid: CID }));
    expect(r.ok).toBe(true);
    if (r.ok && r.event.t === 'msg') expect(r.event.cid).toBe(CID);
  });

  it('boş cid reddedilir', () => {
    expect(parseClientEvent(JSON.stringify({ t: 'msg', env: env(), cid: '' })).ok).toBe(false);
  });

  it('aşırı uzun cid reddedilir (şişirme koruması)', () => {
    const long = 'a'.repeat(CLIENT_MSG_ID_MAX + 1);
    expect(parseClientEvent(JSON.stringify({ t: 'msg', env: env(), cid: long })).ok).toBe(false);
  });

  it('base64url alfabesi dışındaki cid reddedilir (içerik taşıyamasın)', () => {
    for (const bad of ['has space', 'a/b+c', 'ünicode', 'x=']) {
      expect(parseClientEvent(JSON.stringify({ t: 'msg', env: env(), cid: bad })).ok).toBe(false);
    }
  });

  it('string olmayan cid reddedilir', () => {
    expect(parseClientEvent(JSON.stringify({ t: 'msg', env: env(), cid: 42 })).ok).toBe(false);
  });
});

describe('media_offer.cid', () => {
  const base = { t: 'media_offer', roomId: 'r1', mediaId: 'm1', storageRef: 'ref', env: env() };
  it('cid OLMADAN geçerli (geriye uyum)', () => {
    expect(parseClientEvent(JSON.stringify(base)).ok).toBe(true);
  });
  it('cid ile geçerli; bozuk cid reddedilir', () => {
    expect(parseClientEvent(JSON.stringify({ ...base, cid: CID })).ok).toBe(true);
    expect(parseClientEvent(JSON.stringify({ ...base, cid: 'a b' })).ok).toBe(false);
  });
});

describe('msg_ack (sunucu → gönderen)', () => {
  it('geçerli şekil: { t, cid, delivered:int>=0 }', () => {
    expect(msgAckEventSchema.safeParse({ t: 'msg_ack', cid: CID, delivered: 1 }).success).toBe(true);
    expect(msgAckEventSchema.safeParse({ t: 'msg_ack', cid: CID, delivered: 0 }).success).toBe(true);
  });

  it('negatif / kesirli / eksik delivered reddedilir', () => {
    expect(msgAckEventSchema.safeParse({ t: 'msg_ack', cid: CID, delivered: -1 }).success).toBe(false);
    expect(msgAckEventSchema.safeParse({ t: 'msg_ack', cid: CID, delivered: 1.5 }).success).toBe(false);
    expect(msgAckEventSchema.safeParse({ t: 'msg_ack', cid: CID }).success).toBe(false);
  });

  it('cid zorunludur (ack korelasyonsuz olamaz)', () => {
    expect(msgAckEventSchema.safeParse({ t: 'msg_ack', delivered: 1 }).success).toBe(false);
  });
});

describe('delivery_failed (cid ile korelasyon)', () => {
  it('cid OPSİYONEL: eski şekil geçerli kalır', () => {
    expect(deliveryFailedEventSchema.safeParse({ t: 'delivery_failed', reason: 'peer_offline' }).success).toBe(true);
  });

  it('cid ile geçerli', () => {
    expect(
      deliveryFailedEventSchema.safeParse({ t: 'delivery_failed', reason: 'rate_limited', cid: CID }).success,
    ).toBe(true);
  });

  it('bilinmeyen reason reddedilir', () => {
    expect(deliveryFailedEventSchema.safeParse({ t: 'delivery_failed', reason: 'nope', cid: CID }).success).toBe(false);
  });
});
