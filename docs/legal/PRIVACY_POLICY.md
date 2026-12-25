# Sablekeep — Privacy Policy / Gizlilik Politikası

> **DRAFT — requires review by a lawyer before publication.** See [README.md](README.md).
> Items in `{{double braces}}` are placeholders. Items marked **[VERIFY]** are statements that could not be
> confirmed from the code on 2026-10-05 (re-checked 2026-10-06 for reporting, blocking, removal, onboarding
> and invite links) and must be checked (and the marker removed) before publishing.
> The public HTML copies live in `infra/legal-site/` — update them in the same change.
> This file holds the English version first and the Turkish version second. If they differ, see the
> "Language" clause at the end of each version.

---

# PART A — ENGLISH

**Sablekeep Privacy Policy**
Effective date: {{EFFECTIVE_DATE}} · Last updated: 2026-10-06 (draft)

## 1. Who we are

Sablekeep is an Android app for temporary, end-to-end encrypted rooms. It is developed and operated by an
individual developer based in Turkey:

- **Controller (data controller / "veri sorumlusu"):** {{LEGAL_NAME}}
- **Postal address:** {{POSTAL_ADDRESS}}
- **Privacy contact:** privacy@sablekeep.com {{CONFIRM_MAILBOX_IS_LIVE}}
- **Website:** https://sablekeep.com
- **EU representative (GDPR Art. 27), if required:** {{EU_REPRESENTATIVE_OR_"NOT APPOINTED"}}

In this policy, "we", "us" and "our" mean the controller named above. "The service" means the Sablekeep
app and the servers it talks to.

## 2. The short version

- You do **not** create an account. We do **not** ask for your name, phone number or email address.
- Messages, photos and calls are **end-to-end encrypted** on your device. Our servers pass along and
  briefly hold encrypted data they cannot decrypt.
- Our servers keep a small amount of technical data (listed in section 4) only for as long as a room
  exists. When a room closes, the server deletes the room's records and its encrypted media.
- We have turned off server logging. We do not use analytics, advertising or crash-reporting SDKs in the app.
- We cannot promise that nothing is ever recorded anywhere. Section 9 explains the limits honestly.

## 3. How the service works (so the rest makes sense)

1. When you first use the app, it creates a **device identity key pair** (Ed25519 / X25519) on your
   phone. The private key stays in Android secure storage on your device and is never sent to us. The
   same public key is used for every room you join from that device (unless you choose to create a new
   identity in the app); on our server a new, separate identity record is created for each join and
   deleted with the room. While two rooms you are in are open at the same time, the server could in
   principle see that the same public key is in both.
2. A room owner creates a room and shares an **invite** (code, QR code or link). Shareable links have the
   form `https://join.sablekeep.com/#t=<code>`: the code is in the part after `#`, which browsers never
   send to a server. Someone who opens the invite waits in a lobby until the owner approves them.
3. Inside the room, your device encrypts each message before sending it. Our gateway server forwards the
   encrypted message to the other members' devices in real time. It does not store message content.
4. View-once photos are stripped of EXIF metadata and encrypted on your device, then uploaded as an
   opaque encrypted file to our object storage for a short time, and deleted.
5. Voice and video calls use WebRTC. In the production setup, call traffic is relayed through our TURN
   server, and the audio/video is end-to-end encrypted between the devices (DTLS-SRTP).
6. A room closes when its owner leaves, when the last member leaves, when nobody has been connected for a
   short reconnection grace period (60 seconds by default), or — for a room nobody ever joined — after
   24 hours. The server then deletes the room's records.
7. **Reviewer test room (being added; not used for regular users).** So that app-store reviewers can try
   the app alone, we may switch on, only during a review, an automated test participant run by us. It
   joins a single one-to-one room that can only be opened with a reviewer-only code, and repeats back the
   messages sent to it. Because it is a real end-to-end encrypted participant, it can read the messages
   sent in that one room — and in no other room. It is switched off in production outside review periods
   and is never added to rooms of regular users. [VERIFY against the final implementation before
   publication.]

## 4. What we collect, why, and how long we keep it

"Collect" here means data that reaches a server we operate. Retention figures are the defaults in our
code; production values are set in the server configuration and must not be longer [VERIFY production
configuration].

| # | Data | Why we need it | How long we keep it |
|---|---|---|---|
| 1 | **Device public key** (an identity public key generated on your device) and a random internal identity ID | To let other members' devices verify you and set up encryption; to know which device is a member of which room | Until the room closes and the deletion job finishes (normally within seconds). Deleted together with the room unless the same identity record is still a member of another open room. While you wait for approval, a copy also sits in a temporary lobby entry for up to 10 minutes. |
| 2 | **Room records**: room ID, mode, state, owner reference, member limit, key-epoch number, created/ended times, whether anyone has connected, when it became empty | To run the room (approval, capacity, closing) | While the room exists; deleted when it closes. |
| 3 | **Membership records**: which identity is a member of which room, role (owner/moderator/participant/viewer), join and leave times | Access control and room management | While the room exists; deleted when it closes. |
| 4 | **Invite token hashes**: a keyed hash (HMAC-SHA-256) of each invite token and its status (issued/used/revoked) | To check invites without storing them in readable form | While the room exists; deleted when it closes. The invite itself is never stored in plain form. |
| 5 | **Encrypted media file** (view-once photo) and its metadata: size in bytes, expiry time, whether it is view-once, how many recipients must open it, which member has opened it, when it was fully viewed | To deliver view-once media and enforce "open once" | The encrypted file is deleted when its lifetime ends (chosen by the app, between 10 seconds and 1 hour), when the room closes, or when it is deleted from the app — whichever comes first. After every intended recipient has opened it, the server refuses further downloads; physical deletion then happens at the end of its lifetime or when the room closes. Metadata is deleted when the room closes. A coarse file type (JPEG / PNG / generic binary) is used when the upload link is created and may be stored with the object by the storage software [VERIFY]. |
| 6 | **Security events**: a record that a member's device reported a screenshot, screen recording, mirroring or similar event, with the member reference and time — no content | To warn the other members | While the room exists; deleted when it closes. [VERIFY: whether the current app sends these to the server's storage endpoint or only relays them live to other members.] |
| 7 | **Online presence**: a flag that a member is currently connected | To show who is online and to know when a room is empty | In memory (Redis, not saved to disk); expires after 30 seconds unless refreshed; deleted when the room closes. |
| 8 | **Lobby entries**: pending / approved / rejected join requests (identity ID, public key, invite reference) | Owner approval | Up to 10 minutes. |
| 9 | **Removal list**: when an owner removes a member, the removed member's random member ID is put on a block list so their session cannot reconnect | Enforcing removal | Up to 30 days (the maximum session lifetime), in memory only (Redis persistence is turned off). Not linked to any public key or IP address. |
| 10 | **Message counters**: per-room sequence counters and per-member short-window rate counters | Ordering and anti-flooding | Sequence counters are deleted when the room closes; rate counters expire after 1 second. |
| 11 | **IP address** — API and gateway | Abuse prevention (rate limiting: e.g. 60 API requests per minute per IP, stricter limits for creating and joining rooms, 30 new connections per minute per IP) and, necessarily, to send responses back to your device | Processed transiently. The API keeps per-IP counters in the server process's memory for the current 1-minute window. The gateway keeps a per-IP connection counter in Redis memory that expires after 60 seconds. IP addresses are not written to logs or to the database. |
| 12 | **IP address and port — TURN relay (calls)** | To relay call traffic between devices so that call participants do not learn each other's IP addresses | Only while the call is relayed; the TURN server has logging turned off. The relay sees IP addresses, ports, timing and volume of encrypted traffic, but not the audio/video content. A short-lived TURN credential (valid 5 minutes) contains your random member ID. |
| 13 | **Deletion-job records**: internal tasks that delete a room or media (may contain room/media IDs, no content) | To make deletion reliable | Removed 10 minutes after the job succeeds. Failed jobs stay until they are retried successfully. |
| 14 | **Reports you send us** by email from the app (section 7): the reason you chose, the room ID, a short label for the reported member (such as "Member 3f2a"), the messages **you** selected (at most 20, each with the sender label and time), your optional note, and — if you reported a view-once photo — a line saying so (the photo itself is never attached). Because it is an email, we also receive **your email address** and whatever your email provider adds to the message (for example your display name and the send time). | Handling abuse and illegal content; cooperating with authorities where required | Not stored on the Sablekeep servers: it arrives in our abuse mailbox (abuse@sablekeep.com). Retained for {{REPORT_RETENTION_PERIOD}}, or longer where the law requires us to preserve it (see the [Child Safety Standards](CHILD_SAFETY_STANDARDS.md)). |
| 15 | **Other emails you send us** | To answer you | {{EMAIL_RETENTION_PERIOD}}, then deleted. |

### What we do **not** collect

- **Message, photo, voice or video content** in readable form. We only handle it encrypted.
- Your **name, phone number, email address** (unless you email us or send a report), or any account.
- Your **contacts / address book**.
- Your **location** (GPS or network). We do not derive location from IP addresses.
- **Advertising ID** or any advertising, analytics or crash-reporting SDK. The app's third-party libraries
  are limited to encryption, networking, WebRTC, image picking, QR display, secure storage and local
  notifications (`apps/mobile/pubspec.yaml`).
- **Push notification tokens.** The current app does not use Firebase Cloud Messaging; notifications are
  generated locally on your device.

### Data that stays on your device

The app stores on your phone: your private keys, trust records for people you have verified, the session
data needed for open rooms, your **block list** (the identity public keys of people you blocked — see
section 7), and which version of the Terms you accepted on first launch together with your confirmation
that you are 18 or over. None of these is sent to us. Android backup is disabled for this app, so this
data is not copied to cloud backups (`AndroidManifest.xml`: `allowBackup="false"` plus backup/extraction
rules). Uninstalling the app removes it. [VERIFY: messages are kept only in memory and never written to
device storage.]

### Our websites

sablekeep.com (this policy, the Terms and the Child Safety Standards) and join.sablekeep.com (the page an
invite link opens if the app is not installed) are static pages served from our own server. They use no
cookies, no analytics and no third-party resources (fonts, scripts, trackers). The web server necessarily
processes your IP address to deliver the page; access logging is turned off. The invite code in a link
stays in your browser and is never sent to our server.

### App permissions

| Permission | Used for |
|---|---|
| Internet, network state | Connecting to our servers; WebRTC needs to read network state |
| Camera | Video calls |
| Microphone (record audio), modify audio settings | Voice/video calls |
| Notifications | Local notifications when a new event arrives in an open room |
| Foreground service | Keeping the encrypted connection alive while a session is open (a persistent notification is shown) |

Photos are chosen through the Android system picker; the app does not request access to your whole photo
library. [VERIFY: the final merged manifest of the release build adds no further permissions.]

## 5. What we cannot see

Because of end-to-end encryption, we cannot read your messages, view your photos, or listen to or watch
your calls. We do not hold the keys. This also means we **cannot** hand over that content to anyone,
including authorities, and we cannot scan it.

What we **can** see while a room exists is metadata: that a room exists, how many members it has, when
they joined and left, when they are online, the size and timing of encrypted messages and media, and IP
addresses at the moment of connection (see section 4). End-to-end encryption does not hide this metadata.

**One exception: the app-review test room.** Only while an app store is reviewing the app, we may run an
automated test participant that we operate (the "review bot"). It is in a single 1:1 test room that can only
be entered with a review-only code given to the store's reviewer. It is never in your rooms. Because it is a
participant, it can read the messages sent in that test room. It uses them only to echo them back for the
review, does not store or log them, and its keys are deleted when the test room closes. The bot says this in
its first message.

## 6. Who we share data with

We do **not** sell personal data and we do not share it for advertising.

- **Hosting provider:** our servers run at {{HOSTING_PROVIDER}} in {{HOSTING_COUNTRY}}. The provider
  operates the hardware and network and could technically access stored data and network-level
  information (for example traffic flow records). We use it as a processor/service provider.
  {{CONFIRM_DPA_SIGNED}}
- **Email provider:** our mailboxes (privacy@, abuse@, childsafety@sablekeep.com) are hosted by
  {{EMAIL_HOSTING_PROVIDER}}, which stores the emails and reports you send us on our behalf as a
  processor. A report you send from the app also passes through **your own** email provider, under your
  agreement with it.
- **Google (Google Play):** Google distributes the app. When you install or update it, Google processes
  data under its own privacy policy (https://policies.google.com/privacy). Google may give us aggregated
  statistics and, if you have allowed your device to share diagnostics with Google, crash and performance
  reports through the Play Console. [VERIFY what the Play Console shows for this app.]
- **Authorities:** we disclose data only where the law requires it and only data we actually have. In
  practice this is limited to the metadata in section 4 for rooms that still exist, and the content of
  reports users choose to send us.
- **Successor:** if the service is transferred to another operator, this policy (or a notice of change)
  will tell you.

There are no other recipients today. Planned changes are described in the Appendix.

## 7. Reports, blocking and removal

**Reporting.** Press and hold a message (or use the ⋮ menu → "Report or block", or the menu on a view-once
photo), choose **Report**, pick a reason (*Spam or scam*, *Harassment or threats*, *Illegal content*,
*Child safety* or *Something else*), tick the messages from that person you want to include and, if you
like, add a note. The app then opens **your own email app** with a draft addressed to
abuse@sablekeep.com. Nothing is sent until you review the draft and press send yourself; if you do not
send it, we receive nothing. If no email app is installed, the report text is copied to your clipboard
so you can paste it into an email.

- The draft contains only what is listed in section 4, row 14: the reason, the room ID, a short member
  label, the messages you selected (decrypted on your own device, at most the 20 most recent), your note,
  and a line if you flagged a view-once photo. Photos are never attached.
- The report travels from your email provider to our email provider. It is **not** sent to or stored on
  the Sablekeep servers, and it is not end-to-end encrypted — it is protected only as well as ordinary
  email is (normally TLS between mail servers).
- We see your email address because you send the report. We use it only to handle the report and, if
  needed, to reply. We do not tell the reported person who reported them.
- We use reports to act against abuse and, for child sexual abuse material, to report to the competent
  authorities as described in our [Child Safety Standards](CHILD_SAFETY_STANDARDS.md). Retention:
  {{REPORT_RETENTION_PERIOD}}, or longer where the law requires preservation.
- **Honest limit:** rooms usually close within minutes of everyone leaving, and then the server holds
  nothing more about them. By the time we read a report, the room it names may no longer exist; in that
  case the report itself is all we have.

**Blocking** happens only on your device. The app stores the blocked person's identity public key in
secure storage on your phone; their messages are then hidden on your device, and if they ask to join a
room you own, your app rejects the request automatically. Our server is not told that you blocked anyone
(it only sees an ordinary rejection of a join request). In a room you are both in, the blocked person can
still see what you send until they leave or are removed. Someone who reinstalls the app gets a new key and
will not be recognised.

**Removing a member** (room owners only): the owner's app asks our server to end that member's
membership. The server records the leave time, disconnects the member, and puts the member's random ID on
the removal list described in section 4, row 9, so that session cannot reconnect. Messages the removed
person already received stay on their device.

## 8. International transfers

Our servers are in {{HOSTING_COUNTRY}}. The controller is in Turkey. Users connect from many countries,
so using the service means your data is transferred to, and processed in, {{HOSTING_COUNTRY}}, and Google
processes data in many countries. Where the law requires safeguards for such transfers (for example the
EU GDPR, or Article 9 of Turkish Law No. 6698), we rely on {{TRANSFER_MECHANISM — e.g. adequacy decision,
standard contractual clauses with the hosting provider}} [VERIFY with lawyer].

## 9. Limits — please read

We want you to understand what Sablekeep **cannot** do:

- **Another camera.** Nothing can stop someone from photographing or filming their screen with a second
  device, or recording a call that way.
- **Screenshot protection works only on supported devices.** On Android we block screenshots and screen
  recording of protected screens, but rooted or modified devices, some manufacturers' software, external
  capture hardware or operating-system flaws can bypass this.
- **What the other person does.** Anyone in a room can see what is shared with them and could copy it by
  other means.
- **Leftovers at the storage and hosting layer.** Our software deletes records and files, and we have
  turned off server logs. But the physical disk, the operating system and the hosting provider are outside
  that guarantee: deleted database rows and file blocks can remain on disk until they are overwritten or
  compacted, and the hosting provider may keep its own infrastructure records (such as network-flow data
  or snapshots). In other words: no record that the app itself keeps remains after a room closes, but we
  do not claim that "no trace" exists anywhere.
- **Metadata.** See section 5.
- **No system is perfectly secure.** We use well-reviewed encryption libraries and follow good practice,
  but we cannot guarantee that the service is free of vulnerabilities.

## 10. Legal bases (EU/EEA, UK and similar laws)

- **Providing the service you ask for** (GDPR Art. 6(1)(b)): device public key, room, membership, invite
  hashes, encrypted media and metadata, presence, lobby entries, TURN relay.
- **Legitimate interests** (Art. 6(1)(f)) in keeping the service secure and available and preventing
  abuse: IP-based rate limiting, removal list, security events, handling reports you email us (including
  your email address). We keep this processing
  minimal and short-lived so that it does not override your interests.
- **Legal obligation** (Art. 6(1)(c)): preserving and reporting material where the law requires it.

## 11. Turkish law (KVKK — Law No. 6698): information notice

This section is our information notice ("aydınlatma metni") under Article 10 of Law No. 6698 on the
Protection of Personal Data. The full Turkish text is in Part B, section 11.

- **Data controller:** {{LEGAL_NAME}}, {{POSTAL_ADDRESS}}.
- **Purposes:** providing the encrypted room service; access control; deletion; security and abuse
  prevention; handling reports; fulfilling legal obligations.
- **Legal reasons (Art. 5(2)):** (c) processing is directly necessary for the performance of the
  contract (terms of use) with you; (f) our legitimate interest, provided it does not harm your
  fundamental rights; (ç) compliance with legal obligations.
- **Method of collection:** automatically, by electronic means, through the app and our servers; and by
  email when you send us a report or a message.
- **Recipients:** hosting provider (processor), email provider (processor), Google (as distributor, under
  its own policy), authorities where legally required. Transfers abroad: see section 8 [VERIFY KVKK Art. 9 mechanism].
- **Your rights (Art. 11):** see section 12.

## 12. Your rights and how to use them

Depending on where you live, you may have the right to: be informed; access your data; correct it;
delete it; restrict or object to processing; data portability; withdraw consent (where processing is based
on consent); lodge a complaint with a supervisory authority (in Turkey: the Personal Data Protection
Authority, KVKK; in the EU: your local data protection authority); and, under KVKK Art. 11, learn whether
data is transferred abroad and object to a result arising solely from automated analysis. We do not make
automated decisions that have legal or similarly significant effects on you.

**How this works without accounts.** We do not know who you are, and most data is deleted within seconds
to minutes of a room closing. You can delete your server-side data yourself at any time by leaving the room
(or, as owner, closing it). Uninstalling the app deletes your keys from your phone.

To make a request, email privacy@sablekeep.com. Because we cannot link a person to data without an
account, we may ask you for information that lets us find the data (for example, a room or member
identifier shown in the app [VERIFY whether the app shows one]). If the room has already closed, there is
usually nothing left to provide. We will reply within 30 days (KVKK and GDPR both allow up to one month;
under KVKK the request is free unless it requires extra cost under the applicable regulation).

## 13. Children

Sablekeep is not directed at children and is intended for people aged **18 or over**. We do not knowingly
collect data from anyone under 18. Because there are no accounts, we cannot verify age; if you believe a
child is using the service, contact us at privacy@sablekeep.com. We have zero tolerance for child sexual
abuse and exploitation — see our [Child Safety Standards](CHILD_SAFETY_STANDARDS.md).

## 14. Security

- End-to-end encryption on the device (X25519 key agreement, XChaCha20-Poly1305, Ed25519 signatures;
  DTLS-SRTP for calls), using established libraries rather than custom cryptography.
- All connections to our servers use TLS (HTTPS / secure WebSocket); the app blocks unencrypted network
  traffic.
- Invite tokens are stored only as keyed hashes; secrets are kept out of logs.
- Databases are reachable only from the server's internal network; in-memory data (Redis) is not saved to
  disk.
- Server logging is turned off for every service.
- Android backup of app data is disabled; protected screens use Android's secure-window flag.

## 15. Changes to this policy

We will update this policy when the service changes — in particular **before** enabling any feature in the
Appendix. We will post the new version at https://sablekeep.com/privacy with a new "last updated" date and, for
material changes, tell you in the app before the change takes effect.

## 16. Contact

{{LEGAL_NAME}}, {{POSTAL_ADDRESS}} · privacy@sablekeep.com

**Language.** This policy is provided in English and Turkish. {{WHICH_VERSION_PREVAILS — lawyer to decide;
for Turkish users, the Turkish text should at least be equally binding}}.

---

## APPENDIX (EN) — PLANNED — update before enabling

> **Not active in the current app.** These paragraphs describe features planned in
> `docs/GLOBAL_LAUNCH_PLAN.md`. Each must be reviewed, adjusted to the final implementation, moved into the
> main policy and the Data safety form updated **before** the feature ships.

### A1. Subscriptions via Google Play Billing (planned)

- Purchases are made through Google Play. **Google** processes your payment details and Google account;
  we never receive your card details or your Google account email.
- To unlock paid features on your device, our server receives from the app the **purchase token**, the
  **product ID** and purchase state, and verifies them with Google's Play Developer API. We link the
  purchase to a **pseudonymous device ID** — a random identifier created by the app, not your name or
  Google account — which is passed to Google as an obfuscated account identifier
  (`obfuscatedExternalAccountId`).
- This pseudonymous device ID is **persistent** (it does not disappear when a room closes), because it must
  survive to restore your subscription. It will not be linked to room membership records
  [VERIFY in design].
- Retention: {{BILLING_RETENTION — e.g. while the subscription is active plus the period required by
  tax/accounting law}}.
- Legal basis: performance of contract; legal obligations (tax/accounting).
- Google also receives purchase information as the payment provider under its own terms and privacy policy.

### A2. Push notifications via Firebase Cloud Messaging (planned)

- If enabled, the app registers with Google's FCM and receives a **registration token**, which it sends to
  our server, linked only to your room membership. It is deleted when the room closes.
- Our server sends **data-only, content-free** "wake-up" messages: no message text, no sender, no room name
  or room ID in the payload [VERIFY final payload]. The app wakes up, fetches encrypted data over its own
  connection and shows a local notification.
- **What Google sees:** that a wake-up message was sent to a particular device at a particular time
  (timing metadata) and the registration token. Google does not see message content.
- Legal basis: performance of contract (delivering notifications you enable).

### A3. Cloudflare in front of the API (possible)

- If adopted, requests to our API and gateway would pass through Cloudflare, Inc. as a processor for
  security (DDoS protection) and delivery. Cloudflare would process your IP address, request metadata and
  encrypted (TLS-terminated, but still end-to-end encrypted) payloads, under its data processing terms.
  International transfer safeguards would be described in section 8. TURN traffic would not pass through
  Cloudflare [VERIFY].

### A4. Optional error reports (being added — off by default)

- A setting, **off unless you turn it on**, that lets the app send us a count of errors it ran into.
  Each entry would contain only the **error type** (for example "call failed to connect") and the **app
  version** — no message content, no room or member ID, no device identifier, no IP address stored
  [VERIFY final payload and that the server does not keep IP addresses for this endpoint].
- Purpose: finding and fixing bugs. Legal basis: your consent (you switch it on, and can switch it off at
  any time). Retention: {{DIAGNOSTICS_RETENTION_PERIOD}}.

### A5. Server-side usage totals (being added)

- Our server may count, as plain totals, how many rooms were created and joined and how many calls
  connected successfully (for example "120 rooms created today"). These totals are not linked to any
  room, member, device or IP address, and cannot identify anyone [VERIFY final implementation].
- Purpose: capacity planning and reliability. Legal basis: legitimate interests.

---
---

# PART B — TÜRKÇE

**Sablekeep Gizlilik Politikası**
Yürürlük tarihi: {{EFFECTIVE_DATE}} · Son güncelleme: 2026-10-06 (taslak)

## 1. Biz kimiz?

Sablekeep, geçici ve uçtan uca şifreli odalar sunan bir Android uygulamasıdır. Türkiye'de yaşayan bireysel
bir geliştirici tarafından geliştirilir ve işletilir:

- **Veri sorumlusu:** {{LEGAL_NAME}}
- **Posta adresi:** {{POSTAL_ADDRESS}}
- **Gizlilik iletişimi:** privacy@sablekeep.com {{CONFIRM_MAILBOX_IS_LIVE}}
- **Web sitesi:** https://sablekeep.com
- **AB temsilcisi (GDPR md. 27), gerekiyorsa:** {{EU_REPRESENTATIVE_OR_"ATANMADI"}}

Bu metinde "biz", yukarıda adı geçen veri sorumlusunu; "hizmet", Sablekeep uygulamasını ve uygulamanın
bağlandığı sunucuları ifade eder.

## 2. Kısaca

- Hesap açmazsınız. Adınızı, telefon numaranızı ya da e-posta adresinizi **istemeyiz**.
- Mesajlar, fotoğraflar ve aramalar cihazınızda **uçtan uca şifrelenir**. Sunucularımız yalnızca
  çözemedikleri şifreli veriyi iletir ve kısa süre tutar.
- Sunucularımız az miktarda teknik veriyi (4. bölümde tek tek listelenmiştir) yalnızca oda var olduğu
  sürece tutar. Oda kapanınca odaya ait kayıtlar ve şifreli medya sunucudan silinir.
- Sunucu tarafında kayıt (log) tutmayı kapattık. Uygulamada analiz, reklam ya da çökme raporlama aracı
  (SDK) yoktur.
- Hiçbir yerde hiçbir şeyin kaydedilemeyeceğini vaat edemeyiz. Sınırları 9. bölümde açıkça anlatıyoruz.

## 3. Hizmet nasıl çalışır?

1. Uygulamayı ilk kullandığınızda telefonunuzda bir **cihaz kimlik anahtar çifti** (Ed25519 / X25519)
   oluşturulur. Özel anahtar cihazınızdaki Android güvenli depolama alanında kalır, bize hiç gönderilmez.
   O cihazdan katıldığınız her odada (uygulamada yeni bir kimlik oluşturmayı seçmedikçe) aynı açık
   anahtar kullanılır. Sunucumuzda ise her katılım için ayrı, yeni bir kimlik kaydı
   oluşturulur ve odayla birlikte silinir. Bulunduğunuz iki oda aynı anda açıksa sunucu, ilke olarak, aynı
   açık anahtarın ikisinde de bulunduğunu görebilir.
2. Oda sahibi bir oda açar ve bir **davet** (kod, QR ya da bağlantı) paylaşır. Paylaşılabilir bağlantılar
   `https://join.sablekeep.com/#t=<kod>` biçimindedir: Kod, tarayıcıların hiçbir zaman sunucuya
   göndermediği `#` sonrasındaki kısımdadır. Daveti açan kişi, sahip onay verene kadar bekleme odasında
   kalır.
3. Odada her mesaj, gönderilmeden önce cihazınızda şifrelenir. Sunucumuz şifreli mesajı anında diğer
   üyelerin cihazlarına iletir; mesaj içeriğini saklamaz.
4. Tek görümlük fotoğrafların EXIF bilgileri cihazınızda silinir, fotoğraf cihazınızda şifrelenir; ardından
   okunamaz bir şifreli dosya olarak kısa süreliğine nesne depomuza yüklenir ve silinir.
5. Sesli ve görüntülü aramalar WebRTC ile yapılır. Canlı ortamda arama trafiği TURN sunucumuz üzerinden
   aktarılır; ses ve görüntü cihazlar arasında uçtan uca şifrelidir (DTLS-SRTP).
6. Oda; sahibi ayrıldığında, son üye ayrıldığında, kısa bir yeniden bağlanma süresi boyunca (varsayılan
   60 saniye) kimse bağlı olmadığında ya da hiç kimsenin katılmadığı bir odaysa 24 saat sonra kapanır.
   Ardından sunucu odaya ait kayıtları siler.
7. **İnceleme test odası (ekleniyor; normal kullanıcılar için kullanılmaz).** Uygulama mağazası
   incelemecilerinin uygulamayı tek başına deneyebilmesi için, yalnızca inceleme sırasında, bizim
   çalıştırdığımız otomatik bir test katılımcısını açabiliriz. Bu katılımcı, yalnızca incelemecilere
   verilen bir kodla açılabilen tek bir birebir odaya katılır ve kendisine gönderilen mesajları geri
   yollar. Gerçek bir uçtan uca şifreli katılımcı olduğu için o tek odada gönderilen mesajları okuyabilir
   — başka hiçbir odada değil. İnceleme dönemleri dışında canlı ortamda kapalıdır ve normal kullanıcıların
   odalarına hiçbir zaman eklenmez. [VERIFY: yayından önce son uygulamaya göre kontrol edilmeli.]

## 4. Hangi verileri, neden ve ne kadar süreyle tutuyoruz?

Burada "toplamak", işlettiğimiz bir sunucuya ulaşan veri anlamına gelir. Süreler kodumuzdaki varsayılan
değerlerdir; canlı ortam değerleri sunucu ayarlarında belirlenir ve bunlardan uzun olmamalıdır [VERIFY:
canlı ortam ayarları].

| # | Veri | Neden gerekli? | Ne kadar süre tutulur? |
|---|---|---|---|
| 1 | **Cihazın açık anahtarı** (cihazınızda üretilen kimlik açık anahtarı) ve rastgele bir iç kimlik numarası | Diğer üyelerin cihazlarının sizi doğrulayıp şifrelemeyi kurabilmesi; hangi cihazın hangi odada üye olduğunu bilmek | Oda kapanıp silme işi bitene kadar (genellikle birkaç saniye). Aynı kimlik kaydı başka açık bir odada üye değilse odayla birlikte silinir. Onay beklerken bir kopyası en çok 10 dakika geçici bekleme kaydında da durur. |
| 2 | **Oda kayıtları**: oda numarası, mod, durum, sahibin kaydı, üye sınırı, anahtar dönemi (epoch), açılış/kapanış zamanı, odaya hiç bağlanılıp bağlanılmadığı, odanın ne zaman boşaldığı | Odayı yürütmek (onay, kapasite, kapanış) | Oda var olduğu sürece; oda kapanınca silinir. |
| 3 | **Üyelik kayıtları**: hangi kimliğin hangi odada üye olduğu, rolü (sahip/moderatör/katılımcı/izleyici), katılma ve ayrılma zamanı | Erişim kontrolü ve oda yönetimi | Oda var olduğu sürece; oda kapanınca silinir. |
| 4 | **Davet kodlarının özeti**: her davet kodunun gizli anahtarlı özeti (HMAC-SHA-256) ve durumu (verildi/kullanıldı/iptal) | Daveti okunabilir hâlde saklamadan doğrulamak | Oda var olduğu sürece; oda kapanınca silinir. Davetin kendisi hiçbir zaman açık hâlde saklanmaz. |
| 5 | **Şifreli medya dosyası** (tek görümlük fotoğraf) ve üst verisi: bayt cinsinden boyut, son kullanma zamanı, tek görümlük olup olmadığı, kaç alıcının açması gerektiği, hangi üyenin açtığı, tamamen görüldüğü an | Tek görümlük medyayı iletmek ve "bir kez aç" kuralını uygulamak | Şifreli dosya; ömrü dolduğunda (uygulamanın seçtiği 10 saniye ile 1 saat arası bir süre), oda kapandığında ya da uygulamadan silindiğinde — hangisi önce olursa — silinir. Hedeflenen tüm alıcılar açtıktan sonra sunucu yeni indirmeleri reddeder; fiziksel silme ise ömür dolunca ya da oda kapanınca gerçekleşir. Üst veri oda kapanınca silinir. Yükleme bağlantısı oluşturulurken kaba bir dosya türü (JPEG / PNG / genel ikili dosya) kullanılır ve depolama yazılımı bunu nesneyle birlikte saklayabilir [VERIFY]. |
| 6 | **Güvenlik olayları**: bir üyenin cihazının ekran görüntüsü, ekran kaydı, yansıtma ya da benzeri bir olay bildirdiğine dair kayıt; üye bilgisi ve zaman — içerik yok | Diğer üyeleri uyarmak | Oda var olduğu sürece; oda kapanınca silinir. [VERIFY: Mevcut uygulamanın bu olayları sunucudaki kayıt uç noktasına mı gönderdiği, yoksa yalnızca diğer üyelere anlık mı ilettiği.] |
| 7 | **Çevrimiçi durumu**: bir üyenin o an bağlı olduğunu gösteren işaret | Kimin çevrimiçi olduğunu göstermek ve odanın boşaldığını anlamak | Bellekte (Redis, diske yazılmaz); yenilenmezse 30 saniyede kendiliğinden silinir; oda kapanınca silinir. |
| 8 | **Bekleme kayıtları**: bekleyen / onaylanan / reddedilen katılım istekleri (kimlik numarası, açık anahtar, davet bilgisi) | Sahip onayı | En çok 10 dakika. |
| 9 | **Çıkarılanlar listesi**: oda sahibi bir üyeyi çıkardığında, o üyenin oturumu yeniden bağlanamasın diye rastgele üye numarası bir engel listesine eklenir | Çıkarma kararını uygulamak | En çok 30 gün (bir oturumun azami ömrü), yalnızca bellekte (Redis kalıcılığı kapalıdır). Herhangi bir açık anahtara ya da IP adresine bağlı değildir. |
| 10 | **Mesaj sayaçları**: oda başına sıra sayaçları ve üye başına kısa süreli hız sayaçları | Sıralama ve aşırı mesaj gönderimini önleme | Sıra sayaçları oda kapanınca silinir; hız sayaçları 1 saniyede kendiliğinden silinir. |
| 11 | **IP adresi** — API ve gateway | Kötüye kullanımı önlemek (hız sınırlama: örneğin IP başına dakikada 60 API isteği, oda açma ve katılma için daha sıkı sınırlar, IP başına dakikada 30 yeni bağlantı) ve zorunlu olarak yanıtları cihazınıza geri gönderebilmek | Anlık olarak işlenir. API, IP başına sayaçları yalnızca o anki 1 dakikalık pencere için sunucu sürecinin belleğinde tutar. Gateway, IP başına bağlantı sayacını Redis belleğinde tutar ve sayaç 60 saniyede silinir. IP adresleri log dosyalarına ya da veritabanına yazılmaz. |
| 12 | **IP adresi ve port — TURN aktarıcısı (aramalar)** | Arama trafiğini cihazlar arasında aktarmak; böylece arama katılımcıları birbirlerinin IP adresini öğrenmez | Yalnızca arama aktarıldığı sürece; TURN sunucusunda kayıt tutma kapalıdır. Aktarıcı; IP adreslerini, portları, şifreli trafiğin zamanlamasını ve hacmini görür, ses/görüntü içeriğini göremez. Kısa ömürlü TURN kimlik bilgisi (5 dakika geçerli) rastgele üye numaranızı içerir. |
| 13 | **Silme işi kayıtları**: oda veya medyayı silen iç görevler (oda/medya numarası içerebilir, içerik yok) | Silmenin güvenilir biçimde tamamlanması | Görev başarıyla bittikten 10 dakika sonra silinir. Başarısız görevler, yeniden denenip başarılı olana kadar kalır. |
| 14 | Uygulamadan e-postayla **bize gönderdiğiniz bildirimler** (7. bölüm): seçtiğiniz sebep, oda numarası, bildirilen üyenin kısa etiketi ("Üye 3f2a" gibi), **sizin** seçtiğiniz mesajlar (en çok 20; her biri gönderen etiketi ve saatiyle), isteğe bağlı notunuz ve — tek görümlük bir fotoğrafı bildirdiyseniz — bunu belirten bir satır (fotoğrafın kendisi asla eklenmez). Bu bir e-posta olduğundan **e-posta adresinizi** ve e-posta sağlayıcınızın iletiye eklediği bilgileri (örneğin görünen adınız ve gönderim saati) de alırız. | Kötüye kullanım ve yasa dışı içerikle ilgilenmek; gerektiğinde yetkili makamlarla iş birliği | Sablekeep sunucularında saklanmaz; kötüye kullanım posta kutumuza (abuse@sablekeep.com) ulaşır. {{REPORT_RETENTION_PERIOD}} süreyle ya da kanun saklamamızı gerektiriyorsa daha uzun süre tutulur (bkz. [Çocuk Güvenliği Standartları](CHILD_SAFETY_STANDARDS.md)). |
| 15 | **Bize gönderdiğiniz diğer e-postalar** | Size yanıt vermek | {{EMAIL_RETENTION_PERIOD}}, ardından silinir. |

### Toplamadığımız veriler

- Okunabilir hâlde **mesaj, fotoğraf, ses ya da görüntü içeriği**. Bunları yalnızca şifreli hâlde işleriz.
- **Adınız, telefon numaranız, e-posta adresiniz** (bize e-posta yazmadığınız ya da bildirim
  göndermediğiniz sürece) ya da herhangi bir hesap.
- **Rehberiniz / kişileriniz.**
- **Konumunuz** (GPS ya da ağ). IP adresinden konum çıkarmayız.
- **Reklam kimliği**; ayrıca reklam, analiz ya da çökme raporlama aracı yoktur. Uygulamanın üçüncü taraf
  kütüphaneleri şifreleme, ağ bağlantısı, WebRTC, fotoğraf seçme, QR gösterme, güvenli depolama ve yerel
  bildirimle sınırlıdır (`apps/mobile/pubspec.yaml`).
- **Anlık bildirim (push) jetonları.** Mevcut uygulama Firebase Cloud Messaging kullanmaz; bildirimler
  cihazınızda yerel olarak oluşturulur.

### Cihazınızda kalan veriler

Uygulama telefonunuzda şunları saklar: özel anahtarlarınız, doğruladığınız kişilere ait güven kayıtları,
açık odalar için gereken oturum bilgileri, **engel listeniz** (engellediğiniz kişilerin kimlik açık
anahtarları — bkz. 7. bölüm) ve ilk açılışta hangi Kullanım Koşulları sürümünü kabul ettiğiniz ile 18 yaş
ve üzerinde olduğunuzu onayladığınız bilgisi. Bunların hiçbiri bize gönderilmez. Bu uygulama için Android
yedeklemesi kapalıdır; bu veriler bulut yedeklerine kopyalanmaz (`AndroidManifest.xml`:
`allowBackup="false"` ve yedekleme/aktarma kuralları). Uygulamayı kaldırdığınızda bu veriler silinir.
[VERIFY: Mesajların yalnızca bellekte tutulduğu, cihaz depolamasına hiç yazılmadığı.]

### Web sitelerimiz

sablekeep.com (bu politika, Kullanım Koşulları ve Çocuk Güvenliği Standartları) ve join.sablekeep.com
(uygulama yüklü değilse davet bağlantısının açtığı sayfa) kendi sunucumuzdan sunulan statik sayfalardır.
Çerez, analiz aracı ya da üçüncü taraf kaynak (yazı tipi, betik, izleyici) kullanmazlar. Web sunucusu,
sayfayı size iletebilmek için IP adresinizi zorunlu olarak işler; erişim kaydı (log) tutma kapalıdır.
Bağlantıdaki davet kodu tarayıcınızda kalır, sunucumuza hiç gönderilmez.

### Uygulama izinleri

| İzin | Ne için kullanılır? |
|---|---|
| İnternet, ağ durumu | Sunucularımıza bağlanmak; WebRTC'nin ağ durumunu okuması gerekir |
| Kamera | Görüntülü aramalar |
| Mikrofon (ses kaydı), ses ayarlarını değiştirme | Sesli/görüntülü aramalar |
| Bildirimler | Açık bir odaya yeni olay geldiğinde yerel bildirim |
| Ön plan hizmeti | Oturum açıkken şifreli bağlantıyı canlı tutmak (kalıcı bir bildirim görünür) |

Fotoğraflar Android'in sistem seçicisiyle seçilir; uygulama fotoğraf arşivinizin tamamına erişim istemez.
[VERIFY: Yayın sürümünün birleştirilmiş manifest dosyasının başka izin eklemediği.]

## 5. Neleri göremeyiz?

Uçtan uca şifreleme sayesinde mesajlarınızı okuyamaz, fotoğraflarınızı göremez, aramalarınızı dinleyemez
ya da izleyemeyiz. Anahtarlar bizde değildir. Bu, söz konusu içeriği makamlar dahil hiç kimseye
**veremeyeceğimiz** ve içeriği tarayamayacağımız anlamına da gelir.

Oda var olduğu sürece **görebildiğimiz** şey üst veridir: bir odanın var olduğu, kaç üyesi olduğu, üyelerin
ne zaman katılıp ayrıldığı, ne zaman çevrimiçi oldukları, şifreli mesaj ve medyanın boyutu ve zamanlaması
ve bağlantı anındaki IP adresleri (bkz. 4. bölüm). Uçtan uca şifreleme bu üst veriyi gizlemez.

**Tek istisna: uygulama incelemesi test odası.** Yalnız uygulama bir uygulama mağazası tarafından
incelenirken, bizim işlettiğimiz otomatik bir test katılımcısı ("inceleme botu") çalıştırabiliriz. Bu bot,
yalnız mağaza inceleyicisine verilen incelemeye özel bir kodla girilebilen tek bir 1:1 test odasındadır;
sizin odalarınızda asla bulunmaz. Katılımcı olduğu için o test odasında gönderilen mesajları okuyabilir.
Bunları yalnız inceleme için geri yansıtmakta kullanır, saklamaz veya kaydetmez; test odası kapanınca
anahtarları silinir. Bot bunu ilk mesajında açıkça söyler.

## 6. Verileri kimlerle paylaşıyoruz?

Kişisel verileri **satmayız** ve reklam amacıyla paylaşmayız.

- **Barındırma sağlayıcısı:** Sunucularımız {{HOSTING_COUNTRY}} ülkesinde, {{HOSTING_PROVIDER}} altyapısında
  çalışır. Sağlayıcı donanımı ve ağı işletir; teknik olarak depolanan verilere ve ağ düzeyindeki bilgilere
  (örneğin trafik akış kayıtları) erişebilir. Sağlayıcıyı veri işleyen olarak kullanırız.
  {{CONFIRM_DPA_SIGNED}}
- **E-posta sağlayıcısı:** Posta kutularımız (privacy@, abuse@, childsafety@sablekeep.com)
  {{EMAIL_HOSTING_PROVIDER}} tarafından barındırılır; sağlayıcı, bize gönderdiğiniz e-postaları ve
  bildirimleri veri işleyen sıfatıyla bizim adımıza saklar. Uygulamadan gönderdiğiniz bir bildirim, sizinle
  aranızdaki sözleşme kapsamında **kendi** e-posta sağlayıcınızdan da geçer.
- **Google (Google Play):** Uygulamayı Google dağıtır. Uygulamayı yüklediğinizde ya da güncellediğinizde
  Google, verileri kendi gizlilik politikasına göre işler (https://policies.google.com/privacy). Google bize
  toplu istatistikler ve — cihazınızda Google ile tanılama verisi paylaşımına izin verdiyseniz — Play
  Console üzerinden çökme ve performans raporları sunabilir. [VERIFY: Play Console'un bu uygulama için ne
  gösterdiği.]
- **Yetkili makamlar:** Verileri yalnızca kanun gerektirdiğinde ve yalnızca elimizde gerçekten bulunan
  verileri açıklarız. Uygulamada bu, hâlâ açık olan odalar için 4. bölümdeki üst veriyle ve kullanıcıların
  bize göndermeyi seçtiği şikâyetlerin içeriğiyle sınırlıdır.
- **Devralan:** Hizmet başka bir işletmeciye devredilirse bu politika (ya da bir değişiklik bildirimi)
  sizi bilgilendirir.

Bugün başka alıcı yoktur. Planlanan değişiklikler Ek'te anlatılmıştır.

## 7. Bildirim, engelleme ve odadan çıkarma

**Bildirim.** Bir mesajın üzerine basılı tutun (ya da ⋮ menüsü → "Bildir veya engelle"yi veya tek
görümlük bir fotoğrafın menüsünü kullanın), **Bildir**'i seçin, bir sebep belirleyin (*Spam veya
dolandırıcılık*, *Taciz veya tehdit*, *Yasa dışı içerik*, *Çocuk güvenliği* ya da *Başka bir sebep*), o
kişiden gelen mesajlardan eklemek istediklerinizi işaretleyin ve isterseniz bir not ekleyin. Uygulama
ardından abuse@sablekeep.com adresine hazırlanmış bir taslakla **kendi e-posta uygulamanızı** açar. Siz
taslağı inceleyip gönder'e kendiniz basmadıkça hiçbir şey gönderilmez; göndermezseniz bize hiçbir şey
ulaşmaz. Cihazda e-posta uygulaması yoksa bildirim metni panoya kopyalanır; bir e-postaya
yapıştırabilirsiniz.

- Taslakta yalnızca 4. bölümün 14. satırında sayılanlar bulunur: sebep, oda numarası, kısa üye etiketi,
  seçtiğiniz mesajlar (kendi cihazınızda çözülmüş; en çok en yeni 20 mesaj), notunuz ve tek görümlük bir
  fotoğrafı işaretlediyseniz bunu belirten bir satır. Fotoğraflar asla eklenmez.
- Bildirim sizin e-posta sağlayıcınızdan bizim e-posta sağlayıcımıza gider. Sablekeep sunucularına
  **gönderilmez**, orada saklanmaz ve uçtan uca şifreli değildir — sıradan bir e-posta kadar korunur
  (genellikle posta sunucuları arasında TLS).
- Bildirimi siz gönderdiğiniz için e-posta adresinizi görürüz. Bunu yalnızca bildirimi ele almak ve
  gerekirse size yanıt vermek için kullanırız. Bildirilen kişiye, onu kimin bildirdiğini söylemeyiz.
- Bildirimleri kötüye kullanıma karşı önlem almak ve çocukların cinsel istismarı içeren materyallerde,
  [Çocuk Güvenliği Standartları](CHILD_SAFETY_STANDARDS.md) sayfasında anlatıldığı gibi yetkili makamlara
  bildirmek için kullanırız. Saklama süresi: {{REPORT_RETENTION_PERIOD}}; kanun saklamayı gerektiriyorsa
  daha uzun.
- **Dürüst bir sınır:** Odalar, herkes ayrıldıktan sonra genellikle birkaç dakika içinde kapanır ve
  sunucu artık o oda hakkında hiçbir şey tutmaz. Bildirimi okuduğumuzda, adı geçen oda çoktan kapanmış
  olabilir; bu durumda elimizde yalnızca bildirimin kendisi bulunur.

**Engelleme** yalnızca cihazınızda gerçekleşir. Uygulama, engellenen kişinin kimlik açık anahtarını
telefonunuzdaki güvenli depoda saklar; ardından o kişinin mesajları cihazınızda gizlenir ve sahibi
olduğunuz bir odaya katılmak isterse uygulamanız isteği otomatik olarak reddeder. Sunucumuza birini
engellediğiniz bildirilmez (sunucu yalnızca sıradan bir katılım reddi görür). Birlikte bulunduğunuz bir
odada engellenen kişi, ayrılana ya da çıkarılana kadar gönderdiklerinizi görmeye devam edebilir.
Uygulamayı yeniden yükleyen biri yeni bir anahtar alır ve tanınmaz.

**Üyeyi odadan çıkarma** (yalnızca oda sahipleri): Oda sahibinin uygulaması sunucumuzdan o üyenin
üyeliğini sona erdirmesini ister. Sunucu ayrılma zamanını kaydeder, üyenin bağlantısını keser ve o
oturumun yeniden bağlanamaması için üyenin rastgele numarasını 4. bölümün 9. satırında anlatılan
çıkarılanlar listesine ekler. Çıkarılan kişinin daha önce aldığı mesajlar kendi cihazında kalır.

## 8. Yurt dışına aktarım

Sunucularımız {{HOSTING_COUNTRY}} ülkesindedir; veri sorumlusu Türkiye'dedir. Kullanıcılar pek çok
ülkeden bağlandığı için hizmeti kullanmak, verilerinizin {{HOSTING_COUNTRY}} ülkesine aktarılması ve orada
işlenmesi anlamına gelir; Google da verileri pek çok ülkede işler. Bu tür aktarımlar için kanunun güvence
istediği durumlarda (örneğin AB Genel Veri Koruma Tüzüğü ya da 6698 sayılı Kanun'un 9. maddesi)
{{TRANSFER_MECHANISM — ör. yeterlilik kararı, barındırma sağlayıcısıyla standart sözleşme}} yoluna
dayanırız [VERIFY: avukatla].

## 9. Sınırlar — lütfen okuyun

Sablekeep'in **neleri yapamayacağını** bilmenizi istiyoruz:

- **Başka bir kamera.** Birinin ekranını ikinci bir cihazla fotoğraflamasını, videoya almasını ya da bir
  aramayı bu şekilde kaydetmesini hiçbir şey engelleyemez.
- **Ekran görüntüsü koruması yalnızca destekleyen cihazlarda çalışır.** Android'de korunan ekranların
  görüntüsünün ve kaydının alınmasını engelleriz; ancak root'lu ya da değiştirilmiş cihazlar, bazı
  üreticilerin yazılımları, harici yakalama donanımları veya işletim sistemi açıkları bu korumayı aşabilir.
- **Karşı tarafın yaptıkları.** Odadaki herkes kendisiyle paylaşılanı görür ve başka yollarla kopyalayabilir.
- **Depolama ve barındırma katmanında kalanlar.** Yazılımımız kayıtları ve dosyaları siler; sunucu
  kayıtlarını (log) kapattık. Ancak fiziksel disk, işletim sistemi ve barındırma sağlayıcısı bu güvencenin
  dışındadır: Silinen veritabanı satırları ve dosya blokları, üzerine yazılana ya da sıkıştırılana kadar
  diskte kalabilir; barındırma sağlayıcısı da kendi altyapı kayıtlarını (ağ akış verisi, anlık yedekler
  gibi) tutabilir. Kısacası: Oda kapandıktan sonra uygulamanın kendi tuttuğu hiçbir kayıt kalmaz; ancak
  "hiçbir yerde hiçbir iz kalmaz" demiyoruz.
- **Üst veri.** Bkz. 5. bölüm.
- **Hiçbir sistem kusursuz değildir.** Yaygın olarak incelenmiş şifreleme kütüphaneleri kullanır ve iyi
  uygulamaları izleriz; ancak hizmetin hiçbir güvenlik açığı içermediğini garanti edemeyiz.

## 10. Hukuki dayanaklar (AB/AEA, Birleşik Krallık ve benzeri mevzuat)

- **İstediğiniz hizmeti sunmak** (GDPR md. 6(1)(b)): cihaz açık anahtarı, oda, üyelik, davet özetleri,
  şifreli medya ve üst verisi, çevrimiçi durumu, bekleme kayıtları, TURN aktarımı.
- **Meşru menfaat** (md. 6(1)(f)): hizmeti güvenli ve erişilebilir tutmak, kötüye kullanımı önlemek —
  IP tabanlı hız sınırlama, çıkarılanlar listesi, güvenlik olayları, e-postayla gönderdiğiniz
  bildirimlerin (e-posta adresiniz dahil) ele alınması. Bu işlemeyi
  çıkarlarınızın önüne geçmeyecek şekilde asgari ve kısa ömürlü tutarız.
- **Hukuki yükümlülük** (md. 6(1)(c)): Kanunun gerektirdiği durumlarda materyalin saklanması ve bildirilmesi.

## 11. KVKK kapsamında aydınlatma metni (6698 sayılı Kanun)

6698 sayılı Kişisel Verilerin Korunması Kanunu'nun 10. maddesi uyarınca sizi aşağıdaki konularda
bilgilendiririz:

- **Veri sorumlusu:** {{LEGAL_NAME}}, {{POSTAL_ADDRESS}}, privacy@sablekeep.com.
- **İşleme amaçları:** Şifreli oda hizmetinin sunulması; erişim kontrolü; verilerin silinmesi; bilgi
  güvenliğinin sağlanması ve kötüye kullanımın önlenmesi; şikâyetlerin ele alınması; hukuki
  yükümlülüklerin yerine getirilmesi.
- **Hukuki sebepler (md. 5/2):** (c) Sizinle aramızdaki sözleşmenin (Kullanım Koşulları) kurulması veya
  ifasıyla doğrudan ilgili olması; (f) temel hak ve özgürlüklerinize zarar vermemek kaydıyla meşru
  menfaatimiz için zorunlu olması; (ç) hukuki yükümlülüğümüzü yerine getirebilmemiz için zorunlu olması.
- **Toplama yöntemi:** Uygulama ve sunucularımız aracılığıyla, elektronik ortamda, otomatik yollarla;
  bize bildirim ya da ileti gönderdiğinizde e-posta yoluyla.
- **Aktarılan taraflar ve amaçları:** Barındırma sağlayıcısı (veri işleyen; hizmetin barındırılması),
  e-posta sağlayıcısı (veri işleyen; posta kutularımızın barındırılması),
  Google (dağıtıcı sıfatıyla, kendi politikası kapsamında), kanunen yetkili kamu kurum ve kuruluşları
  (hukuki yükümlülük). Yurt dışına aktarım için bkz. 8. bölüm [VERIFY: KVKK md. 9 kapsamındaki aktarım
  aracı].
- **Haklarınız (md. 11):** Kişisel verinizin işlenip işlenmediğini öğrenme; işlenmişse buna ilişkin bilgi
  talep etme; işlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme; yurt içinde veya yurt
  dışında aktarıldığı üçüncü kişileri bilme; eksik veya yanlış işlenmişse düzeltilmesini isteme; md. 7'deki
  şartlar çerçevesinde silinmesini veya yok edilmesini isteme; düzeltme ve silme işlemlerinin aktarılan
  üçüncü kişilere bildirilmesini isteme; münhasıran otomatik sistemlerle analiz edilmesi sonucu aleyhinize
  bir sonuç çıkmasına itiraz etme; kanuna aykırı işleme nedeniyle zarara uğrarsanız zararın giderilmesini
  talep etme. Başvuru yolu 12. bölümde anlatılmıştır.

## 12. Haklarınız ve nasıl kullanacağınız

Yaşadığınız yere göre şu haklara sahip olabilirsiniz: bilgi alma; verilerinize erişme; düzeltme; silme;
işlemenin kısıtlanmasını isteme veya itiraz etme; veri taşınabilirliği; (rızaya dayalı işlemede) rızayı
geri alma; bir denetim makamına şikâyette bulunma (Türkiye'de Kişisel Verileri Koruma Kurumu; AB'de
bulunduğunuz ülkenin veri koruma makamı). Hakkınızda hukuki ya da benzer ölçüde önemli sonuç doğuran
otomatik kararlar vermeyiz.

**Hesap olmadan bu nasıl işler?** Kim olduğunuzu bilmiyoruz ve verilerin çoğu oda kapandıktan sonra
saniyeler ya da dakikalar içinde silinir. Sunucudaki verilerinizi istediğiniz zaman odadan ayrılarak (oda
sahibiyseniz odayı kapatarak) kendiniz silebilirsiniz. Uygulamayı kaldırmak, anahtarlarınızı telefonunuzdan
siler.

Başvuru için privacy@sablekeep.com adresine yazın {{KVKK_BAŞVURU_YÖNTEMLERİ — ör. yazılı başvuru adresi, KEP
adresi; Veri Sorumlusuna Başvuru Usul ve Esasları Hakkında Tebliğ'e göre avukat teyit etmeli}}. Hesap
olmadığı için bir kişiyi verilerle eşleştiremeyiz; bu nedenle veriyi bulmamızı sağlayacak bir bilgi
(örneğin uygulamada gösterilen oda ya da üye numarası [VERIFY: uygulamanın böyle bir numara gösterip
göstermediği]) isteyebiliriz. Oda zaten kapandıysa genellikle verilecek bir şey kalmamış olur.
Başvurunuzu en geç 30 gün içinde ücretsiz olarak sonuçlandırırız; işlem ayrıca bir maliyet gerektirirse
Kurul'un belirlediği tarifedeki ücret alınabilir.

## 13. Çocuklar

Sablekeep çocuklara yönelik değildir; **18 yaş ve üzeri** kişiler içindir. 18 yaşından küçüklerden bilerek
veri toplamayız. Hesap olmadığı için yaş doğrulayamayız; hizmeti bir çocuğun kullandığını düşünüyorsanız
privacy@sablekeep.com adresine yazın. Çocukların cinsel istismarına ve sömürüsüne karşı sıfır tolerans
uygularız — bkz. [Çocuk Güvenliği Standartları](CHILD_SAFETY_STANDARDS.md).

## 14. Güvenlik

- Cihazda uçtan uca şifreleme (X25519 anahtar anlaşması, XChaCha20-Poly1305, Ed25519 imzaları; aramalarda
  DTLS-SRTP). Kendi yazdığımız şifreleme yerine yerleşik kütüphaneler kullanılır.
- Sunucularımıza tüm bağlantılar TLS (HTTPS / güvenli WebSocket) üzerinden yapılır; uygulama şifresiz ağ
  trafiğini engeller.
- Davet kodları yalnızca anahtarlı özet olarak saklanır; gizli anahtarlar kayıtlara yazılmaz.
- Veritabanlarına yalnızca sunucunun iç ağından erişilebilir; bellekteki veriler (Redis) diske yazılmaz.
- Tüm sunucu hizmetlerinde kayıt (log) tutma kapalıdır.
- Uygulama verilerinin Android yedeklemesi kapalıdır; korunan ekranlarda Android'in güvenli pencere
  özelliği kullanılır.

## 15. Bu politikadaki değişiklikler

Hizmet değiştiğinde — özellikle Ek'teki bir özelliği açmadan **önce** — bu politikayı güncelleriz. Yeni
sürümü https://sablekeep.com/tr/gizlilik adresinde yeni bir "son güncelleme" tarihiyle yayınlarız; önemli
değişiklikleri, yürürlüğe girmeden önce uygulama içinde de bildiririz.

## 16. İletişim

{{LEGAL_NAME}}, {{POSTAL_ADDRESS}} · privacy@sablekeep.com

**Dil.** Bu politika İngilizce ve Türkçe olarak sunulur. {{HANGİ_METNİN_ESAS_ALINACAĞI — avukat karar
vermeli; Türkiye'deki kullanıcılar için Türkçe metin en azından eşit derecede bağlayıcı olmalı}}.

---

## EK (TR) — PLANLANAN — açmadan önce güncellenmeli

> **Mevcut uygulamada etkin değildir.** Bu paragraflar `docs/GLOBAL_LAUNCH_PLAN.md` belgesinde planlanan
> özellikleri anlatır. Her biri, özellik yayına çıkmadan **önce** son uygulamaya göre gözden geçirilmeli,
> ana metne taşınmalı ve Veri Güvenliği formu güncellenmelidir.

### E1. Google Play Faturalandırma ile abonelikler (planlanıyor)

- Satın alımlar Google Play üzerinden yapılır. Ödeme bilgilerinizi ve Google hesabınızı **Google** işler;
  kart bilgileriniz ya da Google hesabınızın e-posta adresi bize hiç ulaşmaz.
- Ücretli özellikleri cihazınızda açabilmek için sunucumuz uygulamadan **satın alma jetonunu**, **ürün
  kimliğini** ve satın alma durumunu alır ve bunları Google'ın Play Developer API'si ile doğrular. Satın
  almayı, adınız ya da Google hesabınız değil, uygulamanın ürettiği rastgele bir **takma adlı cihaz
  kimliğine** bağlarız; bu kimlik Google'a gizlenmiş hesap tanımlayıcısı (`obfuscatedExternalAccountId`)
  olarak iletilir.
- Aboneliğin geri yüklenebilmesi için bu takma adlı cihaz kimliği **kalıcıdır** (oda kapanınca silinmez).
  Oda üyelik kayıtlarıyla ilişkilendirilmez [VERIFY: tasarımda].
- Saklama süresi: {{BILLING_RETENTION — ör. abonelik süresince ve vergi/muhasebe mevzuatının gerektirdiği
  süre boyunca}}.
- Hukuki sebep: sözleşmenin ifası; hukuki yükümlülük (vergi/muhasebe).
- Google da ödeme sağlayıcısı olarak satın alma bilgilerini kendi koşulları ve gizlilik politikası
  kapsamında alır.

### E2. Firebase Cloud Messaging ile anlık bildirimler (planlanıyor)

- Açılırsa uygulama Google'ın FCM hizmetine kaydolur ve bir **kayıt jetonu** alır; bu jetonu yalnızca oda
  üyeliğinize bağlı olarak sunucumuza gönderir. Jeton oda kapanınca silinir.
- Sunucumuz **yalnızca veri içeren, içeriksiz** "uyandırma" mesajları gönderir: mesajda ileti metni,
  gönderen, oda adı ya da oda numarası yoktur [VERIFY: son mesaj içeriği]. Uygulama uyanır, şifreli veriyi
  kendi bağlantısı üzerinden alır ve bildirimi cihazda kendisi gösterir.
- **Google'ın gördüğü:** belirli bir cihaza belirli bir anda uyandırma mesajı gönderildiği (zamanlama üst
  verisi) ve kayıt jetonu. Google mesaj içeriğini görmez.
- Hukuki sebep: sözleşmenin ifası (açtığınız bildirimlerin iletilmesi).

### E3. API önünde Cloudflare (olası)

- Benimsenirse API ve gateway'e gelen istekler, güvenlik (DDoS koruması) ve iletim amacıyla veri işleyen
  sıfatıyla Cloudflare, Inc. üzerinden geçer. Cloudflare, kendi veri işleme koşulları kapsamında IP
  adresinizi, istek üst verisini ve (TLS'i sonlandırsa da hâlâ uçtan uca şifreli olan) içeriği işler.
  Yurt dışına aktarım güvenceleri 8. bölümde anlatılır. TURN trafiği Cloudflare'den geçmez [VERIFY].

### E4. İsteğe bağlı hata bildirimi (ekleniyor — varsayılan olarak kapalı)

- Siz açmadıkça **kapalı** duran bir ayar; açarsanız uygulama karşılaştığı hataların sayısını bize
  gönderir. Her kayıt yalnızca **hata türünü** (örneğin "arama bağlanamadı") ve **uygulama sürümünü**
  içerir — mesaj içeriği, oda ya da üye numarası, cihaz tanımlayıcısı yoktur; IP adresi saklanmaz
  [VERIFY: son içerik ve sunucunun bu uç noktada IP adresi tutmadığı].
- Amaç: hataları bulup düzeltmek. Hukuki sebep: açık rızanız (ayarı siz açarsınız, istediğiniz zaman
  kapatabilirsiniz). Saklama süresi: {{DIAGNOSTICS_RETENTION_PERIOD}}.

### E5. Sunucu tarafı kullanım toplamları (ekleniyor)

- Sunucumuz kaç oda açıldığını ve katılındığını, kaç aramanın başarıyla bağlandığını yalnızca toplam
  sayılar olarak sayabilir (örneğin "bugün 120 oda açıldı"). Bu toplamlar hiçbir oda, üye, cihaz ya da IP
  adresiyle ilişkilendirilmez ve kimseyi tanımlamaz [VERIFY: son uygulama].
- Amaç: kapasite planlaması ve güvenilirlik. Hukuki sebep: meşru menfaat.
