# PRODUCT_BRIEF.md

## 1. Tek cümle
TokenGate; token veya QR ile girilen, süreli, uçtan uca şifreli, ekran görüntüsü/kayıt/yansıtma korumalı ve sohbet bitince verisini temizleyen **niş güvenli görüşme odası** ürünüdür.

## 2. Ne DEĞİL?
- Genel mesajlaşma uygulaması değil (WhatsApp/Telegram/Signal alternatifi konumlanması yok).
- Kalıcı sosyal ağ / arkadaş listesi / profil ürünü değil.
- "Her şeyi gizleyen casus uygulama" değil.

**Neden bu karar?** Genel chat pazarı doymuş ve network-effect ile kazanılıyor; biz bunu yenemeyiz. Bizim değerimiz *bağlam* (geçici, hassas, yüksek güven gerektiren görüşme) ve *kullanım kolaylığı + ispatlanabilir gizlilik* kesişimi.

## 3. Hedef kullanım senaryoları (B2B/B2C niş)
- Avukat–müvekkil geçici görüşme odası
- Gayrimenkul özel fiyat / pazarlık odası
- Müteahhit–yatırımcı özel görüşme
- Şirket içi hassas teklif görüşmesi
- Tek kullanımlık belge/fotoğraf paylaşımı
- Token ile açılan güvenli grup odası

Ortak payda: **kısa ömürlü, yüksek hassasiyetli, kayıt bırakmaması istenen** iletişim.

## 4. Dürüstlük çizgisi (ürün iddiası vs teknik gerçeklik)
Bu, ürünün en kritik konumlandırma kararıdır.

### Kurulacak iddia
> "Desteklenen cihazlarda ekran görüntüsü, kayıt ve yansıtma engellenir veya içerik karartılır. Sohbet bitince uygulamanın kontrol ettiği sunucu ve cihaz verileri temizlenir."

### Kesinlikle kurulmayacak iddia
> "Hiçbir iz kalmaz, fiziksel kamerayla çekim engellenir, %100 veri yok olur."

**Neden?** Aşağıdakiler teknik olarak tamamen engellenemez ve aksini iddia etmek hem yalan hem yasal risktir:
- İkinci bir telefon/kamera ile fiziksel çekim
- Root/jailbreak cihazda OS korumalarının baypası
- OS açıkları / 0-day
- Üçüncü parti donanım kayıt cihazları (HDMI capture vb.)
- Yedekleme/forensic disk kurtarma

Bu sınır tüm pazarlama, UI metni ve sözleşmelerde aynen korunacaktır (bkz. RISK_REGISTER R-12, R-13).

## 5. Scope

### MVP (1:1 Zero-Trace + Secure Room temeli)
1. 1:1 Zero-Trace Room
2. Token/QR ile katılım
3. Owner approval / bekleme lobisi
4. Süreli sohbet odası (TTL)
5. Client-side key generation
6. Uçtan uca şifreli mesajlaşma
7. Server'da plaintext mesaj yok
8. Zero-Trace modda server-side message persistence yok
9. WebSocket memory relay
10. Tek görünümlük (view-once) güvenli medya viewer
11. Android FLAG_SECURE
12. iOS capture detection + black overlay
13. App switcher preview gizleme
14. Screenshot/recording/mirroring security event
15. Sohbet bitince token, geçici medya, session state, local key temizliği
16. Minimal admin health dashboard

### V1.5
- 2–10 kişilik Zero-Trace Group Room

### V2
- **1:1 uçtan uca şifreli sesli/görüntülü çağrı** (WebRTC DTLS-SRTP P2P; gateway yalnız sinyal (SDP/ICE)
  relay eder, coturn TURN yalnız çözemediği şifreli SRTP'yi zorunlu-relay ile iletir → sunucu/TURN ses/görüntü
  içeriği görmez, peer IP'leri gizli; çağrı efemeral — SDP/ICE/medya persist edilmez).
  **Dürüstlük kaydı:** canlı çağrı **karşı tarafça kaydedilebilir** (ikinci cihaz/OS kaydedici) — engellenemez;
  UI kalıcı "bu çağrı karşı tarafça kaydedilebilir" şeridi + AUP (ses=biyometrik, video=yüz). "Kaydedilemez /
  MITM-proof çağrı" iddiası KURULMAZ. **Yalnız 1:1; grup A/V GELECEK (SFrame/SFU), uygulanmadı.**
  Detay: [VOICE_VIDEO_SPEC.md](VOICE_VIDEO_SPEC.md), RISK_REGISTER R-24.
- 2–100 kişilik Secure Group Room (server yalnızca ciphertext saklar; oda bitince ciphertext + encrypted media silinir)

## 6. Başarı kriterleri (MVP)
- Bir avukat 60 sn içinde oda açıp müvekkiline QR/link gönderebiliyor.
- Müvekkil uygulamaya tek tıkla katılıp owner onayı sonrası şifreli konuşabiliyor.
- Zero-Trace odada hiçbir mesaj DB'ye düşmüyor (denetlenebilir).
- Desteklenen cihazlarda screenshot denemesinde içerik kararıyor + karşı tarafa event gidiyor.
- Oda kapanınca ilgili Redis/temp/medya kayıtları doğrulanabilir şekilde siliniyor.

## 7. Açık riskler (özet — detay RISK_REGISTER'da)
- Capture guard cihaz/OS'e bağımlıdır; garanti "best effort + detect"tir.
- Zero-Trace "her iki taraf online" gerektirir → UX sürtünmesi.
- E2EE grup ölçeklendirmesi (sender keys/MLS) ciddi kripto mühendisliği gerektirir.
- "Gizlilik ürünü" pazarlaması kötüye kullanım (suç koordinasyonu) çekebilir → kabul edilebilir kullanım politikası gerekir.
- (V2 A/V) Canlı sesli/görüntülü çağrı karşı tarafça kaydedilebilir (engellenemez; ses=biyometrik) → R-24; ve grup A/V E2EE (SFrame/SFU) ciddi mühendislik gerektirir → yalnız 1:1 hedeflenir.
