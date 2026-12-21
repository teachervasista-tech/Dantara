# Dantara

Run your dental clinic, grow your practice.

Revenue-operating system for Indian dental clinics. It turns a diagnosis into an accepted, paid and completed treatment plan.

The approved build plan is in the project's planning notes. This repo covers the **Core MVP**: Flutter clinic app (Android + Web), a patient web page reached through WhatsApp links, and a Supabase backend (Mumbai region).

## Documentation

| Document | For |
|---|---|
| [Architecture](docs/architecture.md) | The parts, where they run, and the main decisions |
| [System design](docs/system-design.md) | Data model, rules and workflows |
| [Security and data protection](docs/security.md) | Access control, encryption, audit, patient privacy |
| [Setup and configuration](docs/setup.md) | Installing a new system, step by step |

## Layout

| Path | What |
|---|---|
| `packages/core` | Pure-Dart domain rules: visit note signing, BP checks, prescription safety warnings, attachment validation, FDI tooth parsing, clinic hours with morning/evening sessions, free slots, chair conflicts, soonest free chair for walk-ins, chair utilisation, recall buckets, money in paise, GST (exempt/taxable, CGST+SGST vs IGST, tax-inclusive), GSTIN check digit, FY invoice numbers, FDI teeth, treatment plans with phases/options/discounts, plan versions and patient decisions (accepted / accepted in part / declined), invoices from completed plan items (plan discount shared so visit-by-visit bills add up to the accepted total), Bill of Supply vs Tax Invoice, amount in words (lakh/crore), GST state codes, appointment state machine, recalls, ledger, part payments / refunds / credit notes with invoice balances, daily cash-up with variance, WhatsApp templates and placeholders, reminder timing, consent checks before messaging, the patient-link page model, reports (appointments and no-shows, chair utilisation, revenue by procedure, collections, plan acceptance, outstanding by age, recall conversion, CSV export) and readable audit-log entries |
| `packages/ui` | Theme, adaptive breakpoints, FDI odontogram widget (adult/primary/mixed, surface tap hit-testing); `package:dantara_ui/pdf.dart` with the invoice and prescription PDFs and their fonts, shared by the clinic and the patient pages |
| `apps/clinic` | Staff app: Today dashboard and walk-ins, patients and registration with consent, charting, treatment plan estimate, schedule (day grid by chair or dentist with tap-to-book and drag-to-reschedule, week overview, waitlist, recall queue), procedure catalogue editor (with after-care text for patients), after-care link on WhatsApp for completed visits, visit notes (draft → signed → addenda) with plan items ticked off into the chart, prescriptions with allergy/blood-thinner warnings and A5 PDF printing, photo/X-ray/scan files tagged to teeth with before/after compare, treatment plan builder (visits, alternative options, item and plan discounts), patient-facing presentation with option choice, per-item decline, consent and on-screen signature, plan estimate and signed-plan PDFs, billing (invoice from completed treatment plus catalogue items, GST split, A4 invoice PDF), patient Billing tab with what is due, counter payments (cash/UPI/card/bank, part or advance) with A5 receipts, Razorpay payment links shown as a QR at the desk or sent on WhatsApp, refunds, credit notes, end-of-day cash-up, "Send on WhatsApp" for plans and recalls, WhatsApp template settings with a message log, invoice series and GSTIN settings, staff and roles (invite by email, change roles, switch people off), chairs (add, rename, retire) and opening hours (sessions, slot length, closed days), reports with period presets and CSV copy, an owner-only audit log viewer, and offline working for the front desk (today's appointments, patients and visit notes cached on the device; status changes, draft edits and addenda queued and sent on reconnect, with a banner showing what is waiting). PDFs embed Noto Sans (+ Devanagari fallback) for ₹ and Hindi names. Other screens show the week they are planned for. |
| `apps/patient_web` | `/p/<token>` patient pages in English, Telugu and Hindi (they open in the patient's language), no login: confirm, cancel or ask to move an appointment; view a treatment plan after a one-time WhatsApp code, pick options, untick items, agree to the consent and type a name to approve (or decline); see bills and pay what is due on Razorpay; after a one-time code, read after-care instructions for recent visits and download prescriptions and bills as PDFs (made in the browser). Runs on demo data without a backend (`/p/demo-appointment`, `/p/demo-plan` and `/p/demo-documents` with code 123456, `/p/demo-payment`). |
| `supabase/functions` | Edge Functions (Deno): `payment-link` (staff create or cancel Razorpay links), `payment-webhook` (Razorpay paid/expired → payment captured or failed, receipt queued), `whatsapp-send` (drains the message queue, WhatsApp and SMS through MSG91: re-checks consent, creates patient links, fills templates, retries 3 times; numbers WhatsApp cannot reach fail at once so the SMS goes sooner), `whatsapp-webhook` (delivery statuses, STOP → opt-out, "1" → confirm the next visit), `patient-link` (the API behind `/p/<token>`). Shared pure modules in `_shared/` are tested with Node. |
| `supabase/` | Migrations (schema, RLS by org and role, append-only audit log, chair double-booking guard, atomic invoice numbering, default catalogue, recalls opened on completion, appointment status transitions enforced, signed notes locked, immutable prescriptions and addenda, supersede-only findings, org-scoped file paths, `present_plan` / `record_plan_decision` RPCs, plans locked once decided, invoices only for completed treatment and each item billed once, per-line GST re-checked, GSTIN required for taxable lines, issued invoices immutable, counter payments capped at what is due, only the gateway marks a link paid, refunds capped and immutable, credit-note series, cash-up close that links the day's payments, a message queue with consent and STOP checks, booking confirmations, reminders 24 h and 2 h before, weekly recalls, one-time codes and patient-link actions as service-only RPCs, functions closed to anonymous callers, staff unable to read link tokens, older links revoked when a new one is sent, a balances view for reports, staff invitations accepted on first sign-in, a clinic always keeps an active owner, nobody changes their own role or switches themselves off, chairs with bookings ahead cannot be retired, opening hours checked) and pgTAP tests. `seed.sql` loads made-up pilot data for local work. |

## Run

```sh
# Demo mode: in-memory sample data, no backend needed
cd apps/clinic
flutter run -d chrome

# Against Supabase
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR-PUBLISHABLE-KEY

# Patient pages (demo data without the defines)
cd apps/patient_web
flutter run -d chrome --web-port 8080   # then open http://localhost:8080/p/demo-plan
```

The patient web build uses path URLs (`/p/<token>`), so the host must serve `index.html` for every path.

### Local backend with pilot data

```sh
supabase start          # applies migrations, then seed.sql
supabase db reset       # start again from scratch
```

Sign in as `owner@dantara.test`, `dentist@dantara.test` or `desk@dantara.test` with the password `dantara-demo`. `assistant@dantara.test` has a waiting invitation: create that account on the sign-in screen and open the confirmation link in the local mail catcher (http://127.0.0.1:54324). The seed has a clinic, two chairs, eight made-up patients, last week's visits, a full Today screen and two bills.

## Release

**Android.** Create an upload key once and keep it out of git:

```sh
keytool -genkey -v -keystore ~/dantara-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias dantara
```

Then write `apps/clinic/android/key.properties` (gitignored) with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`, and build:

```sh
cd apps/clinic
flutter build appbundle --release   --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co   --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR-PUBLISHABLE-KEY
```

Without `key.properties` the release is signed with the debug key: it installs on a test phone but the Play Store refuses it. The app turns off Android cloud backup so the offline cache never leaves the device.

**Web.** `SUPABASE_URL=... SUPABASE_PUBLISHABLE_KEY=... scripts/build_web.sh` builds both apps with the Flutter engine served from the site itself. Each `build/web` folder includes `_headers` (Content-Security-Policy, no referrer, no framing, noindex) and `_redirects` (every path → `index.html`), which Cloudflare Pages and Netlify read as-is. Host the patient pages on their own domain (e.g. `patients.example.in`) and set `PATIENT_WEB_URL` to it. Add that domain and the clinic's to Supabase Auth → URL configuration.

**CI.** `.github/workflows/ci.yml` runs analysis and tests for every package, the edge-function helpers, and the migrations with pgTAP.

### Edge Functions

```sh
supabase functions deploy payment-link payment-webhook whatsapp-send whatsapp-webhook patient-link
supabase secrets set PATIENT_WEB_URL=https://patients.example.in SCHEDULE_SECRET=...
```

- **Each clinic's own accounts:** an owner enters the WhatsApp, MSG91 and Razorpay keys in Settings → WhatsApp, SMS and payment accounts. They are kept in Supabase Vault and only the functions read them. The same screen shows the clinic's webhook addresses, `.../functions/v1/whatsapp-webhook/<clinic id>` and `.../functions/v1/payment-webhook/<clinic id>`, and the WhatsApp verify token.
- Razorpay dashboard → Webhooks: the clinic's address, events `payment_link.paid`, `payment_link.expired`, `payment_link.cancelled`.
- Meta app → WhatsApp → Configuration: the clinic's address and verify token; subscribe to `messages`.
- Templates: get each one in Settings → WhatsApp and SMS messages approved in WhatsApp Business Manager under the same name and wording, plus an Authentication template (named in the clinic's WhatsApp account, `dantara_otp` by default) for one-time codes.
- SMS fallback (optional, MSG91): register the clinic as a sender on a DLT portal (Jio, Vodafone Idea, Airtel or BSNL) with a 6-letter header, then in MSG91 add each SMS wording from Settings → WhatsApp and SMS messages as a DLT template, writing `{{name}}` as `##name##`, and whitelist the patient page's domain. Paste each MSG91 template id into the same screen; a message without one is never sent by SMS. For one-time codes add a template with one variable `##otp##` and enter its id in the clinic's SMS account. Without an SMS account nothing is sent by SMS.
- Schedules: enable `pg_cron` and `pg_net` before running migrations, and reminders (every 10 min) and recalls (09:00 IST) are scheduled by the migration. Sending runs every minute; make a random secret (`openssl rand -hex 32`), set it as the function secret `SCHEDULE_SECRET`, store it and the URL in Vault, then (older systems: see [switching keys](docs/setup.md#switching-to-the-new-supabase-keys)):

```sql
select vault.create_secret('https://YOUR-REF.supabase.co', 'project_url');
select vault.create_secret('YOUR-SCHEDULE-SECRET', 'schedule_secret');
select cron.schedule('dantara-whatsapp-send', '* * * * *', $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/whatsapp-send',
    headers := jsonb_build_object('x-schedule-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'schedule_secret'))
  )
$$);
```

## Light and dark

Both apps follow the device until someone chooses Light or Dark: staff in Settings → Appearance, patients from the sun or moon icon at the top of the page. The choice is kept on that device or browser only. Printed documents do not change.

## Languages

Each patient has a language (English, Telugu or Hindi), chosen at registration and changeable on their record. It decides how patient pages open and which messages they get. Bills and all PDFs are in English.

Telugu wording is a draft until a fluent reader at the clinic has checked [docs/telugu-review.csv](docs/telugu-review.csv). The text on the patient pages shows as soon as it is deployed. The rest stays off, with English used instead, until switched on:

| Wording | Switch it on |
| --- | --- |
| Treatment names and after-care | Settings → Procedure catalogue → Telugu for patients → "Checked" |
| WhatsApp messages | Get the Telugu version approved in WhatsApp Business Manager under the same template name, then Settings → WhatsApp and SMS messages → తెలుగు |
| SMS | Also register the Telugu wording on DLT and MSG91, and paste its template id there. Telugu fits about 70 characters a part instead of 160, so it costs more. |
| One-time codes | Get the code template approved in Telugu, then tick తెలుగు under the code languages in Settings → WhatsApp, SMS and payment accounts. WhatsApp refuses a language it has not approved, which would lock patients out. |
| Consent | Add `te` to `ConsentTexts.approvedLanguages` (clinic app) and `approvedConsentLanguages` (`_shared/consent.ts`) together, and deploy both. Telugu consent has its own version (`v1-te`, `v2-te`). To change wording after that, add a new version. |

**Staff app.** English or Telugu, chosen on the sign-in screen or in Settings → Language and remembered on each device. English is the default. A fluent reader should check [docs/telugu-staff-review.csv](docs/telugu-staff-review.csv). Medicine names, tooth numbers and names, typed notes, the audit log, CSV exports and printed documents stay in English.

Texts are in `apps/clinic/lib/l10n/app_en.arb` and `app_te.arb`. After editing them run `flutter gen-l10n` in `apps/clinic` and commit the generated files. In code, use `tr.name`. Labels and messages from `packages/core` and the database are English at the source and translated by `trCore` in `core_texts.dart`. To add a language, add its `.arb` file and an `AppLanguage` value, and its core texts.

## Test

```sh
(cd packages/core && dart test)        # domain rules
(cd packages/ui && flutter test)       # odontogram geometry + widget
(cd apps/clinic && flutter test)       # app flows on tablet and phone sizes
(cd apps/clinic && flutter test --platform chrome test/browser)  # what is kept in a browser; not part of CI
(cd apps/patient_web && flutter test)  # patient pages, Telugu and Hindi, HTTP client
node --experimental-strip-types --test supabase/functions/_shared/shared.test.ts   # edge-function helpers (or: cd supabase/functions && deno task test)
supabase start && supabase test db     # RLS, audit, booking, invoices, payments, messaging (needs Supabase CLI + Docker)
```

## Notes for the pilot

- **GST:** dental treatment defaults to exempt (SAC 999312), and cosmetic work (whitening, veneers) to 18%. A CA must confirm each procedure's setting before go-live.
- **Invoices:** a clinic without a GSTIN cannot charge GST, so taxable items are blocked until one is entered in Settings → Invoice series and GSTIN. A registered clinic prints "Tax Invoice" when anything is taxable and "Bill of Supply" when everything is exempt; an unregistered one prints "Bill". Exempt lines cite Notification 12/2017-CT (Rate) entry 74; the CA should confirm this wording.
- **Signed plans:** the patient signs on screen; the signature is stored as SVG in the private `clinical` bucket and linked to a `treatment_plan` consent record and the accepted version.
- **PDF preview:** documents open in the app before printing. Android and Windows draw pages through the `printing` package. The web uses our own copy of pdf.js in `apps/clinic/web/pdfjs`, loaded with the first PDF, because the security headers allow no third-party script.
- **PDF fonts:** `packages/ui/assets/fonts` (Noto Sans, SIL Open Font License), about 1.5 MB, loaded only when a PDF is made. The `pdf` package does not shape complex scripts fully, so Devanagari conjuncts may print imperfectly.
- **Production Supabase project:** create it in `ap-south-1` (Mumbai) for data residency.
- **WhatsApp and Razorpay secrets** live only in Edge Function environment variables, never in the app.
- **Payments:** staff record what they receive at the counter; it cannot be more than what is due on the invoice (take the rest as an advance). Razorpay links are recorded as pending and become payments only when Razorpay's signed webhook says they were paid, so a link is never counted twice. A refund or credit note never edits the original record. Cancelling a link cancels it at Razorpay first, so a late payment cannot be lost.
- **Cash-up:** each branch closes a day once. Cash is counted by hand; card, UPI and link totals are checked against bank and Razorpay settlements. A count that does not match needs a note.
- **WhatsApp:** messages go only to patients who gave WhatsApp consent and have not replied STOP; both are checked when a message is queued and again when it is sent. Message bodies in the log have their links masked, because a link opens the patient's page.
- **SMS fallback:** when WhatsApp fails for good (the number is not on WhatsApp, or three tries fail, or Meta reports the message failed), the database queues the same message once as an SMS, if it is under 12 hours old, the message has an SMS template, the patient has not opted out on either channel, and their messaging consent uses the wording that mentions SMS (v2, used for registrations from this version on; patients registered earlier agreed to WhatsApp only and get no SMS). One-time codes for plans and documents also go by SMS when WhatsApp cannot take them. SMS delivery receipts are not tracked: an SMS shows as sent once MSG91 accepts it.
- **Patient links:** only the SHA-256 of a link token is stored. Links expire (15 days for payments, 30 for others). Plans need a 6-digit WhatsApp code (10 minutes, 5 tries, one a minute; at most 5 codes and 10 wrong tries a day), bound to that link; it unlocks only the browser where it was entered, for 24 hours. Plan approval on a link stores the typed name, consent wording hash, IP and browser with the accepted version.
- **Offline:** the clinic app keeps today's appointments, patients it has opened and visit notes on the device, so the front desk keeps working when the connection drops. Status changes, draft edits and addenda wait in an outbox and are sent in order on reconnect; the latest status wins if the move is still allowed, and anything the server refuses is shown in a banner. New patients, bookings, bills and payments need a connection. Signing out clears everything stored on the device, including changes not yet sent.
- **Data on the device:** on Android and Windows the offline data is encrypted (AES-256-GCM) with a key made on the device and kept in the system's secret store, and so is the sign-in; signing out deletes the key. If the secret store does not work, nothing is written and the data lasts until the app closes. Data saved in plain text by earlier versions is converted or deleted the first time the new version opens. A browser has no safe place for a key, so there patient data stays in memory only, and changes not yet sent are kept for that tab: they survive a reload but not closing the tab, and the browser asks before closing. The sign-in itself stays in the browser's normal storage, so staff should sign out on shared computers.
- **Reports** count appointments by start date, bills by invoice date and payments by the day received (net of refunds). Outstanding is every unpaid bill, whatever its date. Copy as CSV pastes into Excel or Sheets.
- **Signing in:** staff use their email and a password (8 characters or more). In Supabase Auth keep "Confirm email" switched on: an invitation is only accepted for a confirmed email, and with confirmation off anyone could create an account for an invited address. Set up custom SMTP (Authentication → SMTP Settings) so the emails reach everyone, then put `{{ .Token }}` in the Reset Password template so "Forgot password?" emails a code that the app asks for. Set the Site URL to the clinic's web address so the confirmation link lands somewhere sensible.
- **Two-step sign-in:** staff add an authenticator app in Settings → Two-step sign-in, and an owner can require it for everyone there. Keep TOTP switched on under Authentication → Multi-factor. Details: [docs/security.md](docs/security.md#two-step-sign-in).
- **Staff:** owners and managers invite people from Settings → Staff and roles with the email they will sign in with; Dantara sends no email, so tell them to choose "Create an account" with that email and open the confirmation link Supabase emails them; they join the clinic at their first sign-in after that. Invitations last 14 days. Only owners can make or change owners, and only owners can give a role that opens clinical records (owner, dentist, assistant). A clinic always keeps one active owner. A role change takes effect the next time that person opens the app. Switching someone off stops them signing in; their records stay.
- **Who sees clinical records:** visit notes, charts, prescriptions and files are readable only by owners, dentists and assistants; the database enforces it, not just the screens. Managers, the front desk and accountants see treatment plans and bills, which name treatments. Medical alerts are also shown to managers and the front desk. Only the dentist named on a visit note can sign it, and not even the owner can sign for someone else.
- **Consent:** tap the consent line under a patient's name to see, withdraw or record consent again. Withdrawing messages stops them at once; withdrawing the use of health information also stops messages and shows a warning on the record, but does not delete or lock existing records. Consent records are never edited or deleted.
- **Chairs and hours:** retire a chair instead of deleting it; one with bookings ahead must be emptied first. Changing opening hours never moves existing appointments.
- **Audit log:** owners can see who changed or opened what. Entries cannot be edited or deleted, even by the owner.
- **Patients' requests:** any staff member records a request for records, a correction, deletion or a complaint from the patient's page (More → Record a request). Owners and managers see what is due in Settings → Patients' requests. Owners can export everything held about a patient as one ZIP (More → Export patient's data). Records are not deleted by the app. Details: [docs/security.md](docs/security.md#patients-requests-and-data-export).
- **Confirmation wording changed** to `appt_confirm_v2` (asks the patient to call to change a visit; a reply of 2 did nothing). Clinics on the old default are updated by `20270427000001_confirmation_wording.sql`. Enter the clinic's phone in Settings first: the message uses it.
- **SMS confirmation and reminder** now ask the patient to call instead of carrying a link, so they need no patient website (`20270504000001_sms_wording.sql`). Wording already registered on DLT, with a template id, is left alone.
- **Recall wording changed** to `recall_v2` (asks the patient to call; there is no online booking yet). Existing clinics on the old default are updated by the week-5 migration.
