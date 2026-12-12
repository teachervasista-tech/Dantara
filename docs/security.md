# Dantara security and data protection

How patient and business data is protected, what the clinic must do itself, and what is not covered yet. For clinic owners, IT reviewers, auditors and engineers.

This describes the design and code as of December 2026. It is not a certificate, and no outside security test has been done. Legal points need a lawyer's confirmation.

## Summary

| Question | Answer |
|---|---|
| Who can see clinical notes, charts, prescriptions and X-rays? | Owners, dentists and assistants of that clinic only |
| Can one clinic see another's data? | No. The database checks membership on every request. |
| Is access controlled by the app or the server? | The server. The app only hides what the server would refuse. |
| Can records be secretly changed? | Not through the app or its API. Signed notes, prescriptions, bills, payments and consents cannot be edited, and changes to main records are logged. |
| Is data encrypted? | In transit, always. At rest, by Supabase. On Android and Windows devices, by Dantara. |
| How do patients get in? | By a private link. Plans and documents also need a one-time code sent to their phone. |
| Is there two-step sign-in for staff? | Yes, with an authenticator app. An owner should switch on the rule that requires it for everyone. |
| Are records deleted after a set time? | **Not automatically** |

## Layers of protection

```mermaid
flowchart TD
  subgraph device[User's device]
    a1[Encrypted offline data<br/>and sign-in]
    a2[Strict browser rules]
  end
  subgraph edge[On the way]
    b1[HTTPS only]
    b2[Signed messages from<br/>Razorpay and Meta]
  end
  subgraph server[Supabase]
    c1[Sign-in] --> c2[Table permissions] --> c3[Row-level security<br/>clinic and role] --> c4[Triggers<br/>locking and authorship] --> c5[Audit log]
  end
  device --> edge --> server
```

Each layer assumes the one before it may fail. For example, someone who bypasses the app and calls the API directly still meets row-level security, the locking rules and the audit log.

## Staff sign-in

- Staff sign in with an email and password. The app asks for at least 8 characters. Set the same minimum in Supabase so that the server enforces it too.
- Supabase Auth stores password hashes and limits repeated attempts. Dantara never stores passwords.
- **Joining a clinic needs an invitation and a confirmed email.** An owner or manager invites an address with a role, and the invitation lasts 14 days. "Confirm email" must stay on in Supabase. Without it, anyone could register an invited person's address.
- Switching someone off blocks their access on the next request, because the database checks membership each time.
- **Only owners can give access to clinical records.** Managers can invite managers, front desk staff and accountants, but only an owner can make someone an owner, dentist or assistant, or switch such a person back on.
- Only owners can create or change owners. Nobody can change their own role or switch themselves off, and a clinic always keeps an active owner.

### Two-step sign-in

After the password, staff enter a 6-digit code from an authenticator app on their phone.

- **Each person** sets it up in **Settings → Two-step sign-in**, and can add a second phone. From then on, their password alone opens nothing.
- **An owner can require it for everyone** on the same screen. Staff who have not set it up must do so before they can continue. It is off until an owner switches it on, and Settings shows a warning until a person has set up their own.
- **The database enforces both rules.** Every access rule checks the sign-in level in the token, so calling the API directly with a stolen password is refused too.
- **The first set-up needs only the password.** Until someone has set it up, a person with their stolen password could set it up instead. Ask staff to do it on their first day.
- The code is asked for at each sign-in, not each time the app opens. Staff on shared computers must still sign out.
- **Lost phone:** an owner resets that person on the same screen. This signs them out everywhere, and the audit log records it. Speak to the person first: a reset lets them in with only the password. An owner cannot reset their own, or that of someone who also works at another clinic. [What to do if the only owner loses their phone](setup.md#if-the-only-owner-loses-their-phone).
- A new password from "Forgot password?" is saved only after the code, so access to someone's email is not enough.
- The audit log records resets and changes to the clinic's rule. Setting up or removing one's own phone appears in Supabase's authentication logs only.

## Who can do what

These are the database's rules, not only the app's menus.

| Data | Owner | Manager | Dentist | Assistant | Front desk | Accountant |
|---|---|---|---|---|---|---|
| Patient details, appointments | Edit | Edit | Edit | Edit | Edit | Read |
| Medical alerts | Edit | Edit | Edit | Edit | Edit | – |
| Consents: record, withdraw | Yes | Yes | Yes | Yes | Yes | Read |
| Visit notes, tooth chart, files | Edit | – | Edit | Edit | – | – |
| Sign a visit note | Own only | – | Own only | – | – | – |
| Prescriptions | Write | – | Write | Read | – | – |
| Treatment plans | Edit | Edit | Edit | Edit | Read, record decision | Read |
| Bills | Issue | Issue | Issue | Read | Issue | Issue |
| Payments | Record | Record | Record | Read | Record | Record |
| Refunds, credit notes | Yes | Yes | Read | Read | Read | Yes |
| Cash-up | Close | Close | Read | Read | Close | Close |
| Clinic address and phone, prices, chairs, hours, templates | Edit | Edit | Read | Read | Read | Read |
| Clinic name | Edit | Read | Read | Read | Read | Read |
| Require or reset two-step sign-in | Yes | – | – | – | – | – |
| WhatsApp, SMS and Razorpay accounts | Edit | See which are set up | – | – | – | – |
| Record a patient's request | Yes | Yes | Yes | Yes | Yes | Yes |
| See and close patients' requests | Yes | Yes | – | – | – | – |
| Export a patient's data | Yes | – | – | – | – | – |
| Staff and roles | Edit | Edit, but cannot give a clinical role | Read | Read | Read | Read |
| Audit log | Read | – | – | – | – | – |

"–" means no access. "Own only" means visits where that person is the named dentist.

**What this means in practice:** treatment plans and bills name treatments, so managers, front desk and accountants learn something about a patient's care. They need this to do their work, but they should be told that it is confidential.

## How the database enforces it

1. **Table permissions.** Visitors who are not signed in have no access to any table. Staff can delete only treatment plan items, and cannot write directly to bills, logs, opt-outs or patient links.
2. **Row-level security** is on for all 36 tables. Each rule compares the row's clinic with the signed-in person's active membership, and usually with their role.
3. **Functions** for larger operations check the role themselves. Functions meant for servers cannot be called by staff.
4. **Triggers** lock finished records and set the author and time from the sign-in, whatever the app sends.
5. **Files** are in a private bucket. Every read is checked against the same clinic and role rules; there are no public file addresses. The exception is a patient's signature on an accepted plan, which all staff can see because it prints on the plan.

The [pgTAP tests](../supabase/tests/database) cover these rules and run on every change.

## Data Dantara holds

| Data | Sensitivity | Where |
|---|---|---|
| Name, phone, email, age or birth date, gender | Personal | Database |
| Medical alerts, visit notes, chart, prescriptions | **Health** | Database |
| X-rays, photos, scans, documents | **Health** | Private file storage |
| Signatures, consent records, IP address on link approvals | Personal, evidence | Database and file storage |
| Bills, payments, refunds | Financial | Database. **Card and UPI details stay with Razorpay** and never reach Dantara. |
| Message history | Personal | Database, with links hidden in the text |
| Audit log | Contains copies of the above | Database, owners only |
| Secrets for outside services | Critical | Supabase function secrets, and Vault for each clinic's WhatsApp, SMS and Razorpay keys |

## Encryption

| Where | Protection |
|---|---|
| Between app and server | HTTPS. Android blocks plain connections; the web apps tell browsers to use HTTPS only. |
| Supabase database and files | Encrypted at rest by Supabase. Confirm the current terms in their security documents. |
| Offline data on Android and Windows | AES-256-GCM, with a random key made on that device |
| That key, and the staff sign-in | Android Keystore, or Windows data protection for that Windows user |
| Link tokens and one-time codes | Only SHA-256 hashes are stored |

Clinical text is **not** separately encrypted inside the database, so a Supabase project administrator can read it. Limit who has that access.

## Data on devices

| Device | What is kept | When it goes |
|---|---|---|
| Android, Windows | Today's schedule, opened patients and notes, unsent changes: all encrypted | Signing out deletes the data and the key |
| Browser: patient data | In memory only | Closing the tab |
| Browser: unsent changes | That tab's storage, unencrypted | When sent, on sign-out, or when the tab closes |
| Browser: sign-in | The browser's normal storage, unencrypted | Signing out |
| Patient's browser: key from the one-time code | The browser's normal storage, unencrypted. It opens nothing without the link. | Stops working after 24 hours |

- Saved data that was changed or swapped is detected and discarded.
- If a device has no working secret store, nothing is written to its disk.
- Android cloud backup and device transfer are switched off for the app.
- **On shared computers, staff must sign out.** A browser has no safe place for a key, so whoever uses that browser profile can use a sign-in left open.
- PDFs and files that staff save or print leave Dantara's control.

## Patient links

| Protection | Detail |
|---|---|
| Hard to guess | 192 random bits |
| Not stored | Only the hash is in the database; the link itself is never logged |
| Limited life | 15 days for payments, 30 for others |
| Replaced | A new link for the same item cancels the old one |
| One-time code for plans and documents | 6 digits, valid for 10 minutes, 5 tries per code, at most one new code a minute, tied to that link. Each link allows 5 codes and 10 wrong tries a day. |
| Unlocked in one browser | The code opens the page only in the browser where it was entered, for 24 hours. Anyone else holding the link is asked for a new code, which goes to the patient's phone. |
| Narrow content | Each link shows one purpose for one patient |
| Private pages | Not cached, not indexed by search engines, cannot be shown inside another site |

Appointment and payment links do not need a code. Anyone holding one can see the patient's name, the treatment and time, or bill numbers and amounts. This is a deliberate trade for convenience.

## Outside services

| Service | Receives | How its calls are checked |
|---|---|---|
| Supabase | Everything stored | – |
| Meta (WhatsApp) | Phone number and message text. This can include name, clinic, time, treatment and amount. | Signed with the clinic's app secret, at an address that names the clinic |
| MSG91 (SMS) | The same, for SMS | Receives only; does not call Dantara |
| Razorpay | Patient name, phone, invoice number and amount | Signed with the clinic's webhook secret, at an address that names the clinic |
| Web hosting | App files and visitor IP addresses. No patient records. | – |

Each one processes patient data for the clinic, except usually the web host. Sign a data processing agreement with each, and name them in the privacy notice.

**Each clinic uses its own accounts.** Messages go out from the clinic's own WhatsApp number and SMS sender, and online payments go into its own Razorpay account. An update from Meta or Razorpay arrives at an address that names one clinic and must be signed with that clinic's key. It can then only change that clinic's messages, payments and opt-outs, and only for its own WhatsApp number. A clinic that has not added an account sends nothing through that service.

## Web app protection

Both web apps send headers that:

- allow scripts only from the site itself, so no third-party script can run
- allow connections only to Supabase and Google's font server
- forbid showing the app inside another page
- send no referrer, so link tokens do not leak to other sites
- keep the pages out of search engines

The headers are in each app's `web/_headers` file. Cloudflare Pages and Netlify read it as it is. **Any other host must be set up to send the same headers.**

## Consent

- Consent is recorded per purpose: use of health data, messages, and each accepted plan.
- Each record holds the wording's version and hash, the time, how it was given and who recorded it. Records can be withdrawn but never edited.
- Messages need consent when queued and again when sent. STOP ends them.
- Withdrawing consent for health data also stops messages and shows a warning on the record. It does **not** delete or lock the record, because medical and tax records usually have to be kept. Ask a lawyer how long.

## Patients' requests and data export

- **Recording a request:** any staff member records it from the patient's page, under **More → Record a request**. This covers a request for a copy of records, a correction, withdrawal of consent, deletion of data, a complaint, or anything else. The date received can be up to 30 days back.
- **Due dates:** the database sets the due date. A copy of medical records is due in 72 hours, as the 2002 medical ethics regulations require. Everything else is due in 90 days, the longest the DPDP Rules allow for a grievance. **Have your lawyer confirm both.** The clinic can answer sooner.
- **The register:** owners and managers see all requests in **Settings → Patients' requests**, most urgent first, with overdue ones in red. They close each one once, as done or refused, saying what was done. Requests, and their closing, are in the audit log.
- **Exporting a patient's data:** an owner uses **More → Export patient's data** on the patient's page. It makes one ZIP file containing:
  - a readable summary with details, alerts and visit notes
  - the prescriptions, bills and decided plans as the clinic prints them
  - the X-rays and other files
  - `data.json`, with every record the database holds about the patient

  The database decides what goes into `data.json`, from every table linked to the patient, so tables added later are included automatically. Link tokens, links in messages and the audit log are left out. The export is written to the audit log.
- Give the file only to the patient, or to someone they have authorised in writing. It contains health information.
- **Deletion is not done by the app.** A deletion request is recorded and answered, but the records stay until the clinic has agreed, with its lawyer, how long they must be kept.

## Audit log

- Logs creation and changes, with old and new values, for patients, alerts, consents, appointments, clinical records, plans, bills, payments, refunds, cash-up, staff, invitations, chairs, prices, message wording and clinic settings.
- Logs each opening of a patient's page while online.
- Logs who opened a file in the viewer (X-ray, photo, scan, document), and who printed or saved a copy of a file, bill, receipt, prescription or plan.
- Logs each export of a patient's data.
- Logs who copied a report out of the app, with its period.
- Only owners can read it, and nobody can edit or delete entries through the app or API.
- The database writes an entry only for someone allowed to read that record, so staff cannot add entries about records they cannot see or about another clinic.

It does **not** log:

- small previews in the list of files
- whether a page actually reached the printer: it logs that the print window was opened
- what happens to a saved copy or a copied report afterwards
- reading offline copies
- a use that happened while the connection was down. The work goes ahead, but the entry is lost.

Entries are written by the app, so someone who reads a file through the API directly, without the app, leaves no entry. The file can still be read only under the access rules above.

## Secrets

| Secret | Where it belongs |
|---|---|
| Supabase publishable key | In the apps. It is public by design and gives no access without a sign-in. |
| Supabase secret key | Functions receive it automatically. It opens everything. **Never in an app, a website or Git.** |
| Schedule secret | Edge Function secrets and Supabase Vault. It can only start the sending of queued messages. |
| WhatsApp, Razorpay and MSG91 keys | Each clinic's own, in Supabase Vault, encrypted. Only an owner enters or changes them, in the app. Nobody can read them back through the app or the API, not even an owner; only the server functions can. The audit log records each change, without the keys. |
| Android signing key | Offline, with a backup. It is ignored by Git. |

Change a secret at once if it may have leaked, and whenever someone who knew it leaves. [How to rotate them](setup.md#rotating-secrets).

## What the clinic must do

- [ ] Give each person their own account. Never share sign-ins.
- [ ] Require two-step sign-in for all staff, and add a second phone for the owner.
- [ ] Give the lowest role that works, and review the staff list every quarter.
- [ ] Switch people off on the day they leave.
- [ ] Use screen locks and disk encryption on every device.
- [ ] Turn on two-step sign-in for your Supabase, GitHub, hosting, Meta, Razorpay and MSG91 accounts.
- [ ] Limit the Supabase project to one or two administrators.
- [ ] Set up backups, including files, and test a restore ([Setup](setup.md#backups)).
- [ ] Publish a privacy notice and name a contact for patient requests.
- [ ] Have a lawyer confirm duties under the DPDP Act, medical record rules and CERT-In's reporting directions.

## If something goes wrong

1. **Contain.** Switch off the staff account. If a key leaked, [rotate it](setup.md#rotating-secrets). To cancel every open patient link, run:
   ```sql
   update public.patient_access_tokens set revoked_at = now() where revoked_at is null;
   ```
2. **Keep the evidence.** Save the audit log and the Supabase logs. Do not delete anything.
3. **Work out the effect.** The audit log shows which records a person opened or changed.
4. **Report.** Indian rules set short deadlines: CERT-In's 2022 directions ask for reports of covered incidents within 6 hours. Call your lawyer immediately.
5. **Fix and review.** Write down what happened and what will change.

A **lost or stolen device**: switch the person off in **Settings → Staff and roles**. That takes effect on the next request. When they are ready to continue, have them set a new password, end their old sessions, and switch them on again:

```sql
delete from auth.sessions where user_id = (select id from auth.users where email = 'person@example.in');
```

## Not covered yet

| Gap | Effect | Until it is built |
|---|---|---|
| No automatic deletion or retention period | Data is kept until someone removes it | A written retention policy |
| No deletion of a patient's data | Deletion requests are recorded, but an administrator has to carry them out | Agree a retention period with a lawyer |
| Browser sign-in is not encrypted | Risk on shared computers | Sign out; prefer the Windows or Android app |
| Branches are not separated | Staff can read data from every branch of their clinic | Tell staff; use separate clinics if separation is required |
| No automatic alerts for failures or unusual access | Problems are found by people | A weekly look at the logs |
| No outside security test | Unknown weaknesses may exist | Arrange one before wide use |

Report a suspected weakness to the project owner privately. Do not open a public GitHub issue.
