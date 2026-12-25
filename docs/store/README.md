# Sablekeep — Play store listing kit (v1.0.0)

> Prepared 2026-10-06. Package `com.foxroot.sablekeep`. Declarations and App content answers are in
> [../PLAY_DECLARATIONS.md](../PLAY_DECLARATIONS.md); on-device checks in [../DEVICE_TEST.md](../DEVICE_TEST.md).

| File | What |
|---|---|
| [listing-en.md](listing-en.md) | Default listing (en-US): title, short, full, release notes, keyword ideas + the "no keyword field" rule |
| [listing-tr.md](listing-tr.md) | Turkish (tr-TR) |
| [listing-de.md](listing-de.md) | German (de-DE) — says the app UI is English/Turkish |
| [listing-es.md](listing-es.md) | Spanish (es-ES; can be copied to es-419) — same note |
| [listing-fr.md](listing-fr.md) | French (fr-FR) — same note |
| [SCREENSHOTS.md](SCREENSHOTS.md) | 8-screenshot plan, captions EN/TR, harness mapping, feature graphic brief, icon check |

## Character counts (measured 2026-10-06 with Python `len()` on the text inside each block)

| Lang | Title (≤30) | Short (≤80) | Full (≤4000) | Release notes (≤500) |
|---|---|---|---|---|
| EN | 29 | 80 | 3371 | 316 |
| TR | 29 | 75 | 3476 | 337 |
| DE | 28 | 78 | 3888 | 363 |
| ES | 23 | 77 | 3798 | 390 |
| FR | 30 | 79 | 3974 | 387 |

EN short and FR title sit exactly at the limit: any edit there must remove as many characters as it adds.
Re-count after every edit (Play Console also shows a live counter).

## Honesty line (applies to every language, screenshot caption and reply to reviews)

Never write: "no trace", "leaves no trace", "Zero-Trace", "untraceable", "anonymous", "can't be recorded",
"screenshot-proof", "100% secure/private", "military-grade", "unhackable".
Always qualify: "screenshot protection **on supported devices**"; data deletion = "the data **the app
controls**"; calls "can be recorded by the other person".

Also not in the listing: Premium / paid features (not built), push notifications (none), iOS (not built),
"free forever". Play shows "Free" automatically; don't add a promise on top.

## Other listing fields

- **App name in Play Console:** use the title above per language.
- **Category:** Communication. **Tags:** pick the closest to "Messaging" / "Privacy" offered in the console.
- **Contact email:** a monitored address (e.g. support@sablekeep.com — create it first; privacy@ and
  abuse@ are already referenced in the legal pages). **Website:** `https://sablekeep.com` (see
  [../../apps/web/README.md](../../apps/web/README.md)). **Privacy policy:** `https://sablekeep.com/privacy`.
- **Translations:** add TR, DE, ES, FR as "Add your own translation" — never Google's machine translation
  for this app (the honesty qualifiers get lost).
- **DE/ES/FR proofreading:** the texts were written carefully but not by native speakers. Ask one native
  speaker per language to check them, specifically the "WHAT IT CAN'T DO" section.
- **Store listing experiments:** after ~2 weeks of traffic, A/B test the EN short description, e.g.
  "Temporary encrypted rooms. No phone number. You approve everyone who joins." (75).
