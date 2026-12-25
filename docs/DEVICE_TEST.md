# Sablekeep — on-device test plan before Play release (v1.0.0)

> Prepared 2026-10-06 (branch `fix/ship-readiness`). Source: mobile-app-ship skill §3 (20 tests, each
> < 30 s) adapted to Sablekeep, plus Sablekeep-specific cases. Fill the **Result** column with
> `PASS` / `FAIL (#issue)` / `N/A`, the device and the date. A FAIL in a row marked **[blocker]** stops
> the release.
>
> *(TR özet: Yayından önce gerçek cihazlarda koşulacak testler. "Result" sütununu PASS/FAIL + cihaz + tarih
> ile doldurun. [blocker] işaretli satırda FAIL varsa yayına çıkılmaz.)*

## 0. Setup

- **Build:** the signed **release AAB** from the store pipeline, installed via an internal-testing track (or
  `bundletool build-apks --connected-device` + `install-apks`). Not a debug build: FLAG_SECURE, R8 and
  App Links behave differently in debug.
- **Backend:** production stack (`api.`, `gw.`, `turn.`, `blob.`, `join.` on sablekeep.com). The home screen
  must show the **LIVE · <host>** badge, never DEMO or LOCAL PILOT.
- **Devices (minimum):** A = Android 15 (Pixel or Samsung), B = Android 14, C = Android 13, D = Android 11.
  Groups need 3–4 devices (any of the above). At least one Samsung and one Xiaomi/other OEM
  (FLAG_SECURE and background killing differ per OEM — see `capture_guard.dart` device-test note).
- **Accounts/state:** fresh install on each device unless the test says otherwise.
- **Logs:** `adb logcat` running on one device for the whole session; afterwards grep for invite codes
  (`tg_`), JWTs, message text — none may appear (SafeLog policy).
- **Recording:** FLAG_SECURE blacks out in-room screens, so film results with a second camera when evidence
  is needed.

## 1. Core 20 (skill §3, adapted)

| ID | Test | Steps | Expected (pass criteria) | Result |
|---|---|---|---|---|
| C01 | Airplane mode at launch | Airplane on → cold-start app → tap **Create a private room** → **Create room**. | Clear "No connection. Check your internet and try again." with **Try again**; no infinite spinner; nothing claims the room was created. Airplane off → Try again works. | |
| C02 | Cold start time | Force-stop → launch, 3 times, on device D (oldest). | First interactive frame < 2 s on A/B, < 3 s on D. No white flash before the first screen. | |
| C03 | Dark mode | System dark mode on → cold start → go through onboarding, home, create, lobby, chat. | App uses its single light theme consistently: no dark launch screen flashing into light UI (check `values-night` launch theme), no unreadable text, no half-dark screens. | |
| C04 | Largest font (200%) | Settings → Display → Font size max + Display size max → onboarding, home, create, join, lobby, chat, report sheet, leave dialogs, wipe summary. | No RenderFlex overflow stripes, no clipped buttons, all buttons reachable by scrolling; invite code fully visible or wraps. | |
| C05 | Tap everything | On each screen tap every button, chip, link, icon. | No dead button; every tap gives visible feedback (ripple/pressed state); links open (Terms/Privacy) or show "Couldn't open the page…". | |
| C06 | Fresh install, first screen | Uninstall → install → open. | Onboarding page 1 explains the product; "Agree and continue" disabled until the 18+ box is ticked; home screen tells a newcomer what to do (Create / Join). | |
| C07 | Back on every screen **[blocker]** | Press system back (and gesture back) on: onboarding 1–3, home, create, join, lobby (owner and guest), waiting for approval, chat, safety number, report sheet, call screen, wipe summary. | Never exits the app unexpectedly. In a room, back opens the matching leave dialog (owner: "Close the room and leave?", guest: "Leave the room?", waiting: "Stop waiting?"). Sheets/dialogs close first. | |
| C08 | Rotation | Rotate on home, create, chat (keyboard open), call. | Either works fully (state kept, no reset of the room/session) or is locked. Never half-broken. Note: orientation lock is still open in SHIP_PROGRESS 4.13 — record actual behaviour. | |
| C09 | Destructive actions confirm | Owner: **Close room**; guest: **Leave**; owner: **Remove from room**; **Block**; **Start with a new identity**. | Each asks first, says what happens and that it can't be undone where true. No undo exists, so the confirmation text must be explicit. | |
| C10 | Cut internet while sending | In a 2-device chat, turn on airplane on A → send a message → wait 10 s → airplane off. | Message is not shown as delivered to B if it wasn't; connection-lost state is explained ("Connection lost… start a new session" or equivalent); no silent loss presented as success. Message status/resend is SHIP_PROGRESS 2.5 (in progress on this branch: "Sending…" → "Delivered" / "Not delivered · Tap to retry"; "Delivered" must never be shown for a message B didn't get, and nothing may say "read"). Record actual behaviour. | |
| C11 | Read every error | Trigger: wrong code (`tg_wrong`), code without `tg_`, empty code, full room, closed room, rate limit (6 fast wrong joins), server down (block `api.` via hosts/VPN). | Each message says what happened and what to do; no raw exception text, no "expired" for invite codes (tokens don't expire). | |
| C12 | Permission rationale | First voice call, first video call, first room (notification permission on Android 13+). | System prompt appears at the moment of use, not at launch. The user understands why (call context). Missing in-app rationale/"Open settings" is SHIP_PROGRESS 2.6 — record. | |
| C13 | Data deletion (no account) | Close a room → check wipe summary. Then **Start with a new identity** from the identity error screen (if reachable) or uninstall. | Wipe summary lists messages/keys/view-once photos and the honesty note. No account exists, so no account-deletion flow is required; Data safety form says so. | |
| C14 | No paywall / no dead premium UI | Look for any "Premium", "Upgrade", price or locked feature. | None in v1.0.0. | |
| C15 | Battery / heat with a room open | Unplug, battery saver on, room open in background 10 min with the persistent notification. | Phone not noticeably warm; battery drop plausible (< 3 % in 10 min idle); session still connected or shows a clear reconnect/ended state when reopened. | |
| C16 | Storage footprint | Settings → Apps → Sablekeep → Storage after 3 rooms with view-once photos. | Cache not growing per room; decrypted view-once images not left in cache after the room closes. | |
| C17 | Phone language | Device language TR → app in Turkish; EN → English; DE/ES/FR → English fallback. Check dates/times. | Every string translated (no English leftovers in TR); 24-hour times in TR. | |
| C18 | Stranger test | Give phone A to someone who has never seen the app: "Start a private conversation with this other phone." | They create, share and approve without help within 2 minutes; note every hesitation. | |
| C19 | Uninstall → full flow again | Uninstall both → reinstall → onboarding → create → join → chat → call → leave. | Works from zero; no leftover state from the previous install (allowBackup=false). | |
| C20 | Keyboard never covers input | Chat composer, join code field, create room member count, report note. | Field stays visible above the keyboard; send button reachable. | |

## 2. Sablekeep-specific

| ID | Test | Steps | Expected (pass criteria) | Result |
|---|---|---|---|---|
| S01 | OS kills the app while in a room **[blocker]** | Room open on A and B. On A: `adb shell am kill com.foxroot.sablekeep` is not enough while foregrounded, so: put A in background, then `adb shell am force-stop` **or** Developer options → "Don't keep activities" + background-process limit 0, then reopen A. | Persistent notification disappears with the process (START_NOT_STICKY, no zombie service). Reopening A shows a clear state (home or "Connection lost…"), never a frozen room. B sees A as offline / left within a reasonable time. | |
| S02 | OS kills the app during a call | Active voice call A↔B; kill A as in S01. | B's call ends or shows the peer gone within ~30 s; B's mic/camera indicators turn off when B hangs up; A after reopening has no orphan call or hot mic. | |
| S03 | Mic permission denied | First voice call on A → **Don't allow**. | Call doesn't start with a dead mic silently; user sees a clear message; chat keeps working; app doesn't crash. | |
| S04 | Camera permission denied | First video call → deny camera (allow mic). | Either falls back to audio with a clear note or explains that the camera is needed; no crash, no black-tile-forever. | |
| S05 | Notifications denied (Android 13+) | First room → deny POST_NOTIFICATIONS. Background the app; B sends a message and calls. | App still works in foreground. FGS still runs (notification hidden from the shade but listed in the task manager). No crash. Record that background alerts are not shown. | |
| S06 | "Don't ask again" | Deny mic twice (Android 11+ treats as permanent), then start a call. | No infinite permission loop; user is told to enable it in Settings (ideally with an "Open settings" action — SHIP_PROGRESS 2.6). | |
| S07 | Network switch mid-chat | Chat A↔B on Wi-Fi; on A turn Wi-Fi off (falls to mobile data), send messages both ways; back to Wi-Fi. | Session reconnects or shows a clear state; no duplicate/garbled messages; no infinite "Connecting". | |
| S08 | Network switch mid-call | Voice then video call; switch A between Wi-Fi and mobile data. | Call recovers (ICE restart) within ~10 s, or ends with "Couldn't connect the call"/"Call ended" — never a silent dead call with the timer still running. | |
| S09 | Airplane mode on create / join / leave | (a) airplane → Create; (b) airplane → Join with a valid code; (c) in a room → airplane → Leave (owner and guest). | (a)(b) clear offline error + retry. (c) guest sees `leaveOfflineGuest`, owner sees `leaveOfflineOwner`, both return home; persistent notification removed. | |
| S10 | App Links **[blocker]** | On a phone with the app installed, open `https://join.sablekeep.com/#t=<code>` from WhatsApp, SMS, Gmail and Chrome. Also `adb shell pm get-app-links com.foxroot.sablekeep`. | Opens **directly in Sablekeep** (no browser chooser), lands in the join flow with the code filled, code not logged. `pm get-app-links` shows `join.sablekeep.com: verified`. Requires `/.well-known/assetlinks.json` on join. with the **Play App Signing** SHA-256 (not the upload key). | |
| S11 | Invite link without the app | Same link on a phone without Sablekeep. | Join page shows the code, "Open in Sablekeep", "Get Sablekeep on Google Play", Copy code works; page sends nothing to the server (code is in the URL fragment). | |
| S12 | QR invite | Owner lobby QR → scan with B's system camera. | Opens the same https link → app (S10) or join page (S11). | |
| S13 | Share sheet | Lobby → **Share invite** → WhatsApp, Gmail, Messages, "Copy". On a device with no share target, check clipboard fallback. | Message = "Join my private room on Sablekeep:" + link + code (TR text on a TR phone); "Invite code copied" when falling back. | |
| S14 | Two-device E2E flow **[blocker]** | A creates (2 people, disappearing 1 min) → shares → B joins → A compares fingerprint and approves → both compare safety number and mark verified → text both ways → A sends view-once photo with GPS EXIF → B opens it once → wait 1 min → A closes room. | Every step works; photo opens once only (second open refused), EXIF/GPS absent (check by sending a photo with known GPS and confirming nothing in the received bytes if test tooling allows); disappearing messages vanish on both after ~1 min; both see the wipe summary; notification gone on both. | |
| S15 | Group of 3–4 + group call | A creates a room for 5; B, C, D join and are approved; group text; voice call with 4, then video call with 4; then E joins the room and tries to join the video call. | Everyone receives every message; voice works with 4 (limit 6); video with 4 (limit 4); the 5th video joiner gets "Call is full — the 4-person limit has been reached"; leaving one participant doesn't drop the others. | |
| S16 | Background message + persistent notification | Room open on A → A presses Home → B sends a message → B calls. | "Secure session open" notification present on A while the room is open; local "You have a new message" and "Incoming voice call" alerts appear without content/sender; tapping returns to the room. After A leaves, the persistent notification is gone within 1 s. | |
| S17 | Call continues in background (FGS media types) | Voice call A↔B → A goes Home and locks the screen for 30 s; repeat with video. | B keeps hearing A (mic type) and seeing A's video (camera type) for the whole time; Android's mic/camera privacy indicators on A match. Required for the Play FGS declaration video (`PLAY_DECLARATIONS.md`). | |
| S18 | FLAG_SECURE | Try a screenshot and a screen recording in lobby, chat, safety number, view-once viewer, call. Check the recents/app-switcher thumbnail. | Screenshot blocked or black; recording black or refused; recents thumbnail hidden. Record OEM differences (e.g. audio still recorded). Home/create/join screens are not protected — expected. | |
| S19 | Review echo room (REVIEW_MODE) | Server with `REVIEW_MODE=true` + review bot. Fresh install on one phone → follow `REVIEW_NOTES.md` Part 1 exactly. Then switch REVIEW_MODE off and retry the code. | Approved within seconds; welcome message (EN + TR); "Echo: …" replies; Report opens an email draft; Block hides messages; Leave works; rejoin after ~1 min works. With REVIEW_MODE off the code returns the normal invalid-code error. | |
| S20 | Large font + TalkBack spot checks | Font 200% (C04) **and** TalkBack on: onboarding (checkbox + Agree), home buttons, join field + paste, lobby code + Copy + Share, chat composer + send + attach, long-press message (report/block via "double tap and hold"), call controls (mute, speaker, camera, hang up), leave dialog. | Every control has a meaningful label (no "button" / unlabeled icon); order is logical; long-press hint is read ("report or block the sender"); call buttons announce state (Mute/Unmute). | |
| S21 | Android version matrix | Run C01, C07, S10, S14, S16, S17, S18 on Android 11, 13, 14 and 15. | All pass on every version. Pay attention to: 11 (FGS without type), 13 (notification permission), 14 (FGS type enforcement, `specialUse`), 15 (edge-to-edge insets, FGS limits). | |
| S22 | R8 / release build smoke **[blocker]** | On the exact AAB uploaded to Play: create/join, text, view-once photo, voice + video call, safety number, secure-storage restart (kill app → reopen: identity still loads, no "security key couldn't be loaded"), share sheet, App Links, report email draft, local notifications. | All work. Note: as of 2026-10-06 `android/app/build.gradle.kts` has `isMinifyEnabled = false` / `isShrinkResources = false` (R8 shrinking off; SHIP_PROGRESS 3.11 pending). If R8 is turned on, this row must be re-run in full — WebRTC, flutter_secure_storage and the notifications plugin are the usual keep-rule casualties. | |
| S23 | Logs contain no secrets | After all tests: `adb logcat -d \| grep -iE "tg_[A-Za-z0-9]\|eyJ\|BEGIN\|<a test message text>"`. | No invite codes, JWTs, keys or message text. | |
| S24 | Owner leaves vs last person leaves | (a) Owner closes with 2 guests inside; (b) in another room the guest leaves, then the owner leaves. | (a) everyone gets "Room closed" + wipe summary; (b) guest leave keeps the room open for the owner; owner leaving closes it. Listing text "when the owner closes the room or the last person leaves" holds. | |

## 3. Sign-off

| Device | Android | OEM | Tester | Date | All blockers pass? |
|---|---|---|---|---|---|
| A | 15 | | | | |
| B | 14 | | | | |
| C | 13 | | | | |
| D | 11 | | | | |
