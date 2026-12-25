# THREAT_MODEL.md

## 1. Varlıklar (assets)
- A1: Mesaj plaintext'i
- A2: Medya içeriği
- A3: Private key / shared secret
- A4: Token (oda erişim bileti)
- A5: Katılımcı kimliği / metadata
- A6: Server altyapısı (availability)

## 2. Saldırgan profilleri
- **T1 — Pasif ağ dinleyici:** trafiği dinler. Mitigasyon: TLS + E2EE → ciphertext görür.
- **T2 — Honest-but-curious / ihlal edilmiş server:** diske düşeni okur. Mitigasyon: Zero-Trace'te içerik yok, Secure'da sadece ciphertext + FS.
- **T3 — Kötü niyetli oda üyesi (insider):** meşru katılımcı; içeriği screenshot/kamera ile dışarı taşır. Mitigasyon: capture guard (sınırlı), security event, paranoid mode kick. **Residual: fiziksel kamera engellenemez.**
- **T4 — Token avcısı:** token'ı tahmin/ele geçirmeye çalışır. Mitigasyon: 256-bit entropy, hash storage, TTL, single-use, waiting-room (token tek başına chat'e sokmaz).
- **T5 — MITM (oda kurulumunda):** key exchange'i araya girip değiştirir. Mitigasyon: TLS pinning + (V1) out-of-band safety number / key fingerprint doğrulama.
- **T6 — Cihaz hırsızı / forensic:** ele geçen cihazdan veri çıkarır. Mitigasyon: secure storage, local key wipe, gallery'ye yazmama. **Residual: root/forensic tam engellenemez.**
- **T7 — DoS:** gateway/relay'i boğar. Mitigasyon: rate limit, bağlantı kotası, oda boyutu limiti.
- **T8 — Kötüye kullanım (abuse):** ürünü suç koordinasyonu için kullanma. Mitigasyon: AUP, abuse reporting, yasal süreç (içerik veremeyiz ama hesap/oda metadata aksiyonu alınabilir).

## 3. STRIDE özeti

| Kategori | Tehdit | Mitigasyon |
|----------|--------|-----------|
| **S**poofing | Sahte katılımcı/owner | Token-hash doğrulama, owner approval, identity key |
| **T**ampering | Mesaj/oda durumu değiştirme | AEAD (bütünlük), epoch, signed events |
| **R**epudiation | "Ben göndermedim" | Minimal — gizlilik ürünü olduğu için aşırı non-repudiation istemiyoruz; security event log yeterli |
| **I**nfo disclosure | İçerik sızması | E2EE, no-plaintext, no-log, push body yok |
| **D**oS | Relay boğma | Rate limit, kota, TTL |
| **E**levation | Viewer → owner yetkisi | RBAC, server-side rol kontrolü, epoch |

## 4. Saldırı yüzeyleri ve kontroller
- **Token üretim/dağıtım:** entropy, hash-at-rest, kısa TTL, tek kullanım, QR'ı log'lamama.
- **Key exchange:** TLS pinning, fingerprint doğrulama (V1).
- **Realtime relay:** auth handshake, oda üyeliği server-side doğrulama, ciphertext-only.
- **Media pipeline:** client-side encrypt, EXIF strip, TTL blob, view-once enforcement.
- **Capture guard:** FLAG_SECURE / isCaptured detect + black overlay + event.
- **Admin:** ayrı auth, MFA, IP allowlist, content erişimi yok.
- **Logs/push:** içerik yasak.

## 5. Açıkça kabul edilen residual risk'ler
Bu liste ürünün **dürüstlük çizgisidir** — pazarlamada gizlenmez:

| ID | Residual risk | Neden engellenemez |
|----|---------------|--------------------|
| RR-1 | İkinci cihazla fiziksel ekran çekimi | Yazılım kapsamı dışı |
| RR-2 | Root/jailbreak'te guard baypası | OS güven temeli yok |
| RR-3 | OS açığı / 0-day | Kontrolümüzde değil |
| RR-4 | Donanım HDMI/capture cihazı | Yazılım göremez |
| RR-5 | Cihaz forensic kurtarma | OS/donanım katmanı |
| RR-6 | Metadata (kim-kiminle-ne zaman) | Relay için minimum gerekli; tam gizlenmesi ürün dışı (Tor benzeri değiliz) |
| RR-7 | Web client'ta screenshot | Tarayıcı engelleyemez (web bu yüzden ertelendi) |

## 6. Doğrulanabilirlik
- Zero-Trace "no persistence" iddiası **denetlenebilir** olmalı: kod review + DB write yokluğunun testle ispatı + (ileride) bağımsız güvenlik denetimi.
- **Neden?** Gizlilik ürününde güven = ispat. İddia ettiğimiz şeyin testi yoksa iddia geçersizdir.
