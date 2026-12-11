# Dantara architecture

How the system is put together, and why. For engineers, IT staff and reviewers who are new to Dantara.

| Document | Read it for |
|---|---|
| **Architecture** (this page) | The parts, how they connect, where they run, and the main decisions |
| [System design](system-design.md) | Data model, rules and workflows in detail |
| [Security and data protection](security.md) | Access control, encryption, audit, patient privacy |
| [Setup and configuration](setup.md) | Installing a new system, step by step |

Describes the code as of December 2026.

## What Dantara does

Dantara runs a dental clinic: appointments, patient records, charting, visit notes, prescriptions, treatment plans, bills, payments, reminders and reports. It is built for India: GST, rupees, WhatsApp, SMS rules and Indian time.

There are two kinds of user:

- **Clinic staff** sign in to the staff app. Each person has one role: owner, manager, dentist, assistant, front desk or accountant.
- **Patients** do not have accounts. They open a private link sent to their phone.

## The system at a glance

```mermaid
flowchart TD
  staff([Clinic staff])
  patient([Patient])

  subgraph apps[Apps]
    clinic[Staff app<br/>Web, Android, Windows]
    pweb[Patient pages<br/>Web]
  end

  subgraph supabase[Supabase project, Mumbai]
    auth[Auth<br/>password and code]
    api[Data API]
    fn[Edge Functions<br/>5 functions]
    db[(Postgres<br/>data, rules, queue)]
    files[(Storage<br/>private files)]
    cron[Scheduler<br/>pg_cron]
  end

  wa[WhatsApp Cloud API]
  sms[MSG91 SMS]
  rzp[Razorpay]

  staff --> clinic
  patient --> pweb
  clinic --> auth
  clinic --> api --> db
  clinic --> files
  clinic -->|create payment link| fn
  pweb -->|link token| fn
  fn --> db
  cron --> db
  cron -->|every minute| fn
  fn --> wa
  fn --> sms
  fn --> rzp
  wa -->|delivery status, replies| fn
  rzp -->|payment result| fn
  wa -.-> patient
  sms -.-> patient
```

Two paths lead to the data, and they are protected differently:

1. **Staff** talk to the database directly through the Data API. The database decides what each person may see and change, from their sign-in and, when two-step sign-in applies, only after the second step.
2. **Patients** never reach the database. Their page calls one function, `patient-link`, which checks the link and returns only that page's content.

## Parts

| Part | Technology | Responsibility |
|---|---|---|
| [`packages/core`](../packages/core) | Dart, no Flutter | Business rules: money in paise, GST, invoice totals, slots, plans, prescription warnings, reports. No input or output, so it is easy to test. |
| [`packages/ui`](../packages/ui) | Flutter | Theme, tooth chart, shared widgets, invoice and prescription PDFs |
| [`apps/clinic`](../apps/clinic) | Flutter | Staff app. English and Telugu. Works offline for front-desk tasks. |
| [`apps/patient_web`](../apps/patient_web) | Flutter web | Patient pages at `/p/<token>`. English, Telugu and Hindi. |
| [`supabase/migrations`](../supabase/migrations) | SQL | Tables, access rules, checks, audit log, database functions |
| [`supabase/functions`](../supabase/functions) | TypeScript on Deno | Everything that needs a secret or talks to an outside service |

```mermaid
flowchart TD
  clinic[apps/clinic] --> ui[packages/ui]
  clinic --> core[packages/core]
  pweb[apps/patient_web] --> ui
  pweb --> core
  ui --> core
```

### Inside the staff app

```mermaid
flowchart TD
  screens[Screens<br/>features/*] --> providers[Riverpod providers<br/>data/providers.dart]
  providers --> repo{{ClinicRepository<br/>interface}}
  repo --> offline[OfflineRepository<br/>cache and outbox]
  repo --> demo[DemoRepository<br/>sample data in memory]
  offline --> supa[SupabaseRepository]
  offline --> store[(Device store<br/>encrypted)]
  supa --> cloud[(Supabase)]
```

- Screens depend only on the `ClinicRepository` interface. Demo mode, tests and the live system each supply their own version.
- Each signed-in session gets its own set of providers. Signing out throws the whole set away, with every record held in memory.
- Without a Supabase address at build time, both apps start in **demo mode** with made-up data.

### Edge Functions

| Function | Called by | How the caller is checked | Job |
|---|---|---|---|
| `patient-link` | Patient page | Link token, plus a one-time code for plans and documents | Everything on `/p/<token>` |
| `payment-link` | Staff app | Staff sign-in, then the database access rules | Create or cancel a Razorpay link |
| `payment-webhook` | Razorpay | Signature on the message | Record a payment, queue the receipt |
| `whatsapp-send` | Scheduler | Schedule secret | Send queued WhatsApp and SMS messages |
| `whatsapp-webhook` | Meta | Signature on the message | Delivery status, STOP, confirm by reply |

## Where it runs

| Piece | Where | Notes |
|---|---|---|
| Database, sign-in, files, functions | One Supabase project | Create it in `ap-south-1` (Mumbai), so stored data stays in India |
| Staff web app | Static hosting, for example Cloudflare Pages | Its own address, such as `app.example.in` |
| Patient pages | Static hosting | A **separate** address, such as `patients.example.in` |
| Android app | Google Play, or installed directly | Minimum version comes from Flutter (Android 7.0) |
| Windows app | Copied or packaged by the clinic | No installer is included in this repository |
| Automatic checks | GitHub Actions | Every push to `main` and every pull request |

There is no server to maintain. Static hosting serves files; all processing happens in Supabase or on the user's device.

Keep **separate Supabase projects** for testing and for live use, each with its own keys. Never load `seed.sql` into a live project.

## Many clinics, one system

A clinic is an **organization** with one or more **branches**. Every row that belongs to a clinic carries its `org_id`, and the database compares it with the signed-in person's membership on every request. One clinic cannot read another's data.

Two things are shared across all clinics in one installation:

- one WhatsApp number and one MSG91 account
- one Razorpay account, so all online payments settle to the same place

One installation therefore suits **one clinic business**. Separate businesses need separate installations, or development work to hold each clinic's own accounts.

A staff member's branch list chooses the branch their app opens. It is a convenience, not a security boundary: access rules work per organization. The app has no screen for adding a second branch.

## Main decisions

| Decision | Why | Cost |
|---|---|---|
| **The database enforces the rules**, not only the app | A modified app, or someone calling the API directly, meets the same limits | Rules live in SQL and need their own tests |
| **No application server** | Less to run, patch and pay for | Multi-step work goes into database functions or Edge Functions |
| **Flutter for every app** | One language and one set of business rules for web, Android and Windows | The first page load is larger than plain HTML |
| **Records are never overwritten** | Medical and tax records are evidence. Signed notes, prescriptions, bills, payments and consents are corrected by adding a new record. | Corrections take an extra step |
| **Money is whole paise** | No rounding errors | Values are converted for display |
| **Patients use links, not passwords** | Patients will not create an account to view one bill | Whoever holds the link sees part of the content, so sensitive pages also need a code |
| **Messages go through a queue** in the database | Consent is checked twice, failures are retried, and a slow provider never blocks staff | Messages can take up to a minute |
| **Offline work is limited** to a few safe changes | Bookings and money need the server's checks to avoid conflicts | New bookings, bills and payments need a connection |
| **PDFs are made on the device** | No document service sees patient data | Bills and PDFs are in English only |

## Quality checks

| Check | Covers | Runs |
|---|---|---|
| `dart test`, `flutter test` | Business rules, screens, offline work, encryption | GitHub and locally |
| Node tests for `_shared` | Signatures, tokens, templates, consent wording | GitHub and locally |
| `deno check` | Types in the functions | GitHub |
| pgTAP | Access rules, locking, billing and messaging in Postgres | GitHub, and locally with Docker |

These do not cover the live WhatsApp, SMS and Razorpay connections. Test those by hand using the [acceptance checklist](setup.md#12-check-everything-before-opening).
