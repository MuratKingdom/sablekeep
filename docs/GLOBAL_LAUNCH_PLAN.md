# Global Yayın Planı — Sablekeep (Android / Google Play)

> Tarih: 2026-10-05 · Durum: TASLAK (onay bekliyor)
> Bağlam: Proje müşteri pilotu olarak geliştirildi, satış yapılmadı. Ürün sahibi kendi adına
> geliştirip Google Play'de global yayına çıkaracak. Pilot hali `Projeler\tokengate-yedek-2026-10-05\`
> klasöründe yedekli. İlk hedef yalnız Android; iOS sonraya bırakıldı.

## 0. Değişmezler (pilotten devralınan, global sürümde de korunur)

- Plaintext sunucuya gitmez; private key cihazdan çıkmaz; Zero-Trace odada persistence yok (HANDOFF §1).
- Dürüstlük çizgisi (PRODUCT_BRIEF §4): "iz kalmaz / kaydedilemez" iddiası kurulmaz. Bu kural mağaza
  metinleri ve tüm çeviriler için de geçerli.
- Oda yaşam döngüsü olay tabanlı, süre yok (DECISION_2026-08-16). Premium tasarımı süre üzerine KURULMAZ.

## 1. Mevcut durum (2026-10-05)

| Alan | Durum |
|---|---|
| 1:1 + grup oda (≤100, sender keys), token/QR/link, owner onayı | ✅ main'de |
| View-once medya, capture guard (FLAG_SECURE) | ✅ main'de |
| 1:1 sesli/görüntülü arama | ✅ main'de |
| Grup (mesh) arama UI — Faz 6.21 | ✅ main'e merge edilmiş; gerçek çok-cihaz testi raporlanmamış |
| Çoklu dil | ❌ yok — tüm metinler Türkçe ve kod içinde sabit |
| Push bildirim | ❌ yok — yalnız uygulama açıkken yerel bildirim (`core/notify/`) |
| Gelir modeli / Play Billing | ❌ yok |
| Flutter testleri | ✅ 258/258 (CI kapısı) |
| TS testleri | ✅ typecheck temiz, 611 geçti / 3 atlandı (Docker smoke) |

> **2026-10-05 denetimi sırayı değiştirdi** — güncel faz sırası ve yayın engelleri için
> [AUDIT_2026-10-05_GLOBAL_READINESS.md](AUDIT_2026-10-05_GLOBAL_READINESS.md) §6'ya bakın.

## 2. Fazlar (önerilen sıra)

### G0 — Zemin
- Ayrı GitHub repo'su (pilot repo'su dondurulur) ve CI'ın yeni repo'da çalışması.
- `pnpm install`; TS 611 + Flutter 258 test yeşil (doğrulandı 2026-10-05). `pnpm.overrides` uyarısı zararsız:
  aynı override'lar `pnpm-workspace.yaml`'da da var ve CI `check:overrides` ile senkronu kontrol ediyor.
- Yeni Play upload key + Play App Signing; `key.properties` pilot keystore'undan ayrılır.
- `applicationId` kararı: `com.foxroot.sablekeep` Play'de hiç yayınlanmadı → kullanılabilir. Yayından sonra değişmez.
- Sürüm şeması: `1.0.0+N` (pilot etiketleri bırakılır).
- **Google Play kapalı testini erken başlat:** yeni kişisel geliştirici hesaplarında üretime çıkmadan önce
  en az 12 test kullanıcısıyla 14 gün kapalı test zorunlu. Bu süre geliştirmeyle paralel işlesin.

### G1 — Çoklu dil (EN + TR)
- `flutter_localizations` + `gen-l10n` (ARB: `app_en.arb`, `app_tr.arb`); cihaz dili, yoksa İngilizce.
- Tüm UI metinleri ARB'ye taşınır; sunucu hata mesajları istemcide hata koduna göre çevrilir.
- Güvenlik ve dürüstlük metinleri (çağrı şeridi, capture uyarıları) birebir anlamla çevrilir ve gözden geçirilir.
- Test: iki dilde widget testleri; uzun İngilizce metinlerde taşma (RenderFlex) kontrolü.
- Önce yapılır, çünkü sonraki fazlarda eklenecek tüm yeni ekranlar doğrudan iki dilli yazılır.

### G2 — Grup arama doğrulama ve sertleştirme
- Kod main'de; eksik olan gerçek cihaz kanıtı. 3–4 fiziksel cihazla mesh çağrı testi.
- Mesh'in pratik üst sınırı ölçülür (genelde 4–6 kişi) ve üst sınır olarak konur. Daha büyük grup için SFU ayrı bir iş.
- Zayıf ağda, TURN üzerinden ve arka plana geçişte davranış.

### G3 — Push bildirim (gizliliğe uygun)
- FCM **data-only, içeriksiz** "uyandırma" push'u: gönderen adı, oda adı, mesaj metni push'ta YOK.
  Uygulama uyanır, WS'e bağlanır, içeriği E2EE kanaldan çeker, yerel bildirimi kendisi gösterir.
- FCM token yalnız oda üyeliğine bağlı tutulur ve oda kapanınca wipe job'u ile silinir (invariant #3 ile uyumlu).
- **Karar kaydı gerekir:** Google, push zamanlamasını (metadata) görür. Bu, tehdit modeline ve gizlilik politikasına yazılır.
- Gerekenler: Firebase projesi (ürün sahibi açar), sunucuda FCM HTTP v1 gönderici (worker), Android 13+ bildirim izni.

### G4 — Gelir modeli (Premium)
- Google Play Billing (`in_app_purchase`), abonelik (aylık/yıllık).
- Satın alma **sunucu tarafında doğrulanır** (Google Play Developer API), çünkü limitler sunucuda uygulanıyor.
  Kullanıcı hesabı yok → yetki, cihaz kimliğine (0.4.2-identity) ve satın alma token'ına bağlanır; restore akışı şart.
- Premium'a ne gireceği **ürün kararı** (aşağıda §3).
- Play politikası: dijital özellikler yalnız Play Billing ile satılır; harici ödeme linki yok.

### G5 — Mağaza ve uyumluluk
- Gizlilik politikası (EN + TR, herkese açık URL) ve Data Safety formu. Push ve Billing eklendikten sonra kesinleşir.
- İçerik derecelendirmesi, hedef kitle (18+ önerilir), mağaza görselleri ve açıklama (dürüstlük çizgisiyle).
- İzin gerekçeleri: kamera, mikrofon, bildirim, foreground service (arama).
- Kötüye kullanım: rapor/engelleme mekanizması ve kullanım şartları (Play, kullanıcılar arası iletişim
  uygulamalarında bunu sorar).
- Sunucu: genel trafik için kapasite, rate-limit, izleme (mevcut healthcheck üzerine).

## 3. Ürün sahibinin vermesi gereken kararlar

1. **Premium kapsamı.** Öneri: Ücretsiz = 1:1 oda + küçük grup (ör. 5 kişi) + 1:1 arama.
   Premium = büyük grup (≤100), grup arama, view-once medya boyut limiti artışı, aynı anda birden çok oda.
2. **Fiyat ve bölgeler.** Play bölgesel fiyatlandırması kullanılacak mı; hangi ülkelerde yayın.
3. **Marka.** "Sablekeep" adı ve logosu global yayında kullanılacak mı; alan adı `sablekeep.com` hazır.
4. **Push metadata riski** (G3) kabul ediliyor mu.
5. **Ayrı repo** adı ve görünürlüğü (private önerilir).

## 4. Riskler

- Kullanıcılar arası şifreli iletişim uygulamaları Play incelemesinde daha sıkı denetlenir; moderasyon
  ve rapor mekanizması olmadan red riski var (G5).
- Mesh grup arama büyük gruplarda ölçeklenmez; G2'de üst sınır konmazsa kötü deneyim.
- Push, "Zero-Trace" söylemiyle çelişiyor gibi görünebilir; dürüst ve açık anlatılmalı.
- Fiziksel cihaz testleri (R-23, 2+ cihaz) hâlâ açık; yayından önce kapanmalı.

## 13. Yayın kanalları (launch channels)

> Eklendi 2026-10-06 (mobile-app-ship skill §13'ün Sablekeep'e uyarlanmış hali). Varsayılan durum
> "kimse indirmiyor"dur; reklam bütçesi yok, tek geliştirici. Mağaza metinleri `docs/store/`, site
> `apps/web/`, beyanlar `docs/PLAY_DECLARATIONS.md`, cihaz testleri `docs/DEVICE_TEST.md`.
>
> **Premium ile çakışma uyarısı:** mağaza metni ve site bugünkü sürümü anlatır (oda 2–100 kişi, grup
> aramaları dahil, ücretsiz). §3/1'deki Premium önerisi büyük grupları ve grup aramayı ücretli yapıyor; bu
> karar uygulanırsa `docs/store/*` ve `apps/web` aynı sürümde güncellenmeli, yoksa mağaza metni yanıltıcı olur.

### 13.0 Her kanalda geçerli kurallar

- **Dürüstlük çizgisi pazarlamada da geçerli.** "İz bırakmaz", "izlenemez", "anonim", "ekran görüntüsü
  alınamaz", "%100 güvenli", "askeri düzey", "Zero-Trace" YOK. Her paylaşımda "desteklenen cihazlarda" ve
  "karşı taraf ekranı başka cihazla çekebilir / aramayı kaydedebilir" dürüstlüğü korunur. Bu, gizlilik
  topluluklarında güven kazandıran asıl farktır — saklanmaz, öne çıkarılır.
- **Avukat/emlak kitlesine hukuki vaat yok:** "KVKK uyumlu", "avukat-müvekkil gizliliğini garanti eder"
  gibi ifadeler kullanılmaz. Söylenen: "tek bir hassas görüşme için şifreli, geçici oda".
- **Premium/ücretli özellik vaadi yok** (henüz yapılmadı). Push yok, iOS yok — sorulursa dürüstçe "yok".
- **Ölçüm analitik SDK'sı olmadan:** Play Console (mağaza ziyaretçisi, dönüşüm, ülke/kaynak bazında
  kurulum), Search Console (site), Product Hunt istatistikleri ve elle tutulan bir tablo (kanal → tarih →
  link → gelen yorum/kurulum). Kişisel veri toplanmaz; ilk 100 tablosunda yalnızca kişinin kendi verdiği
  iletişim kanalı durur.
- Play linki kanal bazında UTM ile verilir (Play Console'un edinme raporunda görünür):
  `https://play.google.com/store/apps/details?id=com.foxroot.sablekeep&utm_source=<kanal>&utm_campaign=launch`
  (ör. `reddit`, `producthunt`, `site`, `press`). Site ve davet sayfasındaki linkler için de aynısı
  (apps/web ve infra/join-page değişikliği olarak ayrıca yapılır).

### 13.1 Kanallar

| # | Kanal | Ne yapılır | Ne zaman |
|---|---|---|---|
| 1 | **Play kapalı test (12 × 14 gün)** | Yeni kişisel hesapta üretime çıkmanın ön koşulu. Testçi kaynakları: arkadaş/aile, Flutter TR toplulukları, r/AndroidClosedTesting ve r/alphaandbetausers (karşılıklı test kültürü — karşılığını ver). Testçilerden iki telefonla gerçek oda açmalarını iste; sadece kurup bırakmak Google'ın "anlamlı test" sorularında zayıf kalır. | Hemen (1. hafta), 14 gün kesintisiz |
| 2 | **Play ön kayıt (pre-registration)** | Mağaza sayfası (5 dil) + ekran görüntüleri hazır olunca açılır; ön kayıt yapanlara yayın günü Play bildirim gönderir. **[VERIFY]** Yeni kişisel hesaplarda ön kayıt büyük olasılıkla ancak üretim erişimi (kapalı test şartı) onaylandıktan sonra açılabilir; açılamıyorsa doğrudan yayına geçilir. | Üretim erişimi gelir gelmez |
| 3 | **Tek sayfa site + SSS (AI-cevap görünürlüğü)** | `apps/web` apex'e alınır (README'deki öneri). SSS cevapları tek başına alıntılanabilir yazıldı (schema.org FAQPage microdata); Search Console'a EN + TR eklenir. Asistanlar "şifreli, hesapsız, geçici sohbet uygulaması" sorusunda bu sayfayı kaynak gösterebilsin diye SSS her sürümde güncellenir (README'deki "Facts to re-check" listesi). | 1. hafta |
| 4 | **Build in public** | X + LinkedIn (isteğe bağlı Bluesky/Mastodon — gizlilik kitlesi orada). Haftada 3 kısa, somut paylaşım; her biri tek bir öğrenim + harness görseli. Konu havuzu: "Neden push kullanmıyoruz (Google metadata'yı görürdü) ve bedeli olan kalıcı bildirim"; "FLAG_SECURE gerçek cihazda: Samsung kaydı hiç başlatmadı, Xiaomi görüntüyü kararttı ama sesi kaydetti"; "Uygulamaya 'neyi koruyamaz' sayfası koyduk"; "Play'in 12 testçi × 14 gün kuralı"; "Hesapsız uygulamada şikâyet ve engelleme". | 1. haftadan itibaren sürekli |
| 5 | **Reddit — önce yardım, sonra paylaşım** | Hesap 2–3 hafta önceden aktif olmalı; ilgili başlıklarda gerçekten faydalı cevaplar. Hedefler ve kurallar: **r/privacy** (öz-tanıtım fiilen yasak — yalnız katkı, ürün linki yok), **r/PrivacyGuides** (eski r/privacytoolsIO topluluğu; araç önerileri resmi süreçle ve açık kaynak/denetim bekler — bugünkü haliyle tanıtım yapılmaz, yalnız tartışma), **r/androidapps** (geliştirici paylaşımına kurallarla izin var — flair ve sıklık kuralları okunur), **r/SideProject**, **r/alphaandbetausers** (testçi). Gönderi biçimi: "Hesapsız, geçici E2EE oda uygulaması yaptım — 'neyi koruyamaz' kısmını doğru anlatabildim mi?" Sınırları açıkça yazan, geri bildirim isteyen metin; her yoruma cevap. Oy istenmez, ikinci hesap kullanılmaz. | 2–4. hafta (hesap ısıtma 1. haftadan) |
| 6 | **Product Hunt** | Tek güne yoğunlaşmış hazırlıklı lansman (13.3). | 4. hafta, Salı–Çarşamba |
| 7 | **Türk toplulukları** | Technopat ve DonanımHaber forumlarında geliştirici/uygulama bölümleri ("Yaptım, geri bildirim?" başlığı, kurallar önce okunur); Flutter Türkiye Telegram/Discord/meetup; LinkedIn TR (kişisel hesap, geliştirici hikâyesi); Webrazzi/Webtekno/ShiftDelete'ye basın e-postası (13.4). Ekşi Sözlük'e ürün girdisi yazılmaz (reklam algısı ters teper). | 2–3. hafta |
| 8 | **Niş: avukatlar ve emlak danışmanları** | Kitle ürünü aramıyor; somut senaryoyla ulaşılır. Avukat: LinkedIn'deki hukukçu bağlantılar, baroların genç avukat toplulukları ve grupları (yöneticiden izin alarak), hukuk teknolojisi bültenleri. Emlak: emlak danışmanı Facebook/WhatsApp grupları (izinle), ofis bazında birebir demo. Mesaj: "Müvekkille/alıcıyla tek bir hassas konuyu kalıcı bir sohbet geçmişi oluşturmadan konuşmak için." Görsel olarak harness ekranları (FLAG_SECURE yüzünden ekran kaydı yok). Hukuki uygunluk vaadi YOK. Hedef: 10 profesyonelle 15 dk görüşme → ne eksik, ne için kullanırdı? | 2–4. hafta |
| 9 | **İlk 100 kullanıcı elle** | Her tanışılan kullanıcıya birebir mesaj: "Merhaba X, Sablekeep'i denedin mi? Kimle, ne için kullandın? Nerede takıldın?" Uygulamada hesap/analitik olmadığı için kullanıcıları tanımayız — bu 100 kişi kapalı testçiler, Reddit/PH yorumcuları, forum cevaplayanlar ve görüşülen profesyonellerden gelir. Cevaplar tabloya (kanal, kullanım amacı, takıldığı yer). | Sürekli, ilk 4 hafta yoğun |
| 10 | **Uygulama içi değerlendirme (in_app_review)** | Henüz yok (SHIP_PROGRESS 4.15). Kural: yalnız **başarılı bir oturumdan sonra** — oda normal kapandı (hata/bağlantı kopması değil) ve en az bir mesaj iki yönlü gitti veya bir arama bağlandı — wipe özetinde "Ana sayfaya dön"e basıldıktan sonra; **ilk oturumda asla**, **90 günde en fazla bir kez** (son istek tarihi yalnız cihazda tutulur), hata ekranından sonra asla. Google'ın kendi kotası dialogu göstermeyebilir; akış buna bağlanmaz. Play yorumlarına 48 saat içinde, dürüstlük çizgisiyle cevap. | v1.0.1 |
| 11 | **Referral** | Ürünün kendisi döngü: her oda en az bir yeni kişiye davet linki → `join.sablekeep.com` → "Get Sablekeep on Google Play". Yapılacaklar: davet sayfasındaki Play linkine `utm_source=join_page` (infra işi), paylaşım metninin net kalması, davet sayfasının uygulama kurulu değilken hızlı ve anlaşılır olması (DEVICE_TEST S11). **Ödül/teşvik yok** — Premium yokken verilecek bir şey yok ve "davet et, kazan" kurgusu gizlilik ürününde güven kaybettirir. Premium çıkınca yeniden değerlendirilir. | Yayınla birlikte |
| 12 | **5 dilde mağaza sayfası** | `docs/store/` (EN, TR, DE, ES, FR). DE/ES/FR'de "uygulama İngilizce ve Türkçe" notu var; her dil bir anadil konuşucusuna okutulur. | Yayın öncesi |

Bilinçli olarak kapsam dışı: ücretli reklam; influencer; "yorum yaz → DM" otomasyonu (gizlilik kitlesinde
spam algısı); çapraz tanıtım (uygun ortak bulunursa sonra); YouTube Shorts (FLAG_SECURE yüzünden ekran kaydı
yok — ileride kamerayla çekilmiş kısa demolarla); üniversite kulüpleri (hedef kitle profesyonel/hassas görüşme).

### 13.2 4 haftalık takvim (2026-10-06 → 2026-11-01)

| Hafta | Tarih | İşler | Çıktı / ölçüt |
|---|---|---|---|
| 1 | 6–12 Eki | Kapalı test kanalını aç, 12+ testçiyi davet et (14 gün sayacı başlar). `apps/web` apex'e deploy + Search Console. DEVICE_TEST blocker satırları (S10 App Links, S14, S22). PLAY_DECLARATIONS demo videolarını iki telefon + kamerayla çek. Reddit/X/LinkedIn'de ürün linksiz katkılar başlar; ilk build-in-public paylaşımı. | 12+ testçi aktif; site yayında; demo videoları YouTube'da (liste dışı) |
| 2 | 13–19 Eki | Mağaza sayfası 5 dilde + 8 ekran görüntüsü (SCREENSHOTS.md; harness eklemeleri) + feature graphic. DE/ES/FR okutma. Testçilerle birebir görüşmeler. Türk forumlarında "geri bildirim" başlığı (kapalı test davetiyle). 5 avukat + 5 emlak danışmanına birebir ulaşma. | Mağaza sayfası hazır; ≥ 10 testçi geri bildirimi; ≥ 5 profesyonel görüşmesi planlandı |
| 3 | 20–26 Eki | 14 gün dolunca (≈ 20 Eki) üretim erişimi başvurusu; gelirse ön kaydı aç, gelmezse kapalı testte düzeltmeleri yayınla. Basın listesi + e-postalar hazır (13.4). Product Hunt sayfası "coming soon" + galeri + maker yorumu taslağı. r/androidapps / r/SideProject geri bildirim gönderisi (kurallara uygunsa). | Üretim erişimi başvurusu yapıldı; PH taslağı hazır |
| 4 | 27 Eki–1 Kas | Üretim yayını (aşamalı: %20 → %100, çökme yoksa). Yayın günü: ön kayıtlılara Play bildirimi, X/LinkedIn duyurusu, basın e-postaları. Aynı hafta Salı/Çarşamba Product Hunt günü. Her yoruma cevap; ilk 100 tablosu güncellenir. | Yayın; PH günü tamam; ilk hafta kurulum ve mağaza dönüşümü not edildi; v1.0.1 (in_app_review dahil) planlandı |

> Takvim kapalı test onayına bağlıdır: Google üretim erişimini geciktirirse 4. hafta kayar. Product Hunt ve
> basın **yayından sonra** yapılır — indirme linki çalışmayan bir lansman yapılmaz.

### 13.3 Product Hunt günü

- **Gün:** Salı veya Çarşamba. PH günü 00:01 Pasifik saatinde başlar = **10:01 Türkiye saati**; gün
  ertesi sabah 10:00'a kadar sürer. İlk 4 saat ve TR akşamı (ABD öğlen) bilgisayar başında olunur.
- **Hazırlık (önceki hafta):** isim "Sablekeep"; tagline (≤ 60): "Private, end-to-end encrypted rooms for
  sensitive conversations"; açıklama mağaza kısa açıklamasıyla aynı dürüstlükte; galeri 1270×760: harness
  ekranlarından 4–5 çerçeveli görsel (ilki: "Talk privately. The server can't read a word.") + 1 dürüstlük
  görseli ("What it can't do"); kamerayla çekilmiş 30–60 sn iki telefonlu video; konular Privacy, Android,
  Messaging. Maker profili tamamlanmış ve birkaç hafta önceden aktif.
- **Maker yorumu:** kim olduğun (Türkiye'de tek geliştirici), neden yaptın (hesap açmadan tek seferlik
  hassas görüşme), nasıl çalışır (oda → davet → onay → konuş → kapat), **neyi yapamaz** (başka cihazla
  çekim, arama sesi, cihaz yedekleri), push neden yok ve bedeli (kalıcı bildirim), istenen geri bildirim
  ("Bu sınırları doğru anlatıyor muyuz?").
- **Gün içi:** 10:01 yayın → ilk 2 saat her yoruma cevap; 12:00 X/LinkedIn/topluluklarda "bugün PH'de,
  geri bildirim bekliyorum" (doğrudan "oy verin" denmez — PH kuralı); teknik sorulara kısa ve doğru
  cevaplar (X25519, XChaCha20-Poly1305, Ed25519; aramalar WebRTC DTLS-SRTP); akşam teşekkür + öğrenilenler.
- **Sonrası:** her öneri tabloya; PH yorumcuları (iletişim verdilerse) "ilk 100" listesine.

### 13.4 Basın e-postası şablonu (EN; TR sürümü aynı yapıda)

**Konu:** Sablekeep: an Android app for one-off private conversations, with no account and an honest list of what it can't protect

> Hi {{first name}},
>
> Sablekeep is a new Android app for conversations that shouldn't live forever in a chat history: you open
> an end-to-end encrypted room, share an invite link or code, approve everyone who joins, and when the room
> closes the data the app controls is deleted from the phones and from the server. There's no account,
> phone number or email, no ads, no analytics SDKs and no third-party push service. Rooms hold up to 100
> people, with voice and video calls, view-once photos and safety-number verification built in.
>
> What may interest your readers is what it doesn't claim. The app tells users up front that screenshot
> protection only works on supported devices, that nobody can stop the other person filming the screen with
> a second phone or recording a call's audio, and why it shows a persistent notification instead of using
> Google's push service. It's aimed at people like lawyers and real-estate agents who need one sensitive
> conversation without swapping phone numbers, and at privacy-minded users.
>
> I'm {{name}}, an independent developer in Turkey, and I built it alone. Sablekeep is free on Google Play
> ({{play link with utm_source=press}}) in English and Turkish; screenshots and a short demo video are here:
> {{press kit link}}. I'm happy to answer technical questions or set up a test room with you.
>
> {{name}} · {{email}} · https://sablekeep.com

Tek görsel (ekran görüntüsü #1, çerçeveli) gövdeye; ek dosya yerine link. Liste 15–20 hedefli adresle
sınırlı (TR: Webrazzi, Webtekno, ShiftDelete, Donanım Arşivi, LOG; EN: Android Police / Android Authority
ipucu adresleri, gizlilik bültenleri). Takip e-postası en fazla bir kez, 5 gün sonra.
