// Grup çağrısı kapasite sabitleri — TEK KAYNAK.
//
// MİMARİ: Çağrı MESH'tir (her cihaz odadaki her kişiye AYRI akış gönderir). Ortada
// akışları birleştiren bir sunucu (SFU) YOKTUR — olsaydı sunucu sesi/görüntüyü açabilirdi
// ve ürünün çekirdek vaadi (E2EE) çökerdi. Bedeli: yük katılımcı sayısıyla doğrusal artar
// ve cihazın fiziksel sınırına çarpar. Bu sayılar SUNUCU MALİYETİ değil, CİHAZ sınırıdır.
//
// VİDEO neden 4:
//  - Mesh'te peer başına AYRI encoder örneği açılır (track paylaşılsa bile libwebrtc
//    PeerConnection başına kodlar). Orta segment Android SoC'de eşzamanlı DONANIM video
//    encoder örneği tipik 2-4'tür; sonrasında yazılım kodlamaya düşülür, ısınma ve kare
//    düşmesi başlar.
//  - 360p ~600 kbps kabulüyle N=4 → 3 giden akış ≈ 1.8 Mbps sürekli UPLOAD. Türkiye'de
//    tipik mobil upload 1-3 Mbps olduğu için bu zaten sınırdadır.
//
// SES neden 6:
//  - Opus ~32-40 kbps (RTP/SRTP/TURN başlıkları dahil). N=6 → 5 giden ≈ 200 kbps.
//    Darboğaz bant genişliği değil; PeerConnection/ICE/DTLS/TURN allocation SAYISI ve pil.
//  - Teorik olarak 8 savunulabilir, ama GERÇEK CİHAZ ÖLÇÜMÜMÜZ YOK. Ölçülmemiş bir sayıyı
//    ürün sınırı yapmak dürüstlük ilkesini zorlar. Pilotta ölçülünce burada TEK SATIR
//    değişip 8'e çıkabilir — UI metni bu sabitten okur, hardcode edilmez.

/** Sesli grup çağrısına katılabilecek EN FAZLA kişi (arayan dahil). */
export const CALL_MAX_AUDIO_PARTICIPANTS = 6;

/** Görüntülü grup çağrısına katılabilecek EN FAZLA kişi (arayan dahil). */
export const CALL_MAX_VIDEO_PARTICIPANTS = 4;

/**
 * Bir cihazın aynı anda kurabileceği EN FAZLA peer bağlantısı = ses sınırı - 1.
 *
 * UYGULAMA DURUMU (dürüstçe): bu sınır şu an YALNIZ İSTEMCİDE uygulanır
 * (`CallRoster.hasRoom` → kapasite dolunca `busy`). Gateway bunu fan-out tavanı
 * olarak UYGULAMAZ; kötü niyetli bir istemci daha fazla farklı hedefe sinyal
 * gönderebilir (sinyal hacmi yine `signalingPerSec` rate-limit'iyle sınırlıdır).
 *
 * Sunucu tarafı tavan bilerek ertelendi: uygulanması gateway'in ÇAĞRI DURUMU
 * tutmasını gerektirir ve bu, "sunucu çağrı durumu tutmaz / sosyal grafi sunucuya
 * açılmaz" mimari kararıyla çelişir. Karar verilmeden sabit "uygulanıyor" gibi
 * gösterilmemelidir.
 */
export const CALL_MAX_PEER_CONNECTIONS = CALL_MAX_AUDIO_PARTICIPANTS - 1;

/** Verilen medya türü için katılımcı üst sınırı. */
export function callParticipantLimit(video: boolean): number {
  return video ? CALL_MAX_VIDEO_PARTICIPANTS : CALL_MAX_AUDIO_PARTICIPANTS;
}
