# Sablekeep — Child Safety Standards / Çocuk Güvenliği Standartları

> **DRAFT — requires review by a lawyer before publication.** See [README.md](README.md).
> This is the public "child sexual abuse and exploitation (CSAE) standards" page that Google Play requires
> for social and communication apps. It must be published at a public URL (e.g.
> https://sablekeep.com/child-safety) and that URL entered in Play Console.
> `{{double braces}}` = placeholder. **[VERIFY]** = depends on features or facts not confirmed on 2026-10-05
> (reporting flow re-checked against the app on 2026-10-06). Public HTML copies: `infra/legal-site/`.
> English first, Turkish second.

---

# PART A — ENGLISH

**Sablekeep Child Safety Standards**
Effective date: {{EFFECTIVE_DATE}} · Last updated: 2026-10-06 (draft)

## 1. Zero tolerance

Sablekeep has **zero tolerance for child sexual abuse and exploitation (CSAE)**. It is strictly prohibited
to use Sablekeep to:

- create, share, request, store or promote **child sexual abuse material (CSAM)** of any kind, including
  drawn, computer-generated or AI-generated material depicting minors;
- **groom** a minor, i.e. build contact or trust with a minor for sexual purposes;
- **sexually extort** ("sextort") a minor or threaten to share sexual images of a minor;
- **traffic** or advertise minors for sexual purposes, or arrange to meet a minor for sexual purposes;
- sexualise minors in any other way, or share content that facilitates any of the above.

Sablekeep is for adults only (**18+**). Violations lead to the measures in section 4 and, where the law
requires or permits, to a report to the authorities.

## 2. How Sablekeep works, and what this means for safety

Sablekeep rooms are **end-to-end encrypted**: messages, photos and calls are encrypted on users' devices
and we do not hold the keys. We are honest about the consequence:

- We **cannot see or scan** the content of rooms, and we cannot use automated detection (such as hash
  matching) on content we cannot see.
- Rooms are temporary: when a room closes, its server-side records and encrypted media are deleted, and we
  cannot recover them.

Our protection therefore relies on: **user reports** (which can include content the reporter can see on
their own device), owner controls in each room, limits that make mass abuse harder, and fast action on what
we are told. Users also remain free to go directly to the police.

## 3. How to report

- **In the app:** in the room, press and hold a message from the person (or tap the ⋮ menu → **Report or
  block**, or use the menu on a view-once photo they sent), then choose **Report**.
  1. Choose the reason **Child safety**. The app reminds you: if a child is in immediate danger, contact
     local emergency services first.
  2. Tick the messages from that person that you want to include (the 20 most recent selected messages
     are included) and, if you like, add details.
  3. Tap **Send report by email**. Your own email app opens with a draft to abuse@sablekeep.com, with the
     subject "Sablekeep report: Child safety". The draft contains the reason, the room ID, a short label
     for the reported member, the messages you selected (with times) and your note. You review it and send
     it yourself. If no email app is installed, the report text is copied so you can paste it into an
     email.
  4. Afterwards the app offers to **block** that person on your device.

  Photos are **never** attached by the app. If you report a view-once photo, the report only says that
  you flagged it. Only you decide whether to send a report and what it contains. The report does not go
  through the Sablekeep servers; it is an ordinary email from your account to ours.
- **By email without the app:** childsafety@sablekeep.com — describe what happened and, if possible, the
  time and the member label (such as "Member 3f2a") shown in the app. **Never attach or forward images of
  CSAM** to us or anyone else; describe them instead. We will tell you how to proceed, or refer you to the
  authorities.
- **Directly to authorities:** you can always report to your local police, to the National Center for
  Missing & Exploited Children (NCMEC) CyberTipline at https://report.cybertip.org, to an INHOPE member
  hotline in your country (https://www.inhope.org), or, in Turkey, to İhbar Web (https://www.ihbarweb.org.tr)
  or the police [VERIFY current Turkish channels]. If a child is in immediate danger, call your local
  emergency number first.

## 4. How we act on reports

Reports from the app arrive at abuse@sablekeep.com; the subject line names the reason, so "Child safety"
reports can be picked out at once. We treat CSAE reports as top priority and aim to review them within
{{TARGET_RESPONSE_TIME — e.g. 24 hours}}. If the report is credible we will, as far as we are technically
able:

1. **Close the room** and **revoke all of its invites**, if it still exists, so nobody can join or continue
   in it. Rooms close by themselves soon after everyone leaves, so often the room will already be gone.
   [VERIFY: there is no operator tool for this yet — closing a room today requires a manual server-side
   operation by the developer.]
2. **Keep people out where we can.** Sablekeep has no accounts and our servers keep no lasting device
   identifier, so we cannot reliably ban a person from the service. Room owners can remove members, and
   every user can block a person on their own device, which also rejects that person's requests to join
   rooms the user owns.
3. **Preserve** the report email and the material in it, together with any related technical data we still
   hold at that moment (for example room and member identifiers and timestamps, if the room still exists),
   in a restricted, access-controlled place separate from the general inbox and from room data, for the
   period the law requires ({{PRESERVATION_PERIOD — e.g. at least 1 year, VERIFY}}), so it can be provided
   to law enforcement. [VERIFY: decide and set up this restricted store.] This is the only case in which we
   keep data about a room after it would otherwise be deleted.
4. **Report** apparent CSAM to the **NCMEC CyberTipline** and/or to the **competent national authorities**
   (in Turkey, the authorities designated by Turkish law; in the EU, the competent authority of the relevant
   Member State), as applicable law requires [VERIFY: which reporting obligations apply to an individual
   developer in Turkey, and NCMEC electronic-service-provider registration].
5. **Cooperate** with valid legal requests from law enforcement. We can only provide what we actually hold:
   reported material, and the limited metadata in our [Privacy Policy](PRIVACY_POLICY.md) for rooms that
   still exist. We cannot decrypt content.

We do not notify the reported person when doing so could hinder an investigation or put a child at risk.
Staff (currently: the developer) who review reports access only the material needed to act, and do not
copy it outside the restricted store.

## 5. Prevention measures in the product

- **Adults only (18+)**, stated in our [Terms of Use](TERMS_OF_USE.md) and store listing; content rating
  set accordingly [VERIFY in Play Console].
- **No public discovery:** there is no user search, no public rooms and no directory. A person can only join
  a room with an invite **and** the room owner's approval.
- **Owner controls:** room owners approve or reject join requests and can remove members.
- **Report and block in every room:** press and hold a message to report or block its sender.
- **Age confirmation:** on first launch, the app asks every user to confirm they are 18 or older and to
  accept the Terms of Use before they can use it. (This is a self-declaration; without accounts we cannot
  verify age.)
- **Limits** on how fast rooms can be created and joined, how many people can wait to join, and how much
  media a room can hold, to make mass abuse harder.
- **View-once media** with EXIF metadata removed on the device.

## 6. Compliance with child safety laws

We comply with applicable child safety laws in the countries where Sablekeep is offered, including
obligations to report CSAM and to preserve evidence where they apply to us. Relevant frameworks include
{{LAWYER TO CONFIRM — e.g. Turkish Criminal Code art. 103 and 226, Law No. 5651, US 18 U.S.C. § 2258A,
EU rules applicable to interpersonal communication services}} [VERIFY].

## 7. Designated child safety contact

- **Name / role:** {{CHILD_SAFETY_CONTACT_NAME}}, developer and operator of Sablekeep
- **Email:** childsafety@sablekeep.com {{CONFIRM_MAILBOX_IS_LIVE_AND_MONITORED}}
- This person is authorised to speak on our child safety practices, receive notifications from Google Play
  and authorities, and act on reports.

## 8. Changes

We review these standards when the product changes and at least once a year. The current version is always
at https://sablekeep.com/child-safety.

---
---

# PART B — TÜRKÇE

**Sablekeep Çocuk Güvenliği Standartları**
Yürürlük tarihi: {{EFFECTIVE_DATE}} · Son güncelleme: 2026-10-06 (taslak)

## 1. Sıfır tolerans

Sablekeep, **çocukların cinsel istismarına ve sömürüsüne (CSAE) karşı sıfır tolerans** uygular.
Sablekeep'i aşağıdaki amaçlarla kullanmak kesinlikle yasaktır:

- çizim, bilgisayarla ya da yapay zekâyla üretilmiş olanlar dahil, çocukları konu alan her türlü **çocuk
  cinsel istismarı materyali (CSAM)** üretmek, paylaşmak, istemek, saklamak ya da teşvik etmek;
- bir çocukla cinsel amaçla iletişim kurup güvenini kazanmaya çalışmak (**grooming**);
- bir çocuğa **cinsel içerikli şantaj** yapmak ya da bir çocuğun cinsel görüntülerini paylaşmakla tehdit
  etmek;
- çocukları cinsel amaçla **ticarete konu etmek** ya da reklamını yapmak, bir çocukla cinsel amaçla
  buluşma ayarlamak;
- çocukları başka herhangi bir şekilde cinselleştirmek ya da yukarıdakileri kolaylaştıran içerik paylaşmak.

Sablekeep yalnızca yetişkinler (**18+**) içindir. İhlaller 4. bölümdeki önlemlerle ve kanunun gerektirdiği
ya da izin verdiği durumlarda makamlara bildirimle sonuçlanır.

## 2. Sablekeep nasıl çalışır ve bunun güvenlik açısından anlamı

Sablekeep odaları **uçtan uca şifrelidir**: Mesajlar, fotoğraflar ve aramalar kullanıcıların cihazlarında
şifrelenir; anahtarlar bizde değildir. Bunun sonucunu açıkça söylüyoruz:

- Odaların içeriğini **göremez ve tarayamayız**; göremediğimiz içerik üzerinde otomatik tespit (örneğin
  özet/hash eşleştirme) yapamayız.
- Odalar geçicidir: Oda kapanınca sunucudaki kayıtları ve şifreli medyası silinir; bunları geri
  getiremeyiz.

Bu yüzden korumamız şunlara dayanır: **kullanıcı şikâyetleri** (şikâyet eden kişinin kendi cihazında
görebildiği içeriği de içerebilir), her odadaki sahip denetimleri, toplu kötüye kullanımı zorlaştıran
sınırlar ve bize bildirilene hızla müdahale. Kullanıcılar her zaman doğrudan polise de başvurabilir.

## 3. Nasıl bildirilir?

- **Uygulama içinden:** Odada, o kişiden gelen bir mesajın üzerine basılı tutun (ya da ⋮ menüsü →
  **Bildir veya engelle**'ye dokunun veya gönderdiği tek görümlük fotoğrafın menüsünü kullanın), ardından
  **Bildir**'i seçin.
  1. Sebep olarak **Çocuk güvenliği**'ni seçin. Uygulama size şunu hatırlatır: Bir çocuk acil
     tehlikedeyse önce yerel acil durum hizmetlerini arayın.
  2. O kişiden gelen mesajlardan eklemek istediklerinizi işaretleyin (seçtiklerinizden en yeni 20 mesaj
     eklenir) ve isterseniz ayrıntı yazın.
  3. **Raporu e-postayla gönder**'e dokunun. Kendi e-posta uygulamanız, abuse@sablekeep.com adresine ve
     "Sablekeep report: Child safety" konulu bir taslakla açılır. Taslakta sebep, oda numarası, bildirilen
     üyenin kısa etiketi, seçtiğiniz mesajlar (saatleriyle) ve notunuz bulunur. Taslağı inceleyip kendiniz
     gönderirsiniz. Cihazda e-posta uygulaması yoksa rapor metni kopyalanır; bir e-postaya
     yapıştırabilirsiniz.
  4. Ardından uygulama o kişiyi cihazınızda **engellemeyi** önerir.

  Uygulama fotoğrafları **asla** eklemez. Tek görümlük bir fotoğrafı bildirirseniz raporda yalnızca onu
  işaretlediğiniz yazar. Bildirim gönderip göndermeyeceğinize ve içeriğine yalnızca siz karar verirsiniz.
  Bildirim Sablekeep sunucularından geçmez; sizin hesabınızdan bizimkine giden sıradan bir e-postadır.
- **Uygulama olmadan e-postayla:** childsafety@sablekeep.com — ne olduğunu ve mümkünse zamanını,
  uygulamada görünen üye etiketini ("Üye 3f2a" gibi) yazın. **Çocuk istismarı içeren görüntüleri bize ya
  da başka birine asla eklemeyin veya iletmeyin**; bunun yerine tarif edin. Nasıl ilerleyeceğinizi size
  bildirir ya da sizi yetkili makamlara yönlendiririz.
- **Doğrudan makamlara:** Her zaman yerel polise, NCMEC CyberTipline'a (https://report.cybertip.org),
  ülkenizdeki bir INHOPE üyesi ihbar hattına (https://www.inhope.org) ya da Türkiye'de İhbar Web'e
  (https://www.ihbarweb.org.tr) veya emniyete başvurabilirsiniz [VERIFY: güncel Türkiye kanalları]. Bir
  çocuk acil tehlikedeyse önce 112'yi arayın.

## 4. Şikâyetlere nasıl müdahale ederiz?

Uygulamadan gelen bildirimler abuse@sablekeep.com adresine ulaşır; konu satırında sebep yazdığı için
"Child safety" (Çocuk güvenliği) bildirimleri hemen ayırt edilir. CSAE bildirimlerini en yüksek öncelikle
ele alır ve {{HEDEF_YANIT_SÜRESİ — ör. 24 saat}} içinde incelemeyi hedefleriz. Bildirim inandırıcıysa,
teknik olarak elimizden geldiği ölçüde:

1. Oda hâlâ varsa **odayı kapatır** ve **tüm davetlerini iptal ederiz**; kimse odaya katılamaz ya da odada
   devam edemez. Odalar herkes ayrıldıktan kısa süre sonra kendiliğinden kapandığı için oda çoğu zaman
   çoktan kapanmış olur. [VERIFY: Bunun için henüz bir işletmeci aracı yok — bugün bir odayı kapatmak,
   geliştiricinin sunucuda elle yapacağı bir işlem gerektirir.]
2. **Mümkün olduğunda kişiyi uzak tutarız.** Sablekeep'te hesap yoktur ve sunucularımız kalıcı bir cihaz
   tanımlayıcısı tutmaz; bu yüzden bir kişiyi hizmetten güvenilir biçimde yasaklayamayız. Oda sahipleri
   üyeleri çıkarabilir; her kullanıcı bir kişiyi kendi cihazında engelleyebilir ve bu, o kişinin
   kullanıcının sahibi olduğu odalara katılma isteklerini de otomatik olarak reddeder.
3. Bildirim e-postasını ve içindeki materyali, o anda hâlâ elimizde bulunan ilgili teknik verilerle
   (örneğin oda hâlâ varsa oda ve üye numaraları ile zaman bilgileri) birlikte, genel posta kutusundan ve
   oda verilerinden ayrı, erişimi kısıtlı bir yerde, kanunun gerektirdiği süre boyunca
   ({{SAKLAMA_SÜRESİ — ör. en az 1 yıl, VERIFY}}) kolluk kuvvetlerine verilebilmesi için **saklarız**.
   [VERIFY: Bu kısıtlı saklama yeri belirlenip kurulmalı.] Bu, bir odaya ait verileri normalde silinecekleri
   andan sonra sakladığımız tek durumdur.
4. Çocuk cinsel istismarı materyali olduğu anlaşılan içeriği, yürürlükteki mevzuatın gerektirdiği şekilde
   **NCMEC CyberTipline**'a ve/veya **yetkili ulusal makamlara** (Türkiye'de Türk mevzuatının belirlediği
   makamlara; AB'de ilgili üye devletin yetkili makamına) **bildiririz** [VERIFY: Türkiye'deki bireysel bir
   geliştiriciye hangi bildirim yükümlülüklerinin uygulandığı ve NCMEC'e elektronik hizmet sağlayıcı olarak
   kayıt].
5. Kolluk kuvvetlerinin hukuken geçerli taleplerine **iş birliği** yaparız. Yalnızca elimizde gerçekten
   bulunanı verebiliriz: şikâyet edilen materyal ve hâlâ açık odalar için [Gizlilik
   Politikamızda](PRIVACY_POLICY.md) anlatılan sınırlı üst veri. İçeriğin şifresini çözemeyiz.

Bir soruşturmayı engelleyebilecekse ya da bir çocuğu riske atabilecekse şikâyet edilen kişiyi
bilgilendirmeyiz. Şikâyetleri inceleyen kişi (şu anda: geliştirici) yalnızca müdahale için gereken
materyale erişir ve onu kısıtlı alanın dışına kopyalamaz.

## 5. Üründeki önleyici tedbirler

- **Yalnızca yetişkinler (18+)**; [Kullanım Koşulları](TERMS_OF_USE.md) ve mağaza sayfasında belirtilir,
  içerik derecelendirmesi buna göre yapılır [VERIFY: Play Console].
- **Herkese açık keşif yok:** Kullanıcı arama, herkese açık oda ya da rehber yoktur. Bir kişi bir odaya
  ancak davetle **ve** oda sahibinin onayıyla katılabilir.
- **Sahip denetimleri:** Oda sahipleri katılma isteklerini onaylar ya da reddeder ve üyeleri çıkarabilir.
- **Her odada bildirim ve engelleme:** Göndereni bildirmek ya da engellemek için mesajın üzerine basılı
  tutmak yeterlidir.
- **Yaş onayı:** Uygulama ilk açılışta her kullanıcıdan, kullanmaya başlamadan önce 18 yaşında ya da daha
  büyük olduğunu onaylamasını ve Kullanım Koşulları'nı kabul etmesini ister. (Bu bir beyandır; hesap
  olmadığı için yaşı doğrulayamayız.)
- Toplu kötüye kullanımı zorlaştırmak için oda açma ve katılma hızına, bekleyebilecek kişi sayısına ve bir
  odanın tutabileceği medya miktarına **sınırlar**.
- EXIF üst verisi cihazda temizlenen **tek görümlük medya**.

## 6. Çocuk güvenliği mevzuatına uyum

Sablekeep'in sunulduğu ülkelerde yürürlükteki çocuk güvenliği mevzuatına — bize uygulandığı ölçüde CSAM
bildirme ve delil saklama yükümlülükleri dahil — uyarız. İlgili düzenlemeler arasında
{{AVUKAT TEYİT ETMELİ — ör. Türk Ceza Kanunu md. 103 ve 226, 5651 sayılı Kanun, ABD 18 U.S.C. § 2258A,
kişiler arası iletişim hizmetlerine uygulanan AB kuralları}} sayılabilir [VERIFY].

## 7. Çocuk güvenliği irtibat kişisi

- **Ad / görev:** {{CHILD_SAFETY_CONTACT_NAME}}, Sablekeep'in geliştiricisi ve işletmecisi
- **E-posta:** childsafety@sablekeep.com {{POSTA_KUTUSUNUN_AÇIK_VE_TAKİP_EDİLDİĞİNİ_TEYİT_ET}}
- Bu kişi çocuk güvenliği uygulamalarımız hakkında konuşmaya, Google Play'den ve makamlardan gelen
  bildirimleri almaya ve şikâyetlere müdahale etmeye yetkilidir.

## 8. Değişiklikler

Bu standartları ürün değiştiğinde ve en az yılda bir kez gözden geçiririz. Güncel sürüm her zaman
https://sablekeep.com/tr/cocuk-guvenligi adresindedir.
