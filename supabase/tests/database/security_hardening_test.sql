-- pgTAP tests: records stay within one clinic, who gives clinical access, what
-- staff can put in a message, plan decisions, one-time code limits, files.
begin;
create extension if not exists pgtap with schema extensions;
select plan(47);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000d1', 'owner@test.local', now()),
  ('00000000-0000-0000-0000-0000000000d2', 'dentist@test.local', now()),
  ('00000000-0000-0000-0000-0000000000d4', 'manager@test.local', now()),
  ('00000000-0000-0000-0000-0000000000d5', 'front@test.local', now()),
  ('00000000-0000-0000-0000-0000000000d9', 'other-owner@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated, service_role;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated')::text, true)
$$;

-- Another clinic, with a patient and a plan.
set local role authenticated;
select pg_temp.become('d9');
insert into ctx values ('other', public.create_organization('Other', 'Main', '33', 'OTH', 'Dr X'));
insert into public.patients (org_id, full_name, phone) values (pg_temp.id('other'), 'Other Patient', '9000000009');
insert into ctx select 'other_patient', id from public.patients;
insert into ctx select 'other_branch', id from public.branches;
insert into public.treatment_plans (org_id, branch_id, patient_id)
  values (pg_temp.id('other'), pg_temp.id('other_branch'), pg_temp.id('other_patient'));
insert into ctx select 'other_plan', id from public.treatment_plans;

select pg_temp.become('d1');
insert into ctx values ('org', public.create_organization('Clinic D', 'Main', '29', 'DMN', 'Dr Owner'));
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
insert into ctx select 'chair', id from public.chairs where org_id = pg_temp.id('org');
reset role;
insert into public.staff_members (org_id, user_id, display_name, role)
select pg_temp.id('org'), ('00000000-0000-0000-0000-0000000000' || u)::uuid, r, r
  from (values ('d2', 'dentist'), ('d4', 'manager'), ('d5', 'front_desk')) s (u, r);
insert into ctx select role, id from public.staff_members where org_id = pg_temp.id('org');

-- ---------------------------------------------------------------------------
-- Same clinic
-- ---------------------------------------------------------------------------
select is_empty($$
  select c.conrelid::regclass::text, c.conname::text from pg_constraint c
   where c.contype = 'f' and c.connamespace = 'public'::regnamespace and cardinality(c.conkey) = 1
     and exists (select 1 from pg_attribute where attrelid = c.conrelid and attname = 'org_id')
     and exists (select 1 from pg_attribute where attrelid = c.confrelid and attname = 'org_id')$$,
  'every link between clinic records also compares the clinic');

set local role authenticated;
select pg_temp.become('d5');
insert into public.patients (org_id, full_name, phone)
  values (pg_temp.id('org'), 'Asha Rao', '9876543210'), (pg_temp.id('org'), 'Ravi K', '9812345670');
insert into ctx select 'patient', id from public.patients where full_name = 'Asha Rao';
insert into ctx select 'patient2', id from public.patients where full_name = 'Ravi K';
select throws_ok($$insert into public.medical_alerts (org_id, patient_id, kind, description)
  values (pg_temp.id('org'), pg_temp.id('other_patient'), 'allergy', 'x')$$, '23503', null,
  'an alert cannot be attached to another clinic''s patient');
select throws_ok($$insert into public.appointments (org_id, branch_id, patient_id, starts_at, ends_at)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('other_patient'), now(), now() + interval '15 min')$$, '23503', null,
  'nor an appointment');
select throws_ok($$insert into public.appointments (org_id, branch_id, patient_id, starts_at, ends_at)
  values (pg_temp.id('org'), pg_temp.id('other_branch'), pg_temp.id('patient'), now(), now() + interval '15 min')$$, '23503', null,
  'nor can it use another clinic''s branch');
select lives_ok($$insert into public.appointments (org_id, branch_id, patient_id, chair_id, dentist_id, procedure_id, starts_at, ends_at)
  select pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'), pg_temp.id('chair'), pg_temp.id('dentist'),
         (select id from public.procedures where org_id = pg_temp.id('org') and code = 'RCT'), now() + interval '2 days', now() + interval '2 days 1 hour'$$,
  'the clinic''s own records link as before');
insert into ctx select 'appt', id from public.appointments;
select lives_ok($$insert into public.waitlist (org_id, branch_id, patient_id)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'))$$, 'optional links can still be empty');

select pg_temp.become('d2');
select throws_ok($$insert into public.attachments (org_id, patient_id, kind, storage_path)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'iopa', pg_temp.id('other') || '/' || pg_temp.id('other_patient') || '/a.png')$$,
  '23514', null, 'a file record cannot name another clinic''s file');

-- ---------------------------------------------------------------------------
-- Who gives clinical access
-- ---------------------------------------------------------------------------
create function pg_temp.invite(p_email text, p_role text) returns void language sql as $$
  insert into public.staff_invites (org_id, email, display_name, role) values (pg_temp.id('org'), p_email, 'X', p_role)
$$;
select pg_temp.become('d4');
select throws_ok($$select pg_temp.invite('me2@test.local', 'dentist')$$, '42501', null, 'a manager cannot invite a dentist');
select throws_ok($$select pg_temp.invite('me2@test.local', 'assistant')$$, '42501', null, 'nor an assistant');
select throws_ok($$select pg_temp.invite('me2@test.local', 'owner')$$, '42501', null, 'nor an owner');
select lives_ok($$select pg_temp.invite('desk2@test.local', 'front_desk')$$, 'but can invite the front desk');
select throws_ok($$update public.staff_invites set role = 'dentist' where email = 'desk2@test.local'$$, '42501', null,
  'and cannot change that invitation into a dentist''s');
select throws_ok($$insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000d9', 'X', 'front_desk')$$, '42501', null,
  'nobody joins without an invitation');
select throws_ok($$update public.staff_members set role = 'assistant' where id = pg_temp.id('front_desk')$$, '42501',
  'Only an owner can give access to clinical records.', 'a manager cannot promote someone to a clinical role');
select lives_ok($$update public.staff_members set display_name = 'Dr Anu' where id = pg_temp.id('dentist')$$,
  'a manager can correct a dentist''s details');
select lives_ok($$update public.staff_members set active = false where id = pg_temp.id('dentist')$$, 'and switch a dentist off');
select throws_ok($$update public.staff_members set active = true where id = pg_temp.id('dentist')$$, '42501', null,
  'but only an owner switches them on again');
select pg_temp.become('d1');
select lives_ok($$update public.staff_members set active = true where id = pg_temp.id('dentist')$$, 'the owner does');
select lives_ok($$select pg_temp.invite('anu@test.local', 'dentist')$$, 'and invites dentists');
select pg_temp.become('d4');
select lives_ok($$update public.staff_invites set revoked_at = now() where email = 'anu@test.local'$$, 'a manager can revoke an invitation');
select throws_ok($$update public.staff_invites set revoked_at = null where email = 'anu@test.local'$$, '42501', null,
  'which cannot be undone');

-- ---------------------------------------------------------------------------
-- Plan decisions
-- ---------------------------------------------------------------------------
select pg_temp.become('d2');
insert into public.treatment_plans (org_id, branch_id, patient_id)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'));
insert into ctx select 'plan', id from public.treatment_plans where org_id = pg_temp.id('org');
insert into public.plan_items (org_id, plan_id, procedure_code, description, price_paise)
  values (pg_temp.id('org'), pg_temp.id('plan'), 'RCT', 'Root canal', 600000);
insert into ctx select 'item', id from public.plan_items where org_id = pg_temp.id('org');
select throws_ok($$insert into public.treatment_plan_versions (org_id, plan_id, version, snapshot, total_paise)
  values (pg_temp.id('org'), pg_temp.id('plan'), 1, '{}', 1)$$, '42501', null, 'a plan version cannot be written directly');
select is(public.present_plan(pg_temp.id('plan'), jsonb_build_object('plan', jsonb_build_object('plan_discount_paise', 0, 'items',
    jsonb_build_array(jsonb_build_object('id', pg_temp.id('item'), 'price_paise', 600000, 'discount_paise', 0, 'gst_rate_bps', 0,
      'status', 'planned', 'phase', 1)))), 600000), 1, 'presenting the plan writes it');
select pg_temp.become('d5');
select throws_ok($$insert into public.plan_acceptances (org_id, plan_id, version, accepted_item_ids, channel, signed_name)
  values (pg_temp.id('org'), pg_temp.id('plan'), 1, '{}', 'in_clinic', 'Forged')$$, '42501', null,
  'a decision cannot be written directly');
create function pg_temp.decide(p_file text) returns text language sql as $$
  select public.record_plan_decision(pg_temp.id('plan'), 1, '{}', array[pg_temp.id('item')], 'Asha Rao',
    pg_temp.id('org') || '/' || pg_temp.id('patient') || '/' || p_file, 'v1', repeat('a', 64))
$$;
select throws_ok($$select pg_temp.decide('xray.png')$$, '23514', null, 'another file cannot be passed off as the signature');
select is(pg_temp.decide('sign.svg'), 'accepted', 'a signed decision is recorded');

-- ---------------------------------------------------------------------------
-- Messages
-- ---------------------------------------------------------------------------
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'whatsapp_messages', 'v2', 'x', 'in_clinic');
reset role;
select is((select count(*)::int from pg_proc where proname = 'queue_message' and pronamespace = 'public'::regnamespace), 1,
  'there is one way for staff to queue a message');
insert into public.recalls (org_id, patient_id, reason, due_date) values (pg_temp.id('org'), pg_temp.id('patient'), 'cleaning', current_date);
insert into ctx select 'recall', id from public.recalls where org_id = pg_temp.id('org');
set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';
insert into public.payments (org_id, branch_id, patient_id, amount_paise, method, status, gateway, gateway_ref, payment_url)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'), 50000, 'payment_link', 'pending', 'razorpay', 'plink_1', 'https://rzp.io/i/real');
insert into ctx select 'payment', id from public.payments where org_id = pg_temp.id('org');

set local role authenticated;
select pg_temp.become('d5');
select is((public.queue_message(pg_temp.id('patient'), 'payment_link', 'payment', pg_temp.id('payment'))).vars,
  '{"link": "https://rzp.io/i/real"}'::jsonb, 'a payment message carries the link Razorpay gave');
select is((public.queue_message(pg_temp.id('patient'), 'post_op', 'appointment', pg_temp.id('appt'))).vars ->> 'procedure',
  (select name from public.procedures where org_id = pg_temp.id('org') and code = 'RCT'), 'after-care names the treatment of that visit');
select is((public.queue_message(pg_temp.id('patient'), 'recall', 'recall', pg_temp.id('recall'))).vars ->> 'reason', 'cleaning',
  'a recall gives its own reason');
select throws_ok($$select public.queue_message(pg_temp.id('patient2'), 'plan_share', 'treatment_plan', pg_temp.id('plan'))$$, '42501', null,
  'a plan is not sent to a different patient');
select throws_ok($$select public.queue_message(pg_temp.id('patient'), 'plan_share', 'treatment_plan', pg_temp.id('other_plan'))$$, '42501', null,
  'nor another clinic''s plan to this one');
select throws_ok($$select public.queue_message(pg_temp.id('patient2'), 'plan_share', null, pg_temp.id('plan'))$$, '22000', null,
  'nor by leaving out what it is');
select throws_ok($$select public.queue_message(pg_temp.id('patient'), 'payment_link')$$, '22000', 'There is no open payment link to send.',
  'a payment message needs an open link');

-- ---------------------------------------------------------------------------
-- One-time codes
-- ---------------------------------------------------------------------------
select throws_ok($$select public.check_link_code('link', 'x')$$, '42501', null, 'staff cannot check codes');
select throws_ok($$select public.start_link_code('link', 'x')$$, '42501', null, 'nor set one');
set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';
insert into public.patient_access_tokens (org_id, patient_id, purpose, entity_id, token_sha256, expires_at)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'plan', pg_temp.id('plan'), 'link', now() + interval '7 days'),
         (pg_temp.id('org'), pg_temp.id('patient'), 'payment', pg_temp.id('patient'), 'pay', now() + interval '7 days');
-- now() stands still in a test, so time passes by moving the link's own times back.
create function pg_temp.later(p interval) returns void language sql as $$
  update public.patient_access_tokens set otp_expires_at = otp_expires_at - p, otp_day_start = otp_day_start - p
$$;
create function pg_temp.tries(p_code text, p_times int) returns text language sql volatile as $$
  select string_agg(public.check_link_code('link', p_code), ' ') from generate_series(1, p_times) n
$$;
select is(public.check_link_code('link', 'right'), 'none', 'a code must be asked for first');
select is(public.start_link_code('link', 'right') || ' ' || public.start_link_code('link', 'right'), 'ok wait', 'one code a minute');
select is(pg_temp.tries('bad', 6), 'wrong wrong wrong wrong wrong locked', 'five tries per code');
select is(public.check_link_code('link', 'right'), 'locked', 'after which even the right code is refused');
select pg_temp.later('2 minutes');
select is(public.start_link_code('link', 'right') || ' ' || pg_temp.tries('bad', 6), 'ok wrong wrong wrong wrong wrong limit',
  'a new code gives five more, up to ten wrong tries a day');
select pg_temp.later('2 minutes');
select is(public.start_link_code('link', 'right') || ' ' || public.check_link_code('link', 'right'), 'limit limit',
  'then the link is closed to codes for the day');
select pg_temp.later('24 hours');
select is(public.start_link_code('link', 'right') || ' ' || public.check_link_code('link', 'right'), 'ok ok', 'the next day it works again');
select isnt((select otp_verified_at from public.patient_access_tokens where token_sha256 = 'link'), null, 'and the page is unlocked');
select throws_ok($$select public.start_link_code('pay', 'x')$$, '42501', null, 'links that need no code do not take one');
create function pg_temp.codes() returns text language plpgsql as $$
declare v text := '';
begin
  for i in 1..5 loop perform pg_temp.later('2 minutes'); v := v || public.start_link_code('link', 'c') || ' '; end loop;
  return v;
end $$;
select is(pg_temp.codes(), 'ok ok ok ok limit ', 'five codes a day');

-- ---------------------------------------------------------------------------
-- Files
-- ---------------------------------------------------------------------------
reset role;
select results_eq($$select file_size_limit, public, 'image/jpeg' = any (allowed_mime_types), 'text/html' = any (allowed_mime_types)
    from storage.buckets where id = 'clinical'$$, $$values (26214400::bigint, false, true, false)$$,
  'the file store limits size and type itself');

select * from finish();
rollback;
