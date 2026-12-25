import { describe, it, expect } from 'vitest';
import {
  CALL_MAX_AUDIO_PARTICIPANTS,
  CALL_MAX_VIDEO_PARTICIPANTS,
  CALL_MAX_PEER_CONNECTIONS,
  callParticipantLimit,
} from './call-limits.js';

// Kapasite sabitleri TEK KAYNAK'tır: UI metni, gateway fan-out tavanı ve dokümanlar
// buradan okur. Sayılar hardcode edilirse birbirinden kayar ve kullanıcıya yanlış
// söz verilir — bu testler o kaymayı ve mantık ihlallerini yakalar.

describe('çağrı kapasite sabitleri', () => {
  it('VİDEO sınırı SES sınırından DÜŞÜK olmalı (video encoder darboğazı daha erken dolar)', () => {
    expect(CALL_MAX_VIDEO_PARTICIPANTS).toBeLessThan(CALL_MAX_AUDIO_PARTICIPANTS);
  });

  it('grup çağrısı anlamlı olacak kadar büyük (en az 3 kişi)', () => {
    expect(CALL_MAX_VIDEO_PARTICIPANTS).toBeGreaterThanOrEqual(3);
  });

  it('peer bağlantı tavanı = ses sınırı - 1 (kendisi hariç herkes)', () => {
    expect(CALL_MAX_PEER_CONNECTIONS).toBe(CALL_MAX_AUDIO_PARTICIPANTS - 1);
  });

  it('callParticipantLimit medya türüne göre doğru sınırı verir', () => {
    expect(callParticipantLimit(false)).toBe(CALL_MAX_AUDIO_PARTICIPANTS);
    expect(callParticipantLimit(true)).toBe(CALL_MAX_VIDEO_PARTICIPANTS);
  });

  it('mesh gerçekçiliği: sınırlar makul aralıkta (ölçülmemiş büyük sayı yazılmamış)', () => {
    // Mesh'te yük katılımcı sayısıyla artar; 10+ kişilik mesh mobilde gerçekçi değildir.
    expect(CALL_MAX_AUDIO_PARTICIPANTS).toBeLessThanOrEqual(8);
    expect(CALL_MAX_VIDEO_PARTICIPANTS).toBeLessThanOrEqual(6);
  });
});
