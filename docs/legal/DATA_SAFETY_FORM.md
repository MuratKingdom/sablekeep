# Sablekeep — Google Play Data safety form: answer sheet

> **DRAFT — requires review before submission.** See [README.md](README.md).
> Prepared 2026-10-05 from the code in this repository; **re-checked 2026-10-06** after in-app
> reporting, local blocking, member removal, first-run 18+/terms acceptance and shareable invite links
> shipped.
>
> - **§1–§2 (TODAY)** = what the shipped build does. Enter these answers now.
> - **§5 (LATER)** = Play Billing, push (FCM), optional error reports — **not shipped**. Nothing in §5 may
>   be entered in Play Console until the feature is in a release build.
>
> Items marked **[VERIFY]** need a check against the current Play Console help text or the final
> implementation. The form must stay consistent with [PRIVACY_POLICY.md](PRIVACY_POLICY.md). If you change
> one, change both.
>
> *(TR özet: Bu dosya Play Console'daki "Veri güvenliği" formunun doldurma kılavuzudur. §1–§2 bugünkü
> sürümdür ve şimdi girilir; §5 henüz yayımlanmamış özellikler (Billing, push, isteğe bağlı hata
> bildirimi) içindir ve o özellikler çıkmadan girilmez.)*

---

## 0. Interpretation notes (read before filling)

1. **End-to-end encrypted content.** Play's guidance treats data that leaves the device only in end-to-end
   encrypted form — readable only by sender and recipient, not by the developer — as not requiring
   disclosure as "collected" [VERIFY current wording in Play Console Help → "Data safety" →
   "Data collection" exemptions]. Messages, photos and call audio/video in Sablekeep fall under this:
   - messages: encrypted on device, relayed as ciphertext by `apps/gateway/src/session.ts`, never stored
     (no message table in `apps/api/prisma/schema.prisma`; `SecureCiphertext` was dropped, schema line 197);
   - view-once photos: EXIF removed and encrypted on device (`apps/mobile/lib/core/crypto/media_seal.dart`),
     stored only as an opaque blob (`apps/api/src/modules/media/media.service.ts`);
   - calls: WebRTC DTLS-SRTP, relayed by TURN (`apps/api/src/modules/call/turn.service.ts`, relay-only
     policy).
2. **Ephemeral processing** in Play's sense = held only in memory and kept no longer than needed to serve the
   request in real time. Data that we write to the database while a room exists (minutes to hours) is
   **not** ephemeral, even though it is short-lived. We answer "No" in those cases to stay conservative.
3. **IP addresses** are not a separate Play data type. We do not derive location from them, so we do not
   declare "Approximate location" [VERIFY — some reviewers expect IP to be considered; Play's definition of
   approximate location is location derived at ≤3 km² precision]. They are processed transiently for rate
   limiting (`apps/api/src/common/http-options.ts`, `apps/gateway/src/rate-limit.ts` — Redis key
   `ratelimit:ip:{ip}:conn`, 60 s expiry) and by the TURN relay (logging disabled:
   `infra/coturn/turnserver.prod.conf.template`, `no-stdout-log`, `log-file=/dev/null`).
4. **Service providers.** Transfers to a service provider that processes data on our behalf (hosting
   provider; our email provider) are **not "sharing"** under Play's definitions [VERIFY].
5. **No third-party SDKs that collect data.** `apps/mobile/pubspec.yaml` contains only: cryptography,
   http, web_socket_channel, flutter_webrtc, image_picker, qr_flutter, flutter_secure_storage,
   flutter_local_notifications, intl, flutter_localizations. **No analytics, ads, crash reporting, Firebase
   or Play Billing library.** [VERIFY transitive dependencies in the release build's merged manifest /
   dependency tree.]
6. **User-initiated reports (shipped 2026-10-06).** Reporting does **not** go through our servers. The app
   builds a `mailto:` draft (`apps/mobile/lib/core/moderation/report_composer.dart`) and hands it to the
   user's **own email app** (`ExternalLinks.composeEmail`, Android `ACTION_SENDTO`); the user reviews and
   sends it to abuse@sablekeep.com. If no email app exists, the text is copied to the clipboard instead
   (`apps/mobile/lib/features/moderation/moderation_flow.dart`). Content: reason key, room ID, a short
   member label, up to 20 messages **the reporter selected** (decrypted on their device, with sender
   label and UTC time), an optional note (≤ 400 chars), and a flag line if a view-once photo was reported
   (the photo is never attached). Because it is an email, we also receive the reporter's email address.

   *Is this "collected"?* Arguably not: the app never transmits it — the user's email app does, at the
   user's explicit action. But the data ends up with the developer, and Play's definition of collection is
   about data leaving the device to the developer "through your app". **We recommend the conservative
   declaration** in §2 (Messages → Other in-app messages; App activity → Other user-generated content;
   Personal info → Email address — each *Optional*, purpose *Fraud prevention, security, and compliance*,
   not shared). Over-declaring an optional, user-initiated flow costs little; under-declaring risks a
   policy strike. Forwarding a report to NCMEC or authorities is a legal-obligation disclosure, which Play
   does not count as "sharing" [VERIFY].
7. **Blocking and terms acceptance are local only.** The block list (identity public keys) lives in
   secure storage on the device (`apps/mobile/lib/core/moderation/block_list_store.dart`); the server only
   sees an ordinary lobby rejection when the app auto-rejects a blocked person
   (`apps/mobile/lib/core/session/session_controller.dart` `_autoRejectBlocked`). The accepted terms
   version (`kTermsVersion = '2026-10-05'`, `apps/mobile/lib/features/onboarding/terms_acceptance.dart`) is
   stored on the device. Neither is collected.
8. **Member removal** uses the existing REST endpoint `POST /rooms/:id/members/:memberId/remove`
   (`apps/api/src/modules/rooms/room.controller.ts:90`); it adds no new data type — it sets `leftAt` and
   the `revoked:member:{id}` Redis key already covered under "Device or other IDs".
9. **Invite links** (`https://join.sablekeep.com/#t=<code>`) keep the code in the URL fragment, which the
   browser never sends to the server; the static page `infra/join-page/` has no cookies, analytics or
   third-party resources. Nothing to declare.
10. **Reviewer echo room (implemented — `apps/review-bot`, `docs/REVIEW_NOTES.md`).** A server-operated
    test participant (the "review bot") that is a real E2EE member of a single 1:1 test room, reachable only
    with a review-only code given to Google's reviewer. It is **off by default** (`REVIEW_MODE=false`) and
    switched on only during a review; it is never in regular users' rooms. Because it is a participant it
    **can read the messages sent in that test room**; it uses them only to echo them back for the review,
    keeps them in memory only for the reply, never stores or logs them, and drops its keys when the room
    closes. This is disclosed to the reviewer in the bot's first message and in the privacy policy (section
    5, "One exception: the app-review test room"). It processes only the reviewer's test messages, not user
    data, so no change to the form is proposed; it is described in the App access notes [VERIFY with Play
    policy whether ephemeral processing of reviewer test messages needs a declaration].

---

## 1. Overview questions — TODAY

| Question | Answer TODAY | Justification |
|---|---|---|
| Does your app collect or share any of the required user data types? | **Yes** | "Device or other IDs" and "App activity → Other actions" (room operation), plus the optional, user-initiated report email (note 0.6). See §2. |
| Is all of the user data collected by your app encrypted in transit? | **Yes** [VERIFY for report emails] | App enforces HTTPS/WSS: `apps/mobile/lib/core/config/app_config.dart:67` requires `https://` and `wss://`; cleartext blocked via `android:networkSecurityConfig` in `AndroidManifest.xml`; Caddy terminates TLS for api./gw./blob. (`infra/Caddyfile`); TURN offers TLS on 5349, and call media is DTLS-SRTP regardless. Report emails travel between the user's email provider and ours, normally over TLS; to make "Yes" defensible, enable TLS-only receiving (MTA-STS / provider "require TLS") for sablekeep.com mail [VERIFY]. |
| Do you provide a way for users to request that their data is deleted? | **Yes** | (a) Leaving a room deletes membership; when the owner or last member leaves, the room is closed and all its rows are purged (`apps/api/src/modules/rooms/room.service.ts` `closeRoom`, `apps/worker/src/adapters/prisma-room.repo.ts` `purge`). (b) Automatic deletion (see retention in §4). (c) Email request to privacy@sablekeep.com — also covers report emails. |
| Does your app allow users to create an account? | **No** | No sign-up, login, phone or email. |
| Account deletion URL | Not applicable | — |
| Independent security review (MASA) | No | Optional; consider later. |
| Target audience / families | Not designed for children; 18+ (first-run self-declaration) | Not part of the Data safety form, but must match. `apps/mobile/lib/features/onboarding/`. |

---

## 2. Data types — TODAY (shipped build)

Legend: **Coll.** = collected · **Shared** = shared with third parties (Play definition) · **Eph.** =
processed ephemerally · **Req.** = required or optional for users · Purposes use Play's labels.

### Location

| Data type | TODAY | Justification |
|---|---|---|
| Approximate location | Not collected | No location permission in `AndroidManifest.xml`; IP not used for location (note 0.3). |
| Precise location | Not collected | Same. |

### Personal info

| Data type | TODAY | Justification |
|---|---|---|
| Name | Not collected | No profile fields in schema. A display name the reporter's email client adds to a report email is incidental; covered by the email-address declaration below [VERIFY]. |
| Email address | **Coll.: Yes · Shared: No · Eph.: No · Req.: Optional** · Purpose: **Fraud prevention, security, and compliance** | Only when a user chooses to send a report (or writes to us): the sender address arrives with the email (note 0.6). Not used for marketing. The app itself never asks for or stores an email address. |
| User IDs | Not collected | No accounts. |
| Address, Phone number, Race and ethnicity, Political or religious beliefs, Sexual orientation, Other info | Not collected | None of these exist in `schema.prisma` or the client. |

### Financial info

| Data type | TODAY | Justification |
|---|---|---|
| User payment info | Not collected | No payments in the shipped app; no Play Billing library in `pubspec.yaml`. |
| Purchase history | Not collected | Same. (Changes with Billing — see §5.) |
| Credit score, Other financial info | Not collected | — |

### Health and fitness · Calendar · Contacts · Web browsing · Files and docs

| Data type | TODAY | Justification |
|---|---|---|
| All types in these categories | Not collected | No related permissions (`AndroidManifest.xml`) or code paths. Contacts are never read; invites are shared by the user via QR, link or the system share sheet. |

### Messages

| Data type | TODAY | Justification |
|---|---|---|
| Emails | Not collected | The report is an email, but its content is declared under "Other in-app messages" / "Other user-generated content"; we do not access the user's mailbox [VERIFY label choice]. |
| SMS or MMS | Not collected | No SMS permission. |
| Other in-app messages | **Coll.: Yes · Shared: No · Eph.: No · Req.: Optional** · Purpose: **Fraud prevention, security, and compliance** | Normal room messages are E2EE and **not** collected (note 0.1). Only messages a reporter **selects** for a report reach us, via their own email app (note 0.6). Retention: {{REPORT_RETENTION_PERIOD}}. |

### Photos and videos

| Data type | TODAY | Justification |
|---|---|---|
| Photos | **Not collected** (E2EE, note 0.1) | Encrypted on device, server stores only an opaque blob plus size (`MediaBlob.sizeBytes`). Allowed upload types are JPEG/PNG/binary (`apps/api/src/modules/media/dto.ts`). Reports **never** attach photos — a reported view-once photo only adds a text flag (`report_composer.dart`, `mediaFlagged`). |
| Videos | Not collected | Current picker is image-only. Video calls are E2EE live streams, not files. |

### Audio files

| Data type | TODAY | Justification |
|---|---|---|
| Voice or sound recordings | Not collected | Microphone is used only for live calls (E2EE DTLS-SRTP), nothing is recorded or uploaded. |
| Music files, Other audio files | Not collected | — |

### App activity

| Data type | TODAY | Justification |
|---|---|---|
| App interactions | Not collected | No analytics. |
| In-app search history | Not collected | No search feature. |
| Installed apps | Not collected | The `<queries>` entry in the manifest is Flutter's default PROCESS_TEXT query, not app inventory. |
| Other user-generated content | **Coll.: Yes · Shared: No · Eph.: No · Req.: Optional** · Purpose: **Fraud prevention, security, and compliance** | The reporter's free-text note and chosen reason in a report email (note 0.6). Room content itself stays E2EE and is not collected. |
| Other actions | **Coll.: Yes · Shared: No · Eph.: No · Req.: Required** · Purpose: **App functionality**, **Fraud prevention, security, and compliance** | Room membership with role and join/leave times (`RoomMember`; removal sets `leftAt`), room created/ended/emptySince times (`Room`), view-once open records (`MediaOpen`), security events such as "screenshot detected" (`SecurityEvent`), presence (Redis `presence:{room}:{member}`, 30 s TTL — `apps/gateway/src/presence/presence.ts`). All deleted when the room closes (cascade in `schema.prisma`; purge in `prisma-room.repo.ts`). Local blocking is **not** collected (note 0.7). [VERIFY whether the current client actually posts security events to the REST endpoint — `apps/api/src/modules/security-events/`; the gateway only relays them.] |

### App info and performance

| Data type | TODAY | Justification |
|---|---|---|
| Crash logs | Not collected | No crash SDK; server logging disabled (`docs/DECISION_2026-08-22_ZERO_TRACE_SERVER.md`). Android vitals data is collected by Google, not by the app [VERIFY that this needs no declaration]. (Changes if the optional error counter ships — see §5.) |
| Diagnostics, Other app performance data | Not collected | Worker health endpoint exposes only aggregate counters, not user data (`apps/worker/src/health.ts`). |

### Device or other IDs

| Data type | TODAY | Justification |
|---|---|---|
| Device or other IDs | **Coll.: Yes · Shared: No · Eph.: No · Req.: Required** · Purpose: **App functionality**, **Fraud prevention, security, and compliance** | Device-generated identity public key (long-lived per device, `apps/mobile/lib/core/crypto/self_key_store.dart`) registered as a new server-side `Identity` record on every join (`apps/api/src/modules/identity/identity.service.ts`); random member ID (in JWT, TURN username `expiry:memberId`, and the `revoked:member:{id}` Redis key kept up to 30 days — `room.service.ts:349`, `config.ts` `memberSessionTtl`). All except the revocation key are deleted with the room. Report emails additionally carry the room ID and a 4-character member label — covered by the same purpose. |

---

## 3. Data deletion — explanation for Play Console

Suggested text (≤ 500 characters, adjust to the final UI):

> Sablekeep has no accounts. Server-side data exists only while a room is open: leaving a room deletes your
> membership, and when the room closes all of its records and encrypted media are deleted automatically.
> Reports you email us are kept for a limited time. Uninstalling the app deletes your keys and block list
> from your device. To ask us to delete anything, email privacy@sablekeep.com.

If Play requires a web deletion-request URL (e.g. after billing introduces a persistent device ID), publish
a page at {{DELETION_URL — e.g. https://sablekeep.com/delete}} explaining the above and how to clear the
pseudonymous device ID / subscription link [VERIFY requirement].

---

## 4. Retention facts used above (from code, defaults)

| Item | Default | Source |
|---|---|---|
| Lobby (waiting / approved / rejected) | 600 s | `apps/api/src/common/config.ts` `WAITING_TTL_SECONDS` |
| Presence | 30 s, refreshed by heartbeat | `apps/gateway/src/config.ts` `PRESENCE_TTL_SECONDS` |
| Empty-room grace before close | 60 s | `config.ts` `EMPTY_ROOM_GRACE_SECONDS` |
| Never-joined room GC | 86 400 s (24 h) | `config.ts` `ABANDONED_ROOM_GC_SECONDS` |
| Room sweep interval | 30 s | `config.ts` `ROOM_LIFECYCLE_SWEEP_SECONDS` |
| Worker poll (wipe/purge) | 5 s | `apps/worker/src/config.ts` `WORKER_POLL_INTERVAL_MS` |
| Succeeded deletion jobs kept | 10 min | `apps/worker/src/config.ts` `WORKER_JOB_RETENTION_MS` |
| Media lifetime | client-chosen, 10 s – 3 600 s | `apps/api/src/modules/media/dto.ts` `MEDIA_TTL_MAX_SEC` |
| Media presigned upload / download URL | 120 s / 60 s | `media.service.ts` `PUT_TTL_SEC` / `GET_TTL_SEC` |
| Member session (JWT) and removal list | 30 days | `config.ts` `MEMBER_SESSION_TTL_SECONDS`; `room.service.ts:349` |
| TURN credential | 300 s | `config.ts` `TURN_TTL_SEC` |
| API rate limit window | 1 min, in-process memory | `http-options.ts`, `config.ts` `RATE_LIMIT_*` |
| Gateway IP connection counter | 60 s (Redis) | `apps/gateway/src/rate-limit.ts` |
| Redis persistence | off | `infra/docker-compose.prod.yml` `--save "" --appendonly no` |
| Container / proxy / TURN logs | off | `docker-compose.prod.yml` `logging.driver: none`; `infra/Caddyfile` `output discard`; coturn `log-file=/dev/null` |
| Report emails (abuse mailbox) | {{REPORT_RETENTION_PERIOD}} | Mailbox policy at {{EMAIL_HOSTING_PROVIDER}} — not in code |

Production values are set in the server `.env`, which was not inspected [VERIFY].

---

## 5. LATER — not shipped; do NOT enter until the feature is in a release build

> Planned in `docs/GLOBAL_LAUNCH_PLAN.md` (G3 push, G4 billing) or being built now. None of this is in the
> shipped app: there is no Firebase, FCM or Play Billing dependency in `apps/mobile/pubspec.yaml`
> (the file explicitly records "FCM YOK" — no FCM — as a design decision). Update the Privacy Policy
> appendix and this form **in the same release** that turns a feature on.

### 5.1 Play Billing (planned, G4)

| Data type | Answer once Billing ships | Justification |
|---|---|---|
| Financial info → Purchase history | Coll.: Yes · Shared: No · Eph.: No · Req.: Optional (only users who buy) · Purpose: **App functionality**, **Account management** [VERIFY label choice] | Server receives purchase token, product ID and state and verifies them via Google Play Developer API. |
| Financial info → User payment info | Not collected | Card data is handled entirely by Google Play. |
| Personal info → User IDs | Not collected [VERIFY] | The pseudonymous device ID is declared under "Device or other IDs"; reconsider if Play reviewers classify it as a user ID. |
| Device or other IDs | Add: persistent pseudonymous device ID (passed to Google as `obfuscatedExternalAccountId`); purpose add **Account management** (restoring purchases) | Persistent, unlike today's per-room IDs. |
| Account creation question | Still **No** [VERIFY] | Confirm Play does not treat the pseudonymous device ID as an account; if it does, a deletion URL is required (§3). |

### 5.2 Push via Firebase Cloud Messaging (planned, G3 — currently rejected by design)

| Data type | Answer once push ships | Justification |
|---|---|---|
| Device or other IDs | Add: FCM registration token, Req.: Optional if push can be turned off; Shared: No (Google as service provider, note 0.4) | Token stored per room membership, deleted on room close. The Firebase Messaging SDK may collect a Firebase installation ID — declare per Google's SDK disclosure [VERIFY]. |
| Messages → Other in-app messages | No change from TODAY | Push payloads must stay content-free [VERIFY final payload]. |

### 5.3 Optional error counter (being built — off by default)

When enabled in a release build, declare:

| Data type | Answer when enabled | Justification |
|---|---|---|
| App info and performance → **Crash logs** and/or **Diagnostics** | Coll.: Yes · Shared: No · Eph.: No · Req.: **Optional** (off by default; user opts in) · Purpose: **Analytics** [VERIFY: or **App functionality** if used only for bug fixing — Play's "Analytics" label is the conservative choice] | Content-free: error type + app version only, no device ID, no room/member ID [VERIFY final payload and that the endpoint stores no IP]. |

Server-side aggregate counters (rooms created/joined, call success) are plain totals not linked to any user
or device; they are not user data and need no declaration [VERIFY final implementation].
