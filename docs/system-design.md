# Dantara system design

The data model, rules and workflows behind the apps, for engineers who will change or support the system. Read [Architecture](architecture.md) first for the overall picture.

## Contents

1. [Data model](#1-data-model)
2. [Rules the database enforces](#2-rules-the-database-enforces)
3. [Appointments and recalls](#3-appointments-and-recalls)
4. [Clinical records](#4-clinical-records)
5. [Treatment plans](#5-treatment-plans)
6. [Billing and payments](#6-billing-and-payments)
7. [Messages](#7-messages)
8. [Patient links](#8-patient-links)
9. [Working offline](#9-working-offline)
10. [Languages](#10-languages)
11. [Reports](#11-reports)
12. [Interfaces](#12-interfaces)
13. [Capacity and known limits](#13-capacity-and-known-limits)

## 1. Data model

There are 38 tables in the `public` schema. Helper functions and one counter table are in `private`, which the Data API does not expose.

| Area | Tables |
|---|---|
| Clinic | `organizations`, `branches`, `chairs`, `staff_members`, `staff_invites`, `procedures`, `clinic_accounts` |
| Patients | `patients`, `patient_family_links`, `medical_alerts`, `consents`, `patient_requests` |
| Schedule | `appointments`, `waitlist`, `recalls` |
| Clinical | `encounters`, `encounter_addenda`, `tooth_findings`, `prescriptions`, `prescription_items`, `attachments` |
| Plans | `treatment_plans`, `plan_items`, `treatment_plan_versions`, `plan_acceptances` |
| Billing | `invoices`, `invoice_lines`, `invoice_series`, `payments`, `refunds`, `credit_notes`, `credit_note_series`, `cash_up_sessions` |
| Messages | `message_templates`, `message_log`, `opt_outs`, `patient_access_tokens` |
| Audit | `audit_log` |

The main relationships (an `encounter` is a visit note):

```mermaid
erDiagram
  organizations ||--o{ branches : has
  organizations ||--o{ staff_members : employs
  organizations ||--o{ patients : treats
  branches ||--o{ chairs : has
  patients ||--o{ appointments : books
  patients ||--o{ consents : gives
  patients ||--o{ medical_alerts : has
  patients ||--o{ encounters : has
  encounters ||--o{ encounter_addenda : "corrected by"
  encounters ||--o{ prescriptions : leads_to
  prescriptions ||--|{ prescription_items : lists
  patients ||--o{ attachments : has
  patients ||--o{ tooth_findings : has
  patients ||--o{ treatment_plans : receives
  treatment_plans ||--|{ plan_items : contains
  treatment_plans ||--o{ treatment_plan_versions : "shown as"
  treatment_plan_versions ||--o{ plan_acceptances : "decided by"
  patients ||--o{ invoices : billed
  invoices ||--|{ invoice_lines : contains
  invoices ||--o{ payments : "paid by"
  invoices ||--o{ credit_notes : "reduced by"
  payments ||--o{ refunds : "returned by"
```

**Conventions**

- Keys are random UUIDs. Every clinic-owned table has `org_id`.
- Links between clinic tables include `org_id`, so a record can only point to records of the same clinic. Give a new table the same kind of key: `foreign key (org_id, patient_id) references patients (org_id, id)`.
- Money is `bigint` paise. GST rates are basis points (1800 = 18%).
- Times are stored with time zone and shown in Indian time.
- `procedures.translations`, `branches.opening_hours` and plan snapshots are JSON. The database validates opening hours when they are saved.
- Every access rule must go through `private.my_org_ids()`, `my_org_ids_as()`, `has_role()` or `my_staff_id()`. These also enforce two-step sign-in, and refuse with the code `DT2SV`. A test fails if a rule on a `public` table does not use them.
- Views use `security_invoker`, so the reader's own access rules apply: `patient_ledger_v`, `patient_balances_v`, `invoice_balances_v`.

## 2. Rules the database enforces

The app repeats many of these checks to give quick, friendly messages. The database is the authority.

| Record | What can change after it is saved |
|---|---|
| Signed visit note | Nothing. Add an addendum. |
| Addendum, prescription | Nothing. Write a new one. |
| Tooth finding | Can only be marked as superseded |
| Plan version, plan decision | Nothing |
| Plan items | Editable until the patient decides, then locked except for progress |
| Invoice | Can only be cancelled; its lines never change |
| Payment | A pending link can become paid or failed. A received payment is never edited. |
| Refund, credit note, cash-up | Nothing |
| Consent | Can be withdrawn once, never edited |
| Audit entry | Nothing |

Staff can delete only one thing: a planned item in a plan the patient has not yet decided. Nothing else has a delete rule.

Operations that touch several tables are database functions, so they either complete or leave no trace:

| Function | Purpose | Roles |
|---|---|---|
| `create_organization` | New clinic, branch, chair, catalogue and templates; the caller becomes owner | Any signed-in account |
| `accept_staff_invites` | Join a clinic that invited this confirmed email | Any signed-in account |
| `save_clinic_details` | Change the clinic's name, branch, address and phone | Owner; manager except the clinic's name |
| `save_clinic_account`, `remove_clinic_account` | The clinic's own WhatsApp, SMS or Razorpay account. The keys go to Vault; a key left empty keeps the saved one. | Owner |
| `clinic_account_keys` | Read one clinic's account and keys | Server functions only |
| `present_plan` | Store exactly what the patient is shown | Owner, manager, dentist, assistant |
| `record_plan_decision` | Record the decision, signature and consent | The above and front desk |
| `issue_invoice` | Number, check and store a bill | All except assistant |
| `issue_credit_note` | Reduce a bill | Owner, manager, accountant |
| `close_cash_up` | Close a day's takings | Owner, manager, front desk, accountant |
| `queue_message` | Queue a message to a patient. The database fills in the link, names and times; the caller cannot supply them. | All staff |
| `log_patient_access` | Record that a patient page was opened | All staff |
| `record_patient_request` | Record a patient's request about their data; the database sets the due date | All staff |
| `close_patient_request` | Close a request once, as done or refused, saying what was done | Owner, manager |
| `export_patient` | Everything held about one patient, found through the tables' links to the patient, and written to the audit log. Link tokens and the audit log are left out. | Owner |
| `log_file_use` | Record that a file was opened, printed or saved, a bill, receipt, prescription or plan was printed or saved, or a report was exported | Whoever may read that record |
| `decide_plan_via_link`, `appointment_action_via_link`, `enqueue_message_service` | Patient-link and webhook actions | Server functions only |
| `start_link_code`, `check_link_code`, `link_unlocked` | Count and check one-time codes, with daily limits per link, and remember which browser entered one | Server functions only |

## 3. Appointments and recalls

```mermaid
stateDiagram-v2
  [*] --> booked
  booked --> confirmed
  booked --> arrived
  confirmed --> arrived
  arrived --> in_chair
  in_chair --> completed
  booked --> no_show
  confirmed --> no_show
  booked --> cancelled
  confirmed --> cancelled
  arrived --> cancelled
  completed --> [*]
  no_show --> [*]
  cancelled --> [*]
```

- The database refuses any other move.
- **Two live appointments cannot share a chair at the same time.** An exclusion constraint guarantees this even when two people book at once. A dentist may overlap, because one dentist often works across two chairs.
- Opening hours are per branch: one to three sessions a day, a slot length and closed weekdays. Changing them does not move existing bookings.
- When a visit is completed and its treatment has a follow-up interval, a **recall** opens for that date. An open recall for the same treatment moves instead of being duplicated.

## 4. Clinical records

- A visit note is a draft until the dentist named on it signs it. Signing uses the server's clock and needs a complaint or a diagnosis.
- The author of a prescription or addendum is set by the database from the sign-in. The app cannot choose it.
- Prescriptions warn about allergies, blood thinners and similar risks using rules in `packages/core`. They are aids to the dentist, not a full interaction checker.
- Files go to the private `clinical` bucket as `<org_id>/<patient_id>/<file>`. The app accepts images, PDF, DICOM, STL and ZIP up to 25 MB, and the bucket enforces the size and file types.

## 5. Treatment plans

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> presented: present_plan
  presented --> draft: plan edited
  presented --> accepted
  presented --> partially_accepted
  presented --> declined
  accepted --> completed: all items done
  partially_accepted --> completed: all items done
```

1. Presenting stores an unchangeable copy of the plan as a numbered version. The database confirms that the copy matches the saved items and prices.
2. The patient decides on that version. If anything changed in the meantime, the decision is refused and the plan must be shown again.
3. Accepting needs consent: a signature on screen in the clinic, or a typed name on a link unlocked with a one-time code. The record holds the version and hash of the consent wording. For links it also holds the IP address and browser.

## 6. Billing and payments

- Each branch has an invoice series per financial year, such as `IND/26-27/00001`. The database assigns numbers one at a time, so there are no duplicates. Credit notes have their own series.
- Only **completed** plan items can be billed, and each one only once.
- The database checks line arithmetic, GST against the rate, and the CGST/SGST or IGST split. A clinic without a GSTIN cannot bill taxable items.
- What is due = total − payments (less refunds) − credit notes. Staff cannot record more than is due; any extra is taken as an advance.
- Closing the day compares counted cash with the expected amount and links the day's payments to the record.

**Online payment**

```mermaid
sequenceDiagram
  participant S as Staff or patient
  participant F as Function
  participant R as Razorpay
  participant D as Database
  S->>F: Pay what is due
  F->>D: Work out the amount due
  F->>R: Create a payment link
  F->>D: Save a pending payment
  F-->>S: Link
  S->>R: Pay
  R->>F: payment_link.paid (signed)
  F->>F: Check the signature
  F->>D: Mark the payment as received
  F->>D: Queue the receipt
```

A link is never counted as money until Razorpay's signed message arrives. Repeated messages are ignored. Staff cancel a link at Razorpay first, so a late payment is not lost.

## 7. Messages

```mermaid
flowchart TD
  a[Booking, reminder, recall,<br/>or staff action] --> q{Consent given<br/>and no STOP?}
  q -- no --> skip[Logged as skipped]
  q -- yes --> queue[(message_log: queued)]
  queue -->|every minute, up to 50| again{Consent checked again}
  again -- no --> skip
  again -- yes --> link[Create a patient link if needed] --> wa[Send by WhatsApp]
  wa -- accepted --> sent[sent, then delivered, then read]
  wa -- fails --> retry{3 tries used, or the<br/>number is not on WhatsApp?}
  retry -- no --> queue
  retry -- yes --> sms{SMS allowed<br/>and registered?}
  sms -- yes --> smsq[Queued once as SMS]
  sms -- no --> failed[failed]
```

| Message | Sent when |
|---|---|
| Appointment confirmation | A future visit is booked (not for walk-ins) |
| Reminder | Within 24 hours of the visit, and again within 2 hours |
| Recall | Up to a week before the due date |
| Receipt | An online payment arrives, or staff send it |
| Plan, payment link, after-care | Staff send it. A review-request template exists, but no screen sends it. |

- SMS is used only if the failed message is under 12 hours old, the patient's consent wording mentions SMS, and a DLT-approved template exists.
- A message goes out in the patient's language if that version is switched on; otherwise in English.
- Replying STOP on WhatsApp stops WhatsApp and SMS, and drops anything still queued. Replying 1 confirms the next visit within 48 hours.
- The log hides links in the message text, because a link opens the patient's page.

## 8. Patient links

| Purpose | Lasts | One-time code | Patient can |
|---|---|---|---|
| Appointment | 30 days | No | See, confirm or cancel the visit, or ask to move it |
| Payment | 15 days | No | See recent bills and pay what is due |
| Plan | 30 days | Yes | Read, choose options, accept or decline |
| Documents | 30 days | Yes | Read after-care; download prescriptions and bills |

A newer link for the same item cancels the older one. A right code gives that browser a random key, which works for 24 hours and for that link only. The database stores only its hash.

[Security](security.md#patient-links) describes how links and codes are protected.

## 9. Working offline

```mermaid
flowchart LR
  ui[Screen] --> r[OfflineRepository]
  r -->|online| s[(Supabase)]
  r -->|save a copy| c[(Device store)]
  r -->|offline: read| c
  r -->|offline: status, draft note, addendum| o[Outbox]
  o -->|reconnected, in order| s
```

- **Readable offline:** today's appointments, and patients and visit notes already opened on that device.
- **Changes allowed offline:** appointment status, draft visit notes and addenda.
- **Needs a connection:** new patients, bookings, files, plans, bills and payments.
- On reconnecting, changes are sent in order. If someone else changed the same appointment, the newest status wins when that move is still allowed. Changes the server refuses are shown to the user and dropped.
- On Android and Windows, unsent changes survive closing the app. In a browser they survive a reload but not closing the tab; the browser asks first.

## 10. Languages

| Where | Languages |
|---|---|
| Staff app | English, Telugu |
| Patient pages | English, Telugu, Hindi |
| WhatsApp and SMS | English; Telugu once approved and switched on |
| Bills and all PDFs | English only |

Labels from `packages/core` and messages from the database are in English and are translated in the app. The README explains [how to switch on Telugu wording](../README.md#languages).

## 11. Reports

Reports are calculated in the app from the rows the signed-in person may read. They cover appointments and no-shows, chair use, revenue by treatment, collections, plan acceptance, unpaid bills by age, and recall results. Tables can be copied as CSV.

## 12. Interfaces

**Data API.** The staff app uses Supabase's standard REST interface with the signed-in person's token. There is no separate API to maintain.

**`patient-link`** takes `POST { token, unlock?, action, ... }`. `unlock` is the key from `verify_otp`:

| Action | Extra fields | Answer |
|---|---|---|
| `view` | | The page, or a request for a code |
| `send_otp` | | `{ sent, channel }` |
| `verify_otp` | `code` | The unlocked page, with `unlock_key` |
| `confirm`, `cancel`, `reschedule` | | The updated page |
| `decide_plan` | `version`, `selection`, `accepted`, `signed_name`, `consent_version` | The updated page |
| `pay` | `invoice` (optional) | `{ url, amount_paise }` |

**`payment-link`** takes `POST { invoice_id, amount_paise?, send_whatsapp? }`, or `{ action: "cancel", payment_id }`, with a staff token.

Errors are `{ "error": "message a person can read" }`:

| Status | Meaning |
|---|---|
| 400, 422 | The request is wrong |
| 401, 403 | Not signed in, or not allowed |
| 409 | Not possible in the current state |
| 410 | The link has expired |
| 429 | Too soon; wait |
| 500, 502 | Our fault, or a provider's |

**Scheduled jobs**

| Job | When | Set up by |
|---|---|---|
| `dantara-reminders` | Every 10 minutes | Migration, if `pg_cron` is on |
| `dantara-recalls` | 09:00 IST daily | Migration, if `pg_cron` is on |
| `dantara-whatsapp-send` | Every minute | By hand: [Setup, step 8](setup.md#8-schedule-the-messages) |

## 13. Capacity and known limits

No load test has been done. From the design:

- The sender handles up to 50 messages a minute, one at a time. A large recall day takes a while to clear.
- Reports read whole periods into the app, so very long periods will be slow in a busy clinic.
- Each clinic needs its own WhatsApp number, SMS sender and Razorpay account, entered by its owner. Without one, that service does nothing for the clinic.
- There is no online booking, no screen for adding a branch, and no screen for the clinic's address and phone ([set these once](setup.md#10-create-the-clinic)).
- SMS delivery is not tracked: "sent" means MSG91 accepted the message.
- Hindi appears on patient pages but not yet in messages or the staff app.
