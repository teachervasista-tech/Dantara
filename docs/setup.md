# Setting up a new Dantara system

Everything needed to install Dantara for a clinic, from empty accounts to the first patient. For the person doing the installation. You should be comfortable with a command line; no Flutter knowledge is needed.

Allow about a day of work. **WhatsApp, SMS and Razorpay approvals can take days or weeks, so apply first.**

Supabase behaviour was checked against its documentation in December 2026. The steps have not been run end to end on a brand new live project, so do a test installation first.

## Contents

- [Before you start](#before-you-start)
- [Try it first](#try-it-first)
- Install: [1 Supabase project](#1-create-the-supabase-project) · [2 Database](#2-create-the-database) · [3 Check](#3-check-the-database) · [4 Sign-in](#4-configure-sign-in) · [5 Outside services](#5-set-up-the-outside-services) · [6 Functions](#6-deploy-the-functions) · [7 Websites](#7-publish-the-websites) · [8 Schedule](#8-schedule-the-messages) · [9 Android and Windows](#9-build-the-android-and-windows-apps)
- Open: [10 Create the clinic](#10-create-the-clinic) · [11 Clinic settings](#11-fill-in-the-clinic-settings) · [12 Checklist](#12-check-everything-before-opening)
- Run: [Backups](#backups) · [Updating](#updating-an-existing-system) · [New Supabase keys](#switching-to-the-new-supabase-keys) · [Rotating secrets](#rotating-secrets) · [Problems and fixes](#problems-and-fixes)
- [All settings in one place](#all-settings-in-one-place)

## Before you start

**Accounts**

| Account | For | Needed? |
|---|---|---|
| Supabase | Database, sign-in, files, functions | Yes. Choose a paid plan for live use: daily backups are not part of the free plan. |
| Web hosting (Cloudflare Pages or Netlify) | The two websites | Yes |
| A domain | For example `app.example.in` and `patients.example.in` | Yes |
| Email sending (SMTP) | Confirmation and password emails | Yes. Supabase's built-in sender reaches only your own project team. |
| Meta Business, with WhatsApp Cloud API | Messages and one-time codes | Yes. Patients cannot open plans or documents without codes. |
| Razorpay | Online payments | Only for online payment |
| MSG91 and a DLT registration | SMS when WhatsApp fails | Optional |
| Google Play | Publishing the Android app | Optional |

**Software**

| Tool | Version | For |
|---|---|---|
| Flutter | 3.47.2, the version used by the automatic checks | All apps |
| Supabase CLI | Latest | Database and functions |
| Node.js | 22 or later | Publishing the websites |
| Git, and Bash (Git Bash on Windows) | Any recent | The build script |
| Docker | Any recent | Local trial only |
| Android SDK | From Android Studio | Android app |
| Visual Studio with "Desktop development with C++" and **C++ ATL** | 2022 or later | Windows app |

```sh
git clone https://github.com/teachervasista-tech/Dantara.git
cd Dantara
flutter pub get
```

## Try it first

With sample data and no accounts:

```sh
cd apps/clinic
flutter run -d chrome
```

With a full local backend (needs Docker):

```sh
supabase start
```

The README lists the [sample sign-ins](../README.md#local-backend-with-pilot-data). These are for local use only.

## 1. Create the Supabase project

1. Create a project in region **South Asia (Mumbai), `ap-south-1`**. The region cannot be changed later.
2. Store the database password in a password manager.
3. Under **Database → Extensions**, switch on `pg_cron` and `pg_net`. Do this **before** step 2, because the migrations use `pg_cron` to schedule reminders.
4. Note these values:

| Value | Looks like | Secret? |
|---|---|---|
| Project reference | `abcdefghijklmnop` | No |
| Project URL | `https://abcdefghijklmnop.supabase.co` | No |
| Publishable key | `sb_publishable_…` | No |
| Secret key | `sb_secret_…` | **Yes, full access** |

The keys are under **Settings → API Keys**. Do not use the older `anon` and `service_role` keys (`eyJ…`): Supabase plans to retire them in early 2027.

## 2. Create the database

```sh
supabase login
supabase link --project-ref YOUR-REF
supabase db push
```

This runs every file in `supabase/migrations` in order. It does not load the sample data. Never run `seed.sql` on a live project.

## 3. Check the database

The migrations also set which tables the apps and the server functions may reach. Open **SQL Editor** and check the result:

```sql
select
  (select count(*) from pg_tables where schemaname = 'public') as tables,                          -- 36
  (select count(*) from pg_tables where schemaname = 'public' and not rowsecurity) as unprotected, -- 0
  has_table_privilege('anon', 'public.patients', 'select') as visitors_can_read,                   -- false
  has_table_privilege('authenticated', 'public.patients', 'select') as staff_can_read,             -- true
  has_schema_privilege('service_role', 'private', 'usage') as payments_can_be_recorded,            -- true
  (select count(*) from cron.job where jobname in ('dantara-reminders', 'dantara-recalls')) as jobs; -- 2
```

If `jobs` is 0, `pg_cron` was switched on too late. Switch it on and run:

```sql
select cron.schedule('dantara-reminders', '*/10 * * * *', 'select private.queue_due_reminders(now())');
select cron.schedule('dantara-recalls', '30 3 * * *', 'select private.queue_due_recalls(current_date)'); -- 09:00 IST
```

## 4. Configure sign-in

In the Supabase dashboard, under **Authentication**:

| Setting | Value | Why |
|---|---|---|
| Email sign-in | On | Staff use email and password |
| **Confirm email** | **On. Never switch it off.** | Otherwise anyone can claim an invited person's address |
| New sign-ups | On | Invited staff create their own account |
| Minimum password length | 8 or more | Matches the app |
| Multi-factor: authenticator app (TOTP) | On (enroll and verify) | Two-step sign-in for staff |
| Leaked password check | On, if your plan has it | Blocks known stolen passwords |
| Site URL | `https://app.example.in` | Where confirmation links lead |
| Redirect URLs | Both of your web addresses | |
| Custom SMTP | Your email provider | Without it, staff receive no emails |

In **Email templates → Reset password**, put `{{ .Token }}` in the message. The app asks for that code; a link alone will not work. For example:

```html
<p>Your Dantara password reset code is <strong>{{ .Token }}</strong></p>
```

## 5. Set up the outside services

Keep every key from this step in a password manager. The clinic's owner enters them in the app in step 11. Each clinic has its own accounts: a second clinic never uses the first one's number or Razorpay account.

### WhatsApp (Meta)

1. In Meta Business, verify the business, create an app with **WhatsApp**, and add the clinic's phone number.
2. Create a **system user** with a permanent access token for WhatsApp messaging. The temporary token on the first screen expires within a day.
3. Note the **phone number ID** and the **app secret**. Dantara makes the webhook's verify token for you in step 11.
4. Submit the message templates for approval, each with the same name and wording as in the app under **Settings → WhatsApp and SMS messages**. The app writes `{{name}}`; WhatsApp numbers them `{{1}}`, `{{2}}` in order of first appearance.
5. Submit one **Authentication** template named `dantara_otp`, with a copy-code button, for one-time codes. Another name works too; enter it in step 11.

Template names and wording can be changed per clinic. To see them before the clinic exists, read [the default messages](../supabase/migrations/20261208000003_org_defaults.sql).

### Razorpay (optional)

1. Complete the account checks and create **live** API keys. Use test keys on a test system.
2. Make up a long random **webhook secret**. You will enter it at Razorpay and in the app in step 11.

### SMS through MSG91 (optional)

1. Register the clinic on a DLT portal with a 6-letter sender name, and register each message there.
2. Add the same messages in MSG91, writing `{{name}}` as `##name##`, and whitelist the patient website's address.
3. For one-time codes, add a template with the single variable `##otp##`, and note its template ID and your **auth key**.
4. Later, paste each MSG91 template ID into **Settings → WhatsApp and SMS messages**. A message without an ID is never sent by SMS.

## 6. Deploy the functions

Set the two secrets:

```sh
supabase secrets set \
  PATIENT_WEB_URL=https://patients.example.in \
  SCHEDULE_SECRET=...
```

`SCHEDULE_SECRET` is a password you make up for step 8. It needs at least 32 characters. Create one with `openssl rand -hex 32` and keep it in your password manager.

The WhatsApp, SMS and Razorpay keys are **not** set here. Each clinic's owner enters them in the app (step 11), and they are kept encrypted in Supabase Vault, which every Supabase project has.

Commands with secrets stay in your shell history. To avoid that, put them in a file outside the project and use `supabase secrets set --env-file PATH`.

```sh
supabase functions deploy payment-link payment-webhook whatsapp-send whatsapp-webhook patient-link
```

`supabase/config.toml` already says which functions check their callers themselves. Do not change those settings.

Meta and Razorpay are connected in step 11: each clinic has its own webhook address, which ends with the clinic's ID.

## 7. Publish the websites

```sh
SUPABASE_URL=https://YOUR-REF.supabase.co \
SUPABASE_PUBLISHABLE_KEY=sb_publishable_... \
scripts/build_web.sh
```

Use the **publishable** key only. Anyone can read what is in these files.

```sh
npx wrangler pages deploy apps/clinic/build/web --project-name YOUR-CLINIC-PROJECT
npx wrangler pages deploy apps/patient_web/build/web --project-name YOUR-PATIENT-PROJECT
```

Attach your two addresses in the hosting dashboard. Use separate addresses for the two sites.

**On another host**, set up these two things yourself:

- Every path must serve `index.html` (see `_redirects`). Otherwise patient links show "not found".
- Send the headers listed in `_headers`. They are part of the [security design](security.md#web-app-protection).

## 8. Schedule the messages

This sends queued messages every minute. It uses the `SCHEDULE_SECRET` from step 6, which can do nothing else. In the SQL Editor:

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

Delete the query from the SQL Editor afterwards, so that the secret is not left in a saved snippet. After two minutes, check that the calls succeed. The status should be 200:

```sql
select status_code, content, created from net._http_response order by created desc limit 5;
```

## 9. Build the Android and Windows apps

**Android.** Create a signing key once. Back it up safely: if it is lost, you may be unable to update the app.

```sh
keytool -genkey -v -keystore ~/dantara-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias dantara
```

Create `apps/clinic/android/key.properties`, which Git ignores:

```properties
storeFile=/full/path/to/dantara-release.jks
storePassword=...
keyAlias=dantara
keyPassword=...
```

```sh
cd apps/clinic
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Use `flutter build apk` instead to install directly on a tablet. A separate business publishing its own app on Google Play also needs its own app ID; change `applicationId` in `apps/clinic/android/app/build.gradle.kts`.

**Windows.**

```sh
cd apps/clinic
flutter build windows --release \
  --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Copy the **whole** `build/windows/x64/runner/Release` folder to each computer, not only the `.exe`. Windows may warn about an unknown publisher unless you sign the app.

> If the app opens with the notice "Demo mode", it was built without the two `--dart-define` values.

## 10. Create the clinic

1. Open the staff website and choose **New here? Create an account**. Use the owner's email and open the confirmation link.
2. Sign in and fill in the clinic form. The **invoice prefix** is printed on every bill, so choose it with care. The form lists ten states. If yours is missing, choose any, then correct it in step 11 **before the first bill**.

## 11. Fill in the clinic settings

In the app, under **Settings**:

| Screen | Do this |
|---|---|
| Clinic details | Add the **address and phone number**. They print on every bill and prescription, and patients call this number. |
| Invoice series and GSTIN | Correct the state, add the GSTIN if registered, check the first invoice number |
| Chairs and opening hours | Add chairs, sessions, slot length and closed days |
| Procedure catalogue | Set **your own prices**; the built-in ones are examples. Have a CA confirm the GST setting of every item. |
| WhatsApp, SMS and payment accounts | Enter the keys from step 5. Then copy the **webhook address** shown under WhatsApp, with the **verify token**, into Meta → WhatsApp → Configuration, and subscribe to `messages`. Copy the address shown under Razorpay into Razorpay → Webhooks, with your webhook secret and the events `payment_link.paid`, `payment_link.expired` and `payment_link.cancelled`. Tick a language for codes only once Meta has approved the code template in it. Only an owner can do this. |
| WhatsApp and SMS messages | Switch off any message not yet approved. Add MSG91 template IDs if you use SMS. |
| Two-step sign-in | Set it up for yourself with **two phones**, then switch on **Require it for all staff**. [How it works](security.md#two-step-sign-in) |
| Staff and roles | Invite each person with their own email. Add dentists' registration numbers, which print on prescriptions. Only an owner can invite owners, dentists and assistants. |

Dantara does not email invitations. Tell each person to open the staff app, create an account **with the invited email** and confirm it. Invitations last 14 days. [The role table](security.md#who-can-do-what) shows what each role can do.

A dentist should check the after-care texts before patients see them. Telugu wording stays off until it is checked; see [Languages](../README.md#languages).

## 12. Check everything before opening

Use a made-up patient with **your own phone number**.

**Access**
- [ ] A front desk account cannot see visit notes, the chart or files
- [ ] A dentist can write and sign a note, and the signed note cannot be edited
- [ ] An account that was not invited sees only "Set up your clinic"
- [ ] A switched-off person can no longer open the clinic
- [ ] "Forgot password?" sends a code that works
- [ ] With two-step sign-in on, the password alone does not open the app, and a code from either phone does
- [ ] A new member is asked to set it up before seeing anything
- [ ] Resetting a test member lets them set it up again

**Daily work**
- [ ] Register a patient with consent, book a visit, and move it through to completed
- [ ] Upload and open an X-ray
- [ ] Print a prescription and a bill; check the name, address, registration number, GSTIN and numbering

**Messages**
- [ ] The booking confirmation arrives on WhatsApp and its link opens
- [ ] A plan link asks for a code, the code arrives, and the plan can be accepted
- [ ] If you use SMS: a message to a number without WhatsApp arrives by SMS
- [ ] Last of all: replying STOP stops further messages. That number then gets no more messages from this clinic.

**Payments** (a small real amount on a live system)
- [ ] Pay a link. **The bill shows as paid within a minute** and the receipt arrives.
- [ ] Refund it at Razorpay and record the refund in Dantara
- [ ] Close the day and compare with Razorpay

**Devices**
- [ ] Turn off the internet, change an appointment's status, reconnect, and see it sent
- [ ] Sign out, sign in as someone else, and see none of the earlier person's data

**Recovery**
- [ ] A backup exists and has been restored once into a test project

Then remove the test data by creating the real clinic in a fresh project, or mark the test patient clearly. The app cannot delete patients.

---

## Backups

| What | How |
|---|---|
| Database | Supabase makes daily backups on paid plans and keeps them for 7 days on Pro. Point-in-time recovery is a paid extra; consider it, because a daily backup can lose a day's work. |
| **X-rays, photos and signatures** | **Not in database backups.** Copy the `clinical` bucket separately on a schedule, encrypted, to storage in India. |
| Settings | Keep a list of secrets in a password manager, and dashboard settings in writing |
| Android signing key | Two offline copies |

Test a restore every six months. After restoring into another project, switch off its `cron` jobs at once so that it does not message real patients.

## Updating an existing system

Update in this order. New app versions may need new database rules.

1. Read the changes and take a backup.
2. Try the update on the test project.
3. `supabase db push`. Then run the check from step 3.
4. `supabase functions deploy …`
5. Publish the websites, then the Android and Windows apps.
6. Repeat the key checks from step 12.

**If you use Razorpay:** until `20270302000001_api_permissions.sql` is applied, online payments are not recorded and the bills stay due. After applying it, open the webhook log at Razorpay and resend the failed events. Then compare Razorpay's payment list with the bills.

**If you add a table:** Supabase no longer gives the apps access to new tables automatically. The migration that creates the table must also grant access, as `20270302000001_api_permissions.sql` does.

Migrations cannot be undone automatically. To go back, restore the backup or write a new migration.

## Switching to the new Supabase keys

For a system that still uses the older `anon` and `service_role` keys. Supabase plans to retire them in early 2027. The functions accept both kinds, so nothing stops working during the switch. **Keep this order.**

1. In Supabase, open **Settings → API Keys**. If you see **Create new API keys**, select it. The older keys keep working.
2. Set `SCHEDULE_SECRET` and deploy all five functions (step 6). They use the new keys from now on, and still accept the old schedule.
3. Move the schedule to its own secret. The second command replaces the existing schedule:

   ```sql
   select vault.create_secret('YOUR-SCHEDULE-SECRET', 'schedule_secret');

   select cron.schedule('dantara-whatsapp-send', '* * * * *', $$
     select net.http_post(
       url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/whatsapp-send',
       headers := jsonb_build_object('x-schedule-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'schedule_secret'))
     )
   $$);
   ```

   Delete the query from the SQL Editor afterwards. After two minutes, run step 8's status query. New rows should show 200.
4. If the websites or apps were built with an `eyJ…` key, build them again with the publishable key (steps 7 and 9). Install the new version on **every** phone and computer, or it stops working at step 6.
5. Test a staff sign-in, a patient link with its code, a WhatsApp message and a Razorpay link.
6. Under **Settings → API Keys**, deactivate the older keys. If something stops, activate them again and find what still uses them.
7. After a week without problems, delete the old key from Vault: `delete from vault.secrets where name = 'service_role_key';`

## Rotating secrets

| Secret | Steps |
|---|---|
| WhatsApp token, MSG91 key | Create the new one, enter it in **Settings → WhatsApp, SMS and payment accounts**, test, delete the old one |
| WhatsApp app secret | Reset it at Meta and enter it in the app at once. Incoming updates fail in between. |
| Razorpay key | Generate a new one at Razorpay, enter the key ID and key secret together, test a link |
| Razorpay webhook secret | Change it at Razorpay and in the app together |
| Secret key | Create a new one in Supabase. Check one patient link and one payment link, then delete the old key. |
| Schedule secret | Set the new `SCHEDULE_SECRET`. Put the same value in Vault: find the ID with `select id, name from vault.secrets;`, then `select vault.update_secret('ID', 'NEW-SECRET');`. Messages wait in between. Check step 8's status query. |
| Staff password | "Forgot password?" in the app |

## If the only owner loses their phone

Another owner can normally reset it in **Settings → Two-step sign-in**. If there is no other owner, and no second phone, the Supabase project's administrator does it. First make sure, by phone or in person, that the request really comes from the owner. Then run in the SQL editor:

```sql
delete from auth.mfa_factors where user_id = (select id from auth.users where email = 'owner@example.in');
delete from auth.sessions where user_id = (select id from auth.users where email = 'owner@example.in');
```

The owner signs in with the password and sets up two-step sign-in again at once. Write down who asked and when, because the audit log does not record this.

## Problems and fixes

| What you see | Likely cause | Fix |
|---|---|---|
| "permission denied for table …" | Not all migrations are applied, or a new table has no `grant` | Run `supabase db push`, then the check in step 3 |
| "Demo mode" at the top | Built without the Supabase values | Build again (step 7 or 9) |
| Staff receive no emails | No custom SMTP | Step 4 |
| The reset email has a link, not a code | `{{ .Token }}` is missing | Step 4 |
| An invited person sees "Set up your clinic" | Different email, not confirmed, or the invitation expired | Check the address, then invite again |
| The code from the authenticator app is refused | The phone's clock is wrong | Set the phone's time to automatic |
| Setting up two-step sign-in fails | It is switched off in Supabase | Step 4 |
| Messages stay "queued" | The schedule is missing or the key is wrong | Run step 8's status query. 403 means the secret in Vault differs from `SCHEDULE_SECRET`, or is shorter than 32 characters. |
| Messages are "skipped" | No consent, or the patient replied STOP | This is correct. Ask the patient. |
| Messages "failed" | Template not approved, or its wording differs | Compare the name, wording and language at Meta |
| Patient link shows "not found" | The host does not serve `index.html` for every path | Step 7 |
| Patient receives no code | No WhatsApp account, or the code template is not approved in that language | **Settings → WhatsApp, SMS and payment accounts**: check the account and untick that language |
| Messages "failed" with "has not added its whatsapp account" | The clinic has not entered its WhatsApp keys | Step 11 |
| "This clinic has not added its Razorpay account" | No Razorpay keys entered | Step 11 |
| Paid online but still shown as due | Webhook failing | Check Razorpay's webhook log. 404: the address lacks the clinic's ID; copy it again from the app. 401: the webhook secret differs from the one in the app. 500: run `supabase db push`, then resend the event. |
| A blank page after publishing | The host blocks needed files or changes the headers | Compare with `_headers` |
| Windows build fails on `atlstr.h` | C++ ATL is missing | Add it in the Visual Studio Installer |

Logs: Supabase dashboard → **Edge Functions → Logs**, **Database → Logs** and **Authentication → Logs**. Message errors also appear in the app under **Settings → WhatsApp and SMS messages**.

## All settings in one place

**Build values** (`--dart-define`, in all apps)

| Name | Required | Example |
|---|---|---|
| `SUPABASE_URL` | Yes, or the app runs as a demo | `https://YOUR-REF.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | Yes, or the app runs as a demo | `sb_publishable_…` |

**Function secrets** (`supabase secrets set`)

| Name | Required for | If missing |
|---|---|---|
| `PATIENT_WEB_URL` | Every message with a link | Those messages fail |
| `SCHEDULE_SECRET` | Sending queued messages (step 8) | Messages stay "queued" |

**Each clinic's accounts** (in the app: **Settings → WhatsApp, SMS and payment accounts**, owners only)

| Account | Needed for | If missing |
|---|---|---|
| WhatsApp: phone number ID, access token, app secret | Messages, codes, delivery status, STOP and replies | WhatsApp messages fail and go by SMS if it is set up; updates are refused, **including STOP** |
| WhatsApp: code template name and approved languages | One-time codes | Uses `dantara_otp`, in English |
| SMS: MSG91 auth key | SMS | No SMS |
| SMS: template ID for codes | Codes by SMS | Codes go by WhatsApp only |
| Razorpay: key ID, key secret, webhook secret | Payment links, recording payments | Links cannot be made; patients are asked to pay at the clinic |

The old function secrets `WHATSAPP_…`, `RAZORPAY_…` and `MSG91_…` are no longer read. Delete them with `supabase secrets unset` once each clinic has entered its accounts.

Supabase supplies `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEYS` and `SUPABASE_SECRET_KEYS` to the functions, and the older `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY` while they exist. Do not set them.

**Vault entries:** `project_url`, `schedule_secret` (older systems: `service_role_key`), and one `clinic_account_…` per clinic and account, written by the app. Do not edit those by hand.

**Supabase references:** [table access change](https://supabase.com/changelog/45329-breaking-change-tables-not-exposed-to-data-and-graphql-api-automatically) · [API keys](https://supabase.com/docs/guides/getting-started/migrating-to-new-api-keys) · [email sending](https://supabase.com/docs/guides/auth/auth-smtp) · [backups](https://supabase.com/docs/guides/platform/backups) · [scheduling](https://supabase.com/docs/guides/functions/schedule-functions)
