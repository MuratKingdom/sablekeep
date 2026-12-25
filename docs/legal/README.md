# docs/legal — Sablekeep legal and compliance documents

> **Status: DRAFT — requires review by a lawyer before publication.**
> Drafted 2026-10-05 by reading the code (not marketing material); updated 2026-10-06 after in-app
> reporting (email-based), local blocking, member removal, first-run 18+/terms acceptance and shareable
> invite links shipped. Nothing here is legal advice. Do not publish, enter in Play Console or remove the
> draft banner until a lawyer has reviewed it and every `{{placeholder}}` and **[VERIFY]** marker is
> resolved.
>
> **Note:** the app already links to https://sablekeep.com/terms and https://sablekeep.com/privacy on its
> first-run screen (`apps/mobile/lib/core/links/external_links.dart`). Until those URLs serve the reviewed
> pages, that link is dead (or shows the draft). Publishing them is a release blocker.

## 1. Index

| File | What it is | Languages |
|---|---|---|
| [PRIVACY_POLICY.md](PRIVACY_POLICY.md) | Privacy policy incl. GDPR legal bases and KVKK (Law 6698) aydınlatma metni; appendix for planned Billing / FCM / Cloudflare / optional error reports / server totals | EN, then TR |
| [TERMS_OF_USE.md](TERMS_OF_USE.md) | Terms of use: 18+, acceptable use, reporting/blocking/removal, honesty clause, subscriptions placeholder, liability, Turkish law | EN, then TR |
| [CHILD_SAFETY_STANDARDS.md](CHILD_SAFETY_STANDARDS.md) | Public CSAE standards page required by Google Play for social/communication apps | EN, then TR |
| [DATA_SAFETY_FORM.md](DATA_SAFETY_FORM.md) | Answer sheet for the Play Console Data safety form — TODAY (shipped) vs. LATER (not shipped) | EN (short TR note) |
| `infra/legal-site/` | Public static HTML copies of the three public documents (EN + TR), served at the apex domain | EN, TR |

Convention: one Markdown file per document, English first and Turkish second. **The Markdown files are the
source of truth;** the HTML in `infra/legal-site/` is a hand-maintained copy. Every change to a public
document must update the matching HTML page(s) in the same commit.

## 2. Wording rules (apply to every translation and store text)

- Never write "no trace", "untraceable", "cannot be recorded", "100% secure", "military-grade", "Zero-Trace"
  as a promise (see `docs/PRODUCT_BRIEF.md` §4 and `docs/AUDIT_2026-10-05_GLOBAL_READINESS.md` §5).
- Approved honest line (from `docs/TESLIM_IDDIA_DENETIMI_2026-08-22.md`): no record that the app itself
  keeps remains after a room closes; the physical disk, OS and hosting provider are outside that guarantee.
- Screenshot protection: "on supported devices" — always.
- Reporting: say "the app opens **your** email app with a draft; nothing is sent until you send it" — never
  "report in the app" in a way that suggests the app or our server transmits or stores reports.
- Blocking: "on this device" — always. The server does not know who blocked whom.
- Reason names must match the app exactly: *Spam or scam, Harassment or threats, Illegal content, Child
  safety, Something else* (TR: *Spam veya dolandırıcılık, Taciz veya tehdit, Yasa dışı içerik, Çocuk
  güvenliği, Başka bir sebep*) — `apps/mobile/lib/l10n/app_*.arb`.

## 3. Placeholders to fill

| Placeholder | Used in | Notes |
|---|---|---|
| `{{LEGAL_NAME}}` | all | Developer's full legal name (or company, if one is formed — see BTK question) |
| `{{POSTAL_ADDRESS}}` | all | Must be a real address; for EU DSA trader status it is shown publicly on Play — consider a business address |
| `{{EFFECTIVE_DATE}}` | all | Date of publication |
| `{{CONFIRM_MAILBOX_IS_LIVE}}` / `..._AND_MONITORED` | all | privacy@, childsafety@, abuse@ (hard-coded in the app as the report address) and support@ must exist and be read |
| `{{EMAIL_HOSTING_PROVIDER}}` | Privacy §6, Data safety §4 | Who hosts the sablekeep.com mailboxes (processor). New on 2026-10-06 |
| `{{SUPPORT_EMAIL}}`, `{{SECURITY_CONTACT}}` | Terms | Can be the same mailbox initially. (`{{ABUSE_EMAIL}}` was replaced by abuse@sablekeep.com, which the app uses.) |
| `{{HOSTING_PROVIDER}}`, `{{HOSTING_COUNTRY}}` | Privacy | Unknown from the repo; also confirm a DPA is signed (`{{CONFIRM_DPA_SIGNED}}`) |
| `{{TRANSFER_MECHANISM}}` | Privacy §8 | GDPR Ch. V / KVKK Art. 9 mechanism (adequacy, SCCs, KVKK standard contract + notification) |
| `{{EU_REPRESENTATIVE_OR_"NOT APPOINTED"}}` | Privacy §1 | See open question Art. 27 |
| `{{REPORT_RETENTION_PERIOD}}` | Privacy §4/§7, Data safety | How long report emails stay in the abuse mailbox |
| `{{PRESERVATION_PERIOD}}` | Child Safety §4 | Legal preservation for CSAE evidence |
| `{{EMAIL_RETENTION_PERIOD}}` | Privacy | e.g. 12 months |
| `{{TARGET_RESPONSE_TIME}}` | Child Safety | e.g. 24 h — only promise what a solo developer can keep |
| `{{CHILD_SAFETY_CONTACT_NAME}}` | Child Safety | Also entered in Play Console |
| `{{BILLING_RETENTION}}` | Privacy appendix | Tax/accounting retention for purchase records |
| `{{DIAGNOSTICS_RETENTION_PERIOD}}` | Privacy appendix A4 | Only when the optional error counter ships |
| `{{LIABILITY_CAP_AMOUNT}}`, `{{CITY}}`, `{{CONFIRM}}` (governing law) | Terms §12, §14 | Lawyer |
| `{{WHICH_VERSION_PREVAILS}}` | all | Language clause |
| `{{KVKK_BAŞVURU_YÖNTEMLERİ}}` | Privacy TR §12 | Written/KEP application channels per the KVKK application communiqué |
| ~~`{{PRIVACY_POLICY_URL}}`, `{{TERMS_URL}}`, `{{CHILD_SAFETY_URL}}`~~ | — | Filled 2026-10-06 with the URLs in §4 (EN text → EN URL, TR text → TR URL) |
| `{{DELETION_URL}}` | Data safety | Only if Play requires it |
| `{{LINK_TO_OPEN_SOURCE_NOTICES}}` | Terms §9 | Flutter `showLicensePage` or a web page |

## 4. Where each document is published

| Document | Public URL | Source in repo | Play Console | In the app |
|---|---|---|---|---|
| Privacy Policy | https://sablekeep.com/privacy (EN), https://sablekeep.com/tr/gizlilik (TR) | `infra/legal-site/privacy.html`, `tr/gizlilik.html` | App content → Privacy policy URL; also store listing | First-run screen (shipped, `kPrivacyUrl`); add to Settings/About |
| Terms of Use | https://sablekeep.com/terms, https://sablekeep.com/tr/sartlar | `terms.html`, `tr/sartlar.html` | (no field; optional link in description) | First-run acceptance screen (shipped, `kTermsUrl`, version `kTermsVersion`) |
| Child Safety Standards | https://sablekeep.com/child-safety, https://sablekeep.com/tr/cocuk-guvenligi | `child-safety.html`, `tr/cocuk-guvenligi.html` | App content → Child safety standards: URL + designated contact | Not linked yet — consider linking from the report sheet |
| Index | https://sablekeep.com/ | `index.html` | — | — |
| Data safety answers | (not published as a page) | `DATA_SAFETY_FORM.md` | App content → Data safety | — |
| Deletion explanation | https://sablekeep.com/delete (only if Play requires it) | — | Data safety → data deletion | — |

### Publishing procedure

1. Resolve every `{{…}}` and **[VERIFY]** in the Markdown files with the lawyer's review.
2. Copy the final wording into the HTML pages in `infra/legal-site/` (EN and TR). In the HTML, every
   placeholder is wrapped in `<mark class="ph">…</mark>` and every open check in `<mark class="verify">…</mark>`;
   search for `class="ph"` and `class="verify"` — **both counts must be zero** before going live:
   `grep -rc 'class="ph"\|class="verify"' infra/legal-site`.
3. Remove the draft banner: delete the `<div class="draft-banner">…</div>` block in each page (or, as a
   one-line switch, add `.draft-banner{display:none}` to `legal.css`). Update "Last updated" dates.
4. Deploy (see `docs/DEPLOY_RUNBOOK_SABLEKEEP.md` §3a "Hukuki sayfalar"): DNS for `sablekeep.com` and
   `www.sablekeep.com`, copy `infra/legal-site/` to the server, `caddy reload`.
5. Check: `curl -sI https://sablekeep.com/privacy` → 200, `text/html`; `https://www.sablekeep.com/terms` →
   301 to the apex; the page contains no `class="ph"`.
6. Enter the Privacy Policy URL and Child safety URL + contact in Play Console; fill the Data safety form
   from `DATA_SAFETY_FORM.md` §1–§2.

Pages are public HTML (no login, no PDF-only, no geo-blocking), and the site adds no analytics, cookies or
third-party resources — Privacy Policy §4 "Our websites" says so; keep it true.

## 5. Engineering items these documents depend on

| Item | Status 2026-10-06 | Why it matters for the documents | Reference |
|---|---|---|---|
| In-app report / block / remove-member UI | **Shipped** (email-based report; local block; owner remove) | Terms §5, Child Safety §3, Privacy §7, Data safety note 0.6 | `apps/mobile/lib/features/moderation/`, `lib/core/moderation/` |
| First-run terms acceptance + 18+ statement | **Shipped** (`kTermsVersion '2026-10-05'`) | Terms §1–2. Bump `kTermsVersion` whenever Terms change materially — Terms §1 promises re-acceptance | `apps/mobile/lib/features/onboarding/` |
| Report evidence store (restricted place for CSAE report emails, with retention) | Open | Child Safety §4.3 — decide where preserved reports live (separate restricted mailbox/folder or encrypted archive) | — |
| Operator tool to close a room / revoke invites on a report | **Missing** | Terms §5 and Child Safety §4.1 say we can close a room; today only a manual DB/API operation could do it | `apps/api/src/modules/rooms/` (no admin route) |
| abuse@sablekeep.com mailbox live and monitored | Open | The app hard-codes it (`kAbuseEmail`) | `apps/mobile/lib/core/moderation/report_composer.dart:9` |
| Legal pages live at sablekeep.com | Open | The app already links to them | `infra/legal-site/`, `infra/Caddyfile` |
| Foreground-service types (special use / camera / microphone) | Shipped in manifest | Privacy §4 permission table lists "Foreground service" generically [VERIFY wording with Play's FGS declaration] | `AndroidManifest.xml` |
| `compact-storage.sh` on a schedule | Open | Narrows "deleted data may remain on disk" — keep the wording anyway | AUDIT §3 |
| Production `.env` values ≤ code defaults | Open | All retention figures assume defaults | `apps/api/src/common/config.ts` |
| Production build must not fall back to direct (non-TURN) ICE | Open | Privacy says peers do not learn each other's IPs; the local-pilot fallback with `iceTransportPolicy: all` exists when TURN is missing | `apps/mobile/lib/core/webrtc/call_controller.dart` |
| Merged release manifest has no extra permissions | Open | Privacy §4 permission table | `AndroidManifest.xml` |
| `revoked:member:*` keys outlive the room (≤ 30 days) | Disclosed | Privacy §4 row 9; alternatively shorten or delete on room purge | `apps/api/src/modules/rooms/room.service.ts:349` |
| Reviewer echo room, optional error counter, server totals | Being built | Privacy §3 item 7 and appendix A4/A5; Data safety §5.3 — verify against the final code before publishing | — |

## 6. Open legal questions (for the lawyer — not conclusions)

1. **BTK OTT authorization (Turkey).** Do the 2024–2025 amendments to Electronic Communications Law
   No. 5809 and the implementing regulation require Sablekeep to obtain BTK authorization as an
   over-the-top messaging/communication service? Is there a user-number threshold? Can an individual (not
   an A.Ş./Ltd.) offer the service lawfully, or must a company be formed first? What are the consequences
   (fines, access blocking) if not?
2. **GDPR Art. 27 representative.** Does offering a free app on Google Play in the EU, with no accounts and
   minimal pseudonymous data, count as "offering services" to EU data subjects such that an EU representative
   is required, or does the "occasional / low-risk" exemption in Art. 27(2) apply? Same question for the UK
   representative.
3. **US EAR encryption classification.** Is the app eligible for mass-market treatment (ECCN 5D992.c) and
   does publishing it on Google Play from Turkey trigger any US EAR self-classification/annual reporting
   obligation for the developer? How should Play Console's export-compliance question be answered?
4. **EU Digital Services Act — trader status.** If paid subscriptions are sold, is the developer a
   "trader" who must publish a name, address, email and phone number on Google Play? Can a business address
   or virtual office be used instead of a home address?
5. **KVKK specifics.** Is VERBİS registration required (or is there an exemption for this controller)?
   Which Art. 9 transfer mechanism applies to the hosting country, the email provider and Google, and is
   notification to the KVKK Board required for standard contracts?
6. **CSAM reporting obligations.** Which reporting and preservation obligations apply to an individual
   developer based in Turkey offering a service globally (Turkish law, EU interim rules for interpersonal
   communication services, US 18 U.S.C. § 2258A via NCMEC registration)? How long must reported material be
   preserved? Is keeping report emails (which may describe or quote CSAE) in a mailbox acceptable, and
   under what access controls?
7. **Law No. 5651 / data retention.** Does any Turkish rule require a communication service to keep
   traffic or IP logs (which the current zero-logging design does not keep)?
8. **Consumer law for subscriptions.** Cooling-off/withdrawal rights for digital content bought via Google
   Play in Turkey and the EU; mandatory pre-contract information.
9. **Tax.** Registration and taxation of app income as an individual in Turkey (also: Google's
   withholding/VAT handling) — for an accountant.
10. **Email-based reporting.** Is a `mailto:` draft that the user sends from their own email app an
    adequate "in-app reporting" mechanism under Google Play's UGC policy, and does the reporter's email
    address need a separate notice at the point of reporting (the report sheet already says the email app
    opens with a reviewable draft)?
