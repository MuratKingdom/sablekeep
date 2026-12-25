# Sablekeep — Play store screenshots, feature graphic and icon

> Prepared 2026-10-06 for v1.0.0. Mobile-app-ship skill §5: framed, large caption, one benefit per
> screenshot, captions sell the outcome, strongest first (the first three decide), nothing that isn't in the app.

## 0. Why we can't just screenshot the phone

Every in-room screen (lobby, waiting, chat, safety number, view-once viewer, call) is wrapped in
`SecureScreen` → Android `FLAG_SECURE` (`apps/mobile/lib/core/security/capture_guard.dart`). Device
screenshots and screen recordings of those screens come out **black** (Samsung refuses to record at all).
That is the product working, not a bug.

So the store screens are **rendered by the existing Flutter harness**
`apps/mobile/test/zz_design_snapshot_test.dart` (tag `screenshot`), which pumps the real widgets with the
real ARB strings and writes PNGs, and are then framed (device frame + caption) in a design tool.

```bash
cd apps/mobile
DESIGN_SNAPSHOT_DIR=../../build/store_raw flutter test --tags screenshot test/zz_design_snapshot_test.dart
```

### Harness changes needed before the store run (apps/mobile — not done here)

1. **Resolution.** `_shot` captures with `boundary.toImage(pixelRatio: 1.0)` while the view is
   1080×2340 physical at DPR 2.6, so the PNG is only ~415×900. Use
   `pixelRatio: tester.view.devicePixelRatio` (→ 1080×2340) for store output.
2. **Theme.** `_shot` wraps non-app widgets in a plain `ThemeData()`. Compare one harness PNG with the same
   screen on a device (filmed or with a debug build); if any colour/typography differs, render store shots
   with the app's real theme.
3. **New shots** listed in §2 (`S-xx` names). Keep them in the same test so one command produces everything.
4. Fixture text must be **realistic but fictional** (no real names, firms, addresses, prices that look like
   real deals). Re-use the existing contract/clause dialogue.

### Play format rules for the final images

- 2–8 phone screenshots; PNG or JPEG, no alpha needed; each side 320–3840 px; **aspect ratio no more than
  2:1**. The raw harness frame (1080×2340, 2.17:1) is too tall on its own, so place it on a
  **1080×1920 (9:16) canvas** with the caption above the scaled-down device. 1080×1920 also meets the
  ≥1080 px requirement for promotional placements.
- Caption: 2 lines max, ≥ 64 px type on the 1080-wide canvas, brand oxblood `#8C1420` or ink `#1A1714` on
  paper `#FAF9F7` (same tokens as `infra/join-page/join.css`).
- Produce **EN** and **TR** sets. DE/ES/FR listings use the **EN** set (the app UI is English there) with
  translated captions only if a translator is available; otherwise EN captions are acceptable.
- No fake UI: the device frame shows exactly the harness PNG; captions may not claim anything the listing
  text doesn't.

## 1. The eight screenshots (strongest first)

| # | Benefit | Caption EN | Caption TR | Screen / state |
|---|---|---|---|---|
| 1 | Private conversation the server can't read | **Talk privately.** The server can't read a word. | **Rahatça konuşun.** Sunucu tek kelime okuyamaz. | Chat, verified, 3 messages, green "Verified" chip, banner "End-to-end encryption on • screenshot protection on supported devices", voice/video buttons visible |
| 2 | You control who gets in | **Only people you approve get in.** | **Yalnızca onayladığınız kişiler girer.** | Owner lobby with invite code, QR and **Share invite**, plus the "Wants to join" approval card with key fingerprint |
| 3 | No sign-up | **No account. No phone number. No email.** | **Hesap yok. Numara yok. E-posta yok.** | Onboarding page 1 (the three bullets) |
| 4 | Photos that don't linger | **Photos that open once.** Location data removed. | **Bir kez açılan fotoğraflar.** Konum bilgisi silinir. | Chat with a received view-once photo bubble ("view once" meta) or the view-once viewer with "1 LEFT" |
| 5 | Encrypted calls | **Encrypted voice and video calls.** | **Şifreli sesli ve görüntülü arama.** | Voice call screen, "Connected", 1:1 or 3-person mesh; the honesty banner ("The other person can record this call") stays visible — do not crop it |
| 6 | Verify nobody is in the middle | **Check that no one is listening in.** | **Araya kimsenin girmediğini doğrulayın.** | Safety number screen |
| 7 | Room ends cleanly | **When the room closes, its data is deleted.** | **Oda kapanınca verileri silinir.** | Wipe summary ("Room closed", cleanup rows) |
| 8 | Honesty as a feature | **Clear about what it can't do.** | **Neyi yapamadığını açıkça söyler.** | Onboarding page 2 "What it protects, and what it can't" |

Optional 9th (if Play later allows / for the website): Create room — "2 to 100 people. Messages can disappear."
/ "2 ile 100 kişi. Mesajlar kaybolabilir." → `02_create_room` / `15_create_room_tr`.

Captions avoid "secure", "untraceable", "no trace", "screenshot-proof". #1's "can't read a word" refers to
the relay server only, which is what the code guarantees (E2EE, `SECURITY_MODEL.md`).

## 2. Harness mapping

| # | EN harness shot | TR harness shot | Status |
|---|---|---|---|
| 1 | `05_chat` | `14_chat_verified_tr` | EN exists but has **no call buttons** (no `onVoiceCall`/`onVideoCall`) → **new `S-01_chat_en`**: same as `05_chat` plus `onVoiceCall: () {}, onVideoCall: () {}`, so EN and TR match. TR exists. |
| 2 | `11_lobby_owner_share` | `10_lobby_owner_tr` | Neither passes `shareQr`, so **no QR is drawn**, and neither shows the approval card. **New `S-02_lobby_qr_approval_en` / `_tr`**: `WaitingLobby(isOwner: true, shareToken: …, shareQr: 'https://join.sablekeep.com/#t=tg_7Hq2-Kd9x-PL4m-Zr8a', onShare: …)` with a `CandidateApprovalCard` (fictional fingerprint) shown as in the real flow. If the card can't be composed in the same frame, use two separate frames side by side on the canvas. |
| 3 | `20_onboarding_1` | — | **New `S-03_onboarding_1_tr`** (`ob()` with `locale: Locale('tr')`). |
| 4 | — | — | **New `S-04_view_once_en` / `_tr`**: chat with an incoming view-once bubble, or `ViewOnceMediaViewer` with a harmless placeholder image (e.g. a blurred floor plan), "1 LEFT" visible. `features/media/view_once_media_visual_screen.dart` may already be a usable fixture. |
| 5 | — | — | **New `S-05_call_en` / `_tr`**: `CallScreen` with a fake `CallController` in `active` state, audio call (video tiles can't render in a widget test), 1:1 or 3 peers, `CallHonestyBanner` visible. |
| 6 | `07_safety_number` | `18_safety_number_tr` | Exists. |
| 7 | `08_wipe_summary` | `16_wipe_summary_tr` | Exists. |
| 8 | `21_onboarding_2` | `24_onboarding_2_tr` | Exists. |

New harness shots needed: **S-01 (EN), S-02 (EN+TR), S-03 (TR), S-04 (EN+TR), S-05 (EN+TR)** = 8 PNGs,
plus the pixel-ratio fix. Everything else is already produced by the harness.

## 3. Feature graphic (1024 × 500) brief

- **Format:** 1024×500 px, JPEG or 24-bit PNG, **no transparency**. Play may crop it or overlay a play
  button/video in some placements → keep all text inside the central ~800×350 safe area.
- **Background:** paper `#FAF9F7`, a solid oxblood `#8C1420` band on the left third (or the reverse).
- **Content:** the shield mark from `join.css`/the launcher icon on the oxblood side; wordmark "Sablekeep"
  in ink `#1A1714`; one line: **"Private rooms for sensitive conversations"** (TR asset: **"Hassas
  görüşmeler için özel odalar"** — same wording as `onboardingIntroTitle`).
- Optional: a slice of screenshot #1 (chat) tilted in a phone frame on the right, cropped so no message text
  is legible at small size.
- **Don't:** "Free", "#1", "best", rankings, prices, award badges, "100% secure", "no trace", padlock clip-art
  overload, Google Play logos.
- Produce one EN and one TR file; DE/ES/FR use EN.

## 4. Icon check

- Launcher: adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml`, oxblood background + paper "S" keep mark,
  legacy PNGs up to xxxhdpi 192 px). It reads clearly at small size: one mark, high contrast, no text. ✅
- **Play store icon:** separate 512×512, 32-bit PNG, full square (Play applies the mask; no pre-rounded
  corners, no drop shadow). Not found in the repo → export from the icon source at 512×512.
- No **monochrome** layer, so on Android 13+ "themed icons" the app keeps its colours. Optional polish: add
  `<monochrome>` to the adaptive icon later.
- The XML comment in `ic_launcher.xml` still says "TokenGate … Gate+Token"; cosmetic, fix when the mobile
  code is next touched.
- The persistent notification uses the system lock icon (`android.R.drawable.ic_lock_lock`), not the app
  mark. Acceptable for v1.0.0; a white-on-transparent "S" small icon would make it recognisable in the shade.
