# apps/web — Sablekeep one-page site (sablekeep.com)

Static product page: hero, how it works, what it protects / what it can't, who it's for, FAQ, links to the
legal pages and the Play listing. English at `/`, Turkish at `/tr/`.

```
apps/web/
├── index.html      EN
├── tr/index.html   TR
└── styles.css      shared; same tokens as infra/join-page/join.css and infra/legal-site/legal.css
```

## Rules this page follows (keep them)

- **No JavaScript, no inline `style`/`<script>`, no web fonts, no images other than inline SVG, no cookies,
  no analytics, no third-party requests.** It works under the apex CSP already set in `infra/Caddyfile`
  (`default-src 'none'; style-src 'self'; img-src 'self'; …`, no `script-src`).
- **Copy mirrors the app.** The "What it protects / what it can't" block is the onboarding limits page
  (`onboardingLimits*` in `apps/mobile/lib/l10n/app_en.arb` / `app_tr.arb`). If the app wording changes,
  change it here too. Honesty line: never "no trace", "untraceable", "anonymous", "screenshot-proof",
  "100% secure", "military-grade"; screenshot protection is always "on supported devices".
- **FAQ is written to be quoted.** Each answer repeats the product name and the question's subject in its
  first sentence and stands alone, so a search snippet or an AI assistant can lift one paragraph without
  losing meaning. Questions use plain `<h3>` + `<p>` and schema.org `FAQPage` **microdata** (attributes,
  not a JSON-LD `<script>`, so nothing conflicts with the CSP).
- Links to legal pages and the Play listing are absolute (`https://sablekeep.com/privacy`, …), so the page
  works whether it is served on the apex or elsewhere. Stylesheet paths are relative (`styles.css`,
  `../styles.css`), so the folder can be opened from disk for review.
- **Facts to re-check at every release:** Android 7.0+ (Flutter's default `minSdk 24`), room size 2–100
  (`ROOM_MAX_MEMBERS` in `apps/api`), calls 6 voice / 4 video (`CallLimitsMobile`), disappearing-message
  options 30 s / 1 min / 5 min (`create_room_screen.dart`), "free, no ads". If Premium ships, update the
  "Is Sablekeep free?" answer and the CTA line in both languages.

## Deployment — recommendation: serve it on the apex, next to the legal pages

**Recommended: same apex (`sablekeep.com`), same Caddy site, separate source folder.**

Why:
- The Play listing's website field, the app (`onboardingLinkFailed` tells users to visit sablekeep.com)
  and the legal pages already point at the apex. A visitor who types `sablekeep.com` today lands on the
  legal index (`infra/legal-site/index.html`); the product page is what they expect there.
- One domain = one TLS certificate, one set of security headers, one place for search engines to rank. A
  separate host (another subdomain or a static host such as GitHub Pages/Netlify) would split ranking
  signals and need its own headers/CSP; `www.` already 308-redirects to the apex.
- No build step and no runtime: three files.

How (to be done in `infra/` by whoever owns it — not changed here):

1. Mount the folder read-only in `infra/docker-compose.prod.yml` next to the legal site:
   `- ../apps/web:/srv/web:ro`
2. In the apex block of `infra/Caddyfile`, serve the product page for `/`, `/tr/` and `/styles.css`
   from `/srv/web` and everything else from `/srv/legal` (unchanged), for example:
   ```caddy
   @web path / /index.html /styles.css /tr/ /tr/index.html
   handle @web {
       root * /srv/web
       try_files {path} {path}/index.html
       file_server
   }
   handle {
       root * /srv/legal
       try_files {path} {path}.html {path}/index.html
       file_server
   }
   ```
   Keep the existing headers, the `/tr` → `/tr/` redirect and the 404 handling.
3. The legal hub that is now `infra/legal-site/index.html` (and `tr/index.html`) becomes unreachable at `/`.
   Rename it to `legal.html` / `tr/hukuk.html` so it lives at `/legal` and `/tr/hukuk`. Nothing in the app
   links to the legal index itself (the app links `/terms` and `/privacy` directly).
4. Smoke test after deploy: `/`, `/tr/`, `/styles.css` (200, `text/css`), `/privacy`, `/terms`,
   `/child-safety`, `/tr/gizlilik` still 200; no CSP violations in the browser console; the apex stays
   indexable (no `X-Robots-Tag: noindex`, as configured today).
5. Add `https://sablekeep.com/` and `/tr/` in Google Search Console after launch.

**Alternative (not recommended):** copy the three files into `infra/legal-site/` at deploy time,
overwriting its `index.html`. Simpler Caddy config, but two sources of truth for the same URLs and a deploy
step that silently overwrites a file.

## Local preview

```bash
cd apps/web && python -m http.server 8799   # open http://127.0.0.1:8799/ and /tr/
```

Checked 2026-10-06 at 375 px and desktop width: no horizontal scroll, both languages render.

## Not here

- **Web client: none.** If one is ever built: a browser cannot block screenshots (there is no `FLAG_SECURE`
  equivalent), so its UI must say "this platform has no capture protection".
- Invite landing page: `infra/join-page` (`join.sablekeep.com`, `noindex`).
