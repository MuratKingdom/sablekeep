# Sablekeep — Play Console declarations (text to paste + demo-video shot lists)

> Prepared 2026-10-06 on branch `fix/ship-readiness` for `com.foxroot.sablekeep` v1.0.0.
> Every claim below was checked against the code on that date:
> `apps/mobile/android/app/src/main/AndroidManifest.xml`,
> `apps/mobile/android/app/src/main/kotlin/com/foxroot/tokengate_mobile/KeepAliveService.kt`,
> `apps/mobile/lib/core/notify/keep_alive.dart`, `apps/mobile/lib/app.dart` (`_SessionFlowScreenState`).
> If any of those files change, re-check this document before the next submission.
>
> Honesty line applies here too (PRODUCT_BRIEF §4): never write "no trace", "untraceable",
> "screenshot-proof", "can't be recorded", "100% secure/private", "military-grade" or "Zero-Trace".

*(TR özet: Play Console'daki ön-plan servisi beyanları, demo videosu çekim listeleri ve App content
bölümündeki diğer cevaplar. Metinler İngilizce girilir; kutulardaki metni olduğu gibi yapıştırın.)*

---

## 0. What the code actually does (reference for every answer below)

| Fact | Where |
|---|---|
| One service, `KeepAliveService`, declared `foregroundServiceType="specialUse|microphone|camera"`, `exported="false"`, with `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` = "Keeps the end-to-end encrypted session connection alive while a room is open". | AndroidManifest.xml |
| Started when the room screen (`SessionFlowScreen`) is shown: the waiting lobby, waiting for approval, and the chat. Not started on the home, create or join screens. | `app.dart` `initState` → `_keepAlive.start(...)` |
| Stopped when the room screen is disposed: the user leaves, the owner closes the room, the room is closed by the server, or the session ends with an error. The notification is removed (`STOP_FOREGROUND_REMOVE`). | `app.dart` `dispose` → `_keepAlive.stop()`; `KeepAliveService.onDestroy` |
| `START_NOT_STICKY`: if Android kills the process, the service is **not** restarted. The session is already gone at that point, and silently reviving it would mean "I thought I closed it, but it was still running". | `KeepAliveService.onStartCommand` |
| Persistent notification is neutral: title "Sablekeep", text "Secure session open" (TR: "Güvenli oturum açık"), lock icon, low-importance channel "Session" (no sound, no pop-up, no badge). No room, person or message content. Tapping it returns to the app. | `KeepAliveService.buildNotification`, `app_en.arb` `notifyKeepAlive` |
| Base type on Android 14+ is `specialUse` (on Android 11–13 the service starts without a type, which those versions allow). | `KeepAliveService.baseType` |
| Microphone type is **added** only while a call is `connecting` or `active` **and** `RECORD_AUDIO` is granted. Camera type is added only during a **video** call **and** if `CAMERA` is granted. When the call ends the service returns to the base type. If Android refuses the media type, the service falls back to the base type (session stays connected; background call media is then not guaranteed). | `app.dart` `_onCallState` → `setCallMedia`; `KeepAliveService.serviceType` / `startWithType` |
| No third-party push. No FCM, no Firebase, no WorkManager in the app. Background alerts for a new message or incoming call are local notifications created on the device from the live connection, with neutral text ("You have a new message", "Incoming voice call"). | `pubspec.yaml`, `core/notify/local_notifier.dart` |

---

## 1. Foreground service: `specialUse`

**Play Console → App content → Foreground service permissions → Special use.**

### 1a. Description of the feature (paste)

> Sablekeep is an end-to-end encrypted messaging and calling app built around temporary "rooms". While a
> room is open (waiting for the other person, waiting for the owner's approval, or chatting), the app keeps
> one encrypted WebSocket connection to our relay server. Messages, view-once photos and incoming calls
> arrive only over that live connection: the server does not store messages for later delivery, and the
> app does not use any third-party push service.
>
> The foreground service exists only to keep that connection alive when the user switches to another app
> for a moment (for example to check a document they were asked about) while the room is still open. It
> shows a persistent, low-importance notification with neutral text ("Secure session open"), which never
> contains the room, the other person or any message content. The service starts when a room screen opens
> and stops, removing the notification, as soon as the user leaves the room, the room is closed, or the
> session ends. It uses START_NOT_STICKY and is never restarted by the system on its own. It does not run
> when no room is open.

### 1b. Why not FCM, WorkManager or another API (paste if asked "why can't you use an alternative")

> - **Firebase Cloud Messaging / any push service:** the app is designed so that no third party learns
>   when someone receives a message or a call. A push service would see the timing of every message to
>   every device, which is exactly the metadata this product is built not to share. The app has no
>   Firebase or other push SDK.
> - **WorkManager / JobScheduler:** these defer and batch work, with no guaranteed start time. A live
>   conversation and an incoming call need the connection to stay open continuously; a message or call
>   that arrives while the process is asleep is lost, because the server does not keep it for later.
> - **dataSync type:** on Android 15 it is limited to about 6 hours per day and is meant for transferring
>   data, not for holding an interactive session open. It would cut a long conversation off without warning.
> - **shortService:** limited to about 3 minutes, far shorter than a normal conversation.
> - **phoneCall type:** the app does not integrate with the Telecom framework, and the service is needed
>   while chatting, not only during a call. During calls the service adds the microphone (and, for video,
>   camera) types — see the separate declarations.

### 1c. Impact if the task is deferred or interrupted (paste)

> If Android stops the process while the room is open, the encrypted connection drops. The user stops
> receiving messages and incoming calls from that room without being told, and anything sent to them in
> the meantime is lost, because the server does not store messages for later delivery. The other person
> sees them as offline. The user has to rejoin with a new invite and the owner's approval.

### 1d. Demo video shot list — `specialUse` (target 40–55 s)

**Recording method:** in-room screens use `FLAG_SECURE`, so a screen recording of the chat comes out black
(Samsung blocks the recording entirely). Film **the phone screen with a second camera** (a second phone on a
stand, steady, screen brightness up, no reflections). Use a release build from the store track, a second
phone as the other participant, Android 14 or 15, notification permission granted, device language English.
Upload unlisted to YouTube; paste the link into the declaration.

| # | Time | Action on screen | What the viewer must see |
|---|---|---|---|
| 1 | 0–4 s | Home screen of Sablekeep. Pull down the notification shade. | No Sablekeep notification while no room is open. Close the shade. |
| 2 | 4–12 s | Tap **Create a private room** → keep "2" people → **Create room**. Lobby with invite code + QR appears. | The room is now open (waiting for a guest). |
| 3 | 12–16 s | Pull down the shade. | A persistent notification "Sablekeep — Secure session open" with a lock icon. No room name, no person, no message text. Close the shade. |
| 4 | 16–24 s | On the second phone, join with the code; on the first phone approve the guest. Chat opens. | Normal start of a room. |
| 5 | 24–32 s | First phone: press Home and open another app (e.g. Files). Second phone: send "Are you still there?". | First phone shows a local notification "You have a new message" (no content), i.e. the connection survived in the background. |
| 6 | 32–38 s | Tap the notification → back in the room. | The message is there. |
| 7 | 38–46 s | Leave the room (back → **Close and leave**). Pull down the shade. | The persistent notification is **gone**. |
| 8 | 46–50 s | Optional caption card: "The service runs only while a room is open." | — |

---

## 2. Foreground service: `microphone`

### 2a. Description (paste)

> Sablekeep offers end-to-end encrypted voice calls (one-to-one and small groups) inside an open room.
> When a call is connecting or active, the app's existing foreground service (already running because a
> room is open) adds the microphone type, so that the user can keep talking if they switch to another app
> or turn the screen off during the call. The microphone type is added only during a call and only if the
> user has granted the microphone permission. When the call ends the service drops the microphone type
> immediately; when the user leaves the room the service and its notification stop entirely.

### 2b. Impact if deferred or interrupted (paste)

> Since Android 11, an app in the background loses microphone access unless it runs a foreground service
> of the microphone type. Without it, the other people in the call would stop hearing the user as soon as
> the user switches apps or locks the screen, in the middle of the conversation and without warning.

### 2c. Demo video shot list — `microphone` (target 35–50 s)

Film with a second camera (call screen is protected by `FLAG_SECURE`). Two phones, both in the frame or
cut between them; sound recorded by the filming camera so the viewer hears the call.

| # | Time | Action | What the viewer must see / hear |
|---|---|---|---|
| 1 | 0–6 s | Both phones are in an open room. Phone A taps **Voice call**; phone B taps **Accept**. Android asks for the microphone permission the first time → **Allow**. | Permission prompt appears only when the call starts. |
| 2 | 6–14 s | Both speak a line. | Call screen "Connected"; audio in both directions. |
| 3 | 14–24 s | Phone A presses Home, opens another app, then locks the screen. Person A keeps speaking. | Phone B still hears A. Phone A shows the microphone-in-use indicator and the "Secure session open" notification. |
| 4 | 24–32 s | Unlock phone A, tap the notification → back to the call. Tap **End call**. | Call ends; the microphone indicator disappears. |
| 5 | 32–40 s | Leave the room on phone A; pull down the shade. | No Sablekeep notification remains. |

---

## 3. Foreground service: `camera`

### 3a. Description (paste)

> Sablekeep offers end-to-end encrypted video calls (one-to-one and small groups) inside an open room. During
> a video call only, the app's foreground service adds the camera type so that the video does not freeze
> or go black when the user briefly switches apps (for example to look something up while still on the
> call). The camera type is added only for a video call, only if the user has granted the camera
> permission, and is removed as soon as the call ends. No photos or video are captured or stored by this
> service; the camera feed goes only into the encrypted call.

### 3b. Impact if deferred or interrupted (paste)

> Since Android 11, a background app loses camera access unless it runs a foreground service of the camera
> type. Without it, the other participants' view of the user goes black as soon as the user switches apps,
> and the call has to be restarted.

### 3c. Demo video shot list — `camera` (target 35–50 s)

| # | Time | Action | What the viewer must see |
|---|---|---|---|
| 1 | 0–6 s | Room open on both phones. Phone A taps **Video call**; phone B accepts. Camera permission prompt on first use → **Allow**. | Prompt appears only when a video call starts. |
| 2 | 6–14 s | Both people visible on each other's screens. | Two-way video. |
| 3 | 14–24 s | Phone A presses Home and opens another app for ~5 s. | On phone B, A's video keeps going (not black, not frozen); phone A shows the camera-in-use indicator and the persistent notification. |
| 4 | 24–32 s | Phone A returns via the notification; taps **Turn off camera** (audio continues), then **End call**. | Camera indicator disappears when the camera is off / call ends. |
| 5 | 32–40 s | Phone A leaves the room; shade pulled down. | Notification gone. |

> One combined video (specialUse → voice call → video call, about 2 minutes) is acceptable if Play Console
> accepts the same link for all three; keep the per-type segments in the order above and add caption cards
> ("Room open → service starts", "Voice call in background", "Video call in background", "Leave → service stops").
> The same footage covers `{{CALL_DEMO_VIDEO_URL}}` in [REVIEW_NOTES.md](REVIEW_NOTES.md) — add a view-once
> photo being sent and opened once so the reviewer sees that too.

---

## 4. Other App content answers

### 4a. Data safety
Use [docs/legal/DATA_SAFETY_FORM.md](legal/DATA_SAFETY_FORM.md) §1–§2 (shipped build only). Do **not**
enter anything from its §5 (Billing, push, error reports) until those ship. The form must match
[docs/legal/PRIVACY_POLICY.md](legal/PRIVACY_POLICY.md); change both together.

### 4b. Privacy policy URL
`https://sablekeep.com/privacy` (served by `infra/legal-site`). Remove the draft banner and fill the
placeholders before submitting.

### 4c. App access
"All or some functionality is restricted" → paste Part 1 of [docs/REVIEW_NOTES.md](REVIEW_NOTES.md)
(echo room). Before submitting: `REVIEW_MODE=true` on the server, review bot running, fresh
`REVIEW_INVITE_CODE`, call demo video link filled in. Switch it off and rotate the code after review.

### 4d. Ads
**No, my app does not contain ads.** (No ad SDK in `pubspec.yaml`.)

### 4e. Content rating (IARC questionnaire)
- Category: **All other app types** (not a game). Primary category on the listing: **Communication**.
- Violence, sexuality, language, controlled substances, gambling: **No** (the app itself contains none).
- **Does the app allow users to interact or exchange content?** **Yes** — users communicate with each other
  (text, images, voice and video calls).
- **Does the app share the user's current physical location with other users?** **No.** (Photos have
  EXIF/GPS stripped before encryption: `media_seal.dart`.)
- **Does the app allow users to purchase digital goods?** **No** (no Play Billing in v1.0.0).
- **Unrestricted internet / web browser?** **No.**
- Expect a rating with the "Users Interact" interactive element. That is correct and should not be avoided.

### 4f. Target audience and content
- Target age group: **18 and over only.** The app shows an 18+ / terms acceptance on first run
  (`onboardingAgree`). Do not tick any under-18 group (that would pull in the Families policy).
- "Could the app unintentionally appeal to children?" **No** — plain, text-only design, no characters,
  no games, no child-oriented content.
- Child safety standards URL (required for social/communication apps): `https://sablekeep.com/child-safety`;
  CSAM contact: childsafety@sablekeep.com.

### 4g. User-generated content / reporting (asked in several places)
In-app: long-press a message → **Report** (opens a pre-filled email draft to abuse@sablekeep.com containing
only the messages the reporter selects) or **Block** (hides that person's messages on this device and keeps
them out of rooms the user creates). The room owner can **Remove from room**. Every person needs the owner's
approval to join. State honestly that Sablekeep cannot read room content and acts on what reporters send.

### 4h. News app
**No.**

### 4i. Government app / financial features / health
**No / None / No.**

### 4j. Encryption and export
- Google Play has **no export-classification question** like Apple's; by publishing you confirm in Play
  Console (Pricing & distribution) that the app complies with export laws.
- What the app uses: standard, published algorithms only, for protecting user communications —
  X25519 key agreement, XChaCha20-Poly1305, Ed25519 signatures, WebRTC DTLS-SRTP for calls, TLS for
  transport. No proprietary or non-standard cryptography.
- Working assumption: **mass-market encryption** (US EAR Category 5 Part 2, typically ECCN 5D992.c via
  License Exception ENC §740.17(b)(1)), which may require an annual self-classification report to BIS when
  distributed from US servers; France requires a declaration (ANSSI) for supplying encryption means in some
  cases. **[LAWYER TO CONFIRM]** before the production release, including whether anything is required
  under Turkish law. Do not exclude countries until the lawyer answers.

### 4k. Permissions shown on the listing (sanity check)
Merged release manifest (build of 2026-10-05, `build/app/intermediates/merged_manifest/release/`):
`INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE` (+ `SPECIAL_USE`,
`MICROPHONE`, `CAMERA`), `RECORD_AUDIO`, `CAMERA`, `MODIFY_AUDIO_SETTINGS`, plus `VIBRATE` and the
`DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` added by plugins. No location, contacts, SMS, call log, storage or
accessibility permissions; photos are chosen through `image_picker` without a storage permission.
Re-run this check on the final AAB (`bundletool dump manifest`).
