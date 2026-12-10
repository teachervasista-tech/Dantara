-- Pilot / local development data. Loaded by `supabase db reset` (local only;
-- never run against production). Dates are relative to today in IST, so the
-- Today screen always has a realistic day on it.
--
-- Sign in locally with email OTP as any of these (codes arrive in the local
-- mail catcher at http://127.0.0.1:54324):
--   owner@dantara.test      Dr. Meera Iyer (owner, dentist)
--   dentist@dantara.test    Dr. Arjun Shetty (dentist)
--   desk@dantara.test       Lakshmi N (front desk)
--   assistant@dantara.test  Ramesh K (invited as assistant; joins on first sign-in)
-- All names and phone numbers below are made up.

-- ----------------------------------------------------------------- users
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change)
-- Every made-up account signs in with the password dantara-demo.
select '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated', u.email,
       extensions.crypt('dantara-demo', extensions.gen_salt('bf')), now(),
       '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''
from (values
  ('5eed0000-0000-0000-0000-000000000001'::uuid, 'owner@dantara.test'),
  ('5eed0000-0000-0000-0000-000000000002'::uuid, 'dentist@dantara.test'),
  ('5eed0000-0000-0000-0000-000000000003'::uuid, 'desk@dantara.test')
) as u(id, email);

insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
select gen_random_uuid(), id, id::text, jsonb_build_object('sub', id::text, 'email', email, 'email_verified', true),
       'email', now(), now(), now()
from auth.users where email like '%@dantara.test';

-- ------------------------------------------------------------- the clinic
-- Onboard exactly as the app does, as the owner.
select set_config('request.jwt.claims', '{"sub":"5eed0000-0000-0000-0000-000000000001","role":"authenticated"}', false);
select public.create_organization('Smile Care Dental', 'Indiranagar', '29', 'IND', 'Dr. Meera Iyer');

create temp table seed (k text primary key, v uuid);
insert into seed select 'org', id from public.organizations where name = 'Smile Care Dental';
insert into seed select 'branch', id from public.branches where org_id = (select v from seed where k = 'org');
insert into seed select 'chair1', id from public.chairs where branch_id = (select v from seed where k = 'branch');

create function pg_temp.s(key text) returns uuid language sql as $$ select v from seed where k = key $$;
-- A time on a day relative to today, in IST.
create function pg_temp.ist(days int, t time) returns timestamptz language sql as $$
  select (((now() at time zone 'Asia/Kolkata')::date + days) + t) at time zone 'Asia/Kolkata'
$$;
create function pg_temp.proc(code text) returns uuid language sql as $$
  select id from public.procedures where org_id = pg_temp.s('org') and procedures.code = proc.code
$$;

update public.staff_members set registration_number = 'KSDC-A-10421'
  where user_id = '5eed0000-0000-0000-0000-000000000001';
insert into public.staff_members (org_id, user_id, display_name, role, registration_number) values
  (pg_temp.s('org'), '5eed0000-0000-0000-0000-000000000002', 'Dr. Arjun Shetty', 'dentist', 'KSDC-A-11873'),
  (pg_temp.s('org'), '5eed0000-0000-0000-0000-000000000003', 'Lakshmi N', 'front_desk', null);
insert into seed select 'meera', id from public.staff_members where user_id = '5eed0000-0000-0000-0000-000000000001';
insert into seed select 'arjun', id from public.staff_members where user_id = '5eed0000-0000-0000-0000-000000000002';

insert into public.chairs (org_id, branch_id, name) values (pg_temp.s('org'), pg_temp.s('branch'), 'Chair 2');

-- An assistant who has been invited but not signed in yet: sign in as
-- assistant@dantara.test to see joining by invitation.
insert into public.staff_invites (org_id, email, display_name, role, invited_by)
values (pg_temp.s('org'), 'assistant@dantara.test', 'Ramesh K', 'assistant', pg_temp.s('meera'));
insert into seed select 'chair2', id from public.chairs where branch_id = pg_temp.s('branch') and name = 'Chair 2';

-- ---------------------------------------------------------------- patients
insert into public.patients (org_id, home_branch_id, full_name, phone, gender, age_years_at_registration, date_of_birth, state_code)
values
  (pg_temp.s('org'), pg_temp.s('branch'), 'Asha Rao',        '9000000001', 'female', null, '1992-03-14', '29'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Vikram Nair',     '9000000002', 'male',   45,   null,         '29'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Priya Menon',     '9000000003', 'female', 28,   null,         '29'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Rahul Sharma',    '9000000004', 'male',   52,   null,         '29'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Fatima Shaikh',   '9000000005', 'female', 39,   null,         '29'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Karthik Reddy',   '9000000006', 'male',   null, '2018-07-02', '29'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Sunita Patil',    '9000000007', 'female', 61,   null,         '27'),
  (pg_temp.s('org'), pg_temp.s('branch'), 'Joseph D''Souza', '9000000008', 'male',   30,   null,         '29');

insert into seed select lower(split_part(full_name, ' ', 1)), id from public.patients where org_id = pg_temp.s('org');

-- Everyone agreed to data processing; all but Rahul to WhatsApp messages.
-- The text hash marks these as seed consents, not a real signed text.
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel, captured_by)
select pg_temp.s('org'), p.id, c.purpose, 'v1', encode(sha256(('seed:' || c.purpose)::bytea), 'hex'), 'in_clinic', pg_temp.s('meera')
from public.patients p
cross join (values ('data_processing'), ('whatsapp_messages')) as c(purpose)
where p.org_id = pg_temp.s('org') and not (c.purpose = 'whatsapp_messages' and p.full_name = 'Rahul Sharma');

insert into public.medical_alerts (org_id, patient_id, kind, description, severity)
select pg_temp.s('org'), pg_temp.s('sunita'), 'condition', 'Type 2 diabetes, on metformin', 'medium'
union all
select pg_temp.s('org'), pg_temp.s('vikram'), 'allergy', 'Penicillin', 'high';

-- ------------------------------------------------------------ appointments
create temp table seed_appt (
  patient text, chair text, dentist text, code text, d int, t time, minutes int, outcome text, source text
);
insert into seed_appt values
  -- Last week
  ('asha',    'chair1', 'meera', 'CONS', -6, '10:00', 15, 'completed', 'phone'),
  ('vikram',  'chair1', 'meera', 'IOPA', -6, '11:00', 10, 'completed', 'staff'),
  ('joseph',  'chair2', 'arjun', 'SCL',  -5, '17:00', 30, 'completed', 'whatsapp'),
  ('rahul',   'chair2', 'arjun', 'CONS', -4, '12:00', 15, 'no_show',   'phone'),
  ('priya',   'chair1', 'meera', 'GIC',  -3, '16:00', 30, 'completed', 'staff'),
  ('fatima',  'chair2', 'arjun', 'CONS', -2, '10:30', 15, 'cancelled', 'phone'),
  ('sunita',  'chair1', 'meera', 'CONS', -1, '11:00', 15, 'completed', 'walk_in'),
  ('karthik', 'chair2', 'arjun', 'FLU',  -1, '17:30', 15, 'completed', 'staff'),
  -- Today
  ('asha',    'chair1', 'meera', 'RCT',   0, '09:30', 60, 'completed', 'staff'),
  ('vikram',  'chair1', 'meera', 'SCL',   0, '10:45', 30, 'in_chair',  'phone'),
  ('priya',   'chair1', 'meera', 'CONS',  0, '11:30', 15, 'arrived',   'walk_in'),
  ('rahul',   'chair1', 'meera', 'CMP',   0, '15:00', 45, 'booked',    'phone'),
  ('fatima',  'chair2', 'arjun', 'EXT',   0, '10:00', 30, 'confirmed', 'whatsapp'),
  ('karthik', 'chair2', 'arjun', 'PULP',  0, '12:00', 45, 'booked',    'staff'),
  ('sunita',  'chair2', 'arjun', 'CD',    0, '16:00', 45, 'confirmed', 'staff'),
  -- Coming days
  ('joseph',  'chair1', 'meera', 'CMP',   1, '10:00', 45, 'confirmed', 'staff'),
  ('asha',    'chair1', 'meera', 'ZRC',   7, '11:00', 45, 'booked',    'staff'),
  ('priya',   'chair2', 'arjun', 'SCL',   2, '18:00', 30, 'booked',    'patient_link');

-- Insert at the status a real visit passes through, then move it on, so the
-- status-transition and recall triggers run as they do in the app.
insert into public.appointments (org_id, branch_id, patient_id, chair_id, dentist_id, procedure_id, starts_at, ends_at, status, source)
select pg_temp.s('org'), pg_temp.s('branch'), pg_temp.s(a.patient), pg_temp.s(a.chair), pg_temp.s(a.dentist), pg_temp.proc(a.code),
       pg_temp.ist(a.d, a.t), pg_temp.ist(a.d, a.t) + make_interval(mins => a.minutes),
       case when a.outcome in ('completed', 'in_chair') then 'arrived' else a.outcome end, a.source
from seed_appt a;

update public.appointments set status = 'in_chair'
where org_id = pg_temp.s('org') and status = 'arrived'
  and (patient_id, starts_at) in (
    select pg_temp.s(patient), pg_temp.ist(d, t) from seed_appt where outcome in ('completed', 'in_chair'));
update public.appointments set status = 'completed'
where org_id = pg_temp.s('org') and status = 'in_chair'
  and (patient_id, starts_at) in (select pg_temp.s(patient), pg_temp.ist(d, t) from seed_appt where outcome = 'completed');

-- One person on the waitlist for an earlier slot.
insert into public.waitlist (org_id, branch_id, patient_id, procedure_id, note)
values (pg_temp.s('org'), pg_temp.s('branch'), pg_temp.s('rahul'), pg_temp.proc('CMP'), 'Prefers mornings; can come at short notice');

-- -------------------------------------------------------- bills and payments
-- Asha's root canal today: billed, half paid by UPI (the rest is outstanding).
select public.issue_invoice(
  jsonb_build_object('branch_id', pg_temp.s('branch'), 'patient_id', pg_temp.s('asha'),
                     'invoice_date', (now() at time zone 'Asia/Kolkata')::date, 'supply_type', 'intra_state',
                     'taxable_paise', 600000, 'total_paise', 600000),
  jsonb_build_array(jsonb_build_object('description', 'Root canal treatment — 36', 'sac_hsn', '999312',
                     'unit_price_paise', 600000, 'taxable_paise', 600000, 'total_paise', 600000)));
-- Joseph's scaling last week: billed and paid in cash.
select public.issue_invoice(
  jsonb_build_object('branch_id', pg_temp.s('branch'), 'patient_id', pg_temp.s('joseph'),
                     'invoice_date', (now() at time zone 'Asia/Kolkata')::date - 5, 'supply_type', 'intra_state',
                     'taxable_paise', 150000, 'total_paise', 150000),
  jsonb_build_array(jsonb_build_object('description', 'Scaling & polishing', 'sac_hsn', '999312',
                     'unit_price_paise', 150000, 'taxable_paise', 150000, 'total_paise', 150000)));

insert into public.payments (org_id, branch_id, patient_id, invoice_id, amount_paise, method, received_by, received_at)
select pg_temp.s('org'), pg_temp.s('branch'), i.patient_id, i.id,
       case when i.patient_id = pg_temp.s('asha') then 300000 else 150000 end,
       case when i.patient_id = pg_temp.s('asha') then 'upi' else 'cash' end,
       pg_temp.s('meera'),
       case when i.patient_id = pg_temp.s('asha') then pg_temp.ist(0, '10:40') else pg_temp.ist(-5, '17:40') end
from public.invoices i where i.org_id = pg_temp.s('org');

select set_config('request.jwt.claims', '', false);
