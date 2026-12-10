-- pgTAP tests: who reads clinical records, who signs, and consent withdrawal.
begin;
create extension if not exists pgtap with schema extensions;
select plan(40);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'owner@test.local'),
  ('00000000-0000-0000-0000-0000000000c2', 'dentist@test.local'),
  ('00000000-0000-0000-0000-0000000000c3', 'assistant@test.local'),
  ('00000000-0000-0000-0000-0000000000c4', 'manager@test.local'),
  ('00000000-0000-0000-0000-0000000000c5', 'front@test.local'),
  ('00000000-0000-0000-0000-0000000000c6', 'accounts@test.local'),
  ('00000000-0000-0000-0000-0000000000c9', 'other-owner@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated')::text, true)
$$;

set local role authenticated;
select pg_temp.become('c9');
insert into ctx values ('other', public.create_organization('Other', 'Main', '33', 'OTH', 'Dr X'));
select pg_temp.become('c1');
insert into ctx values ('org', public.create_organization('Clinic C', 'Main', '29', 'CMN', 'Dr Owner'));
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
insert into ctx select 'owner', id from public.staff_members where org_id = pg_temp.id('org');
reset role;
insert into public.staff_members (org_id, user_id, display_name, role)
select pg_temp.id('org'), ('00000000-0000-0000-0000-0000000000' || u)::uuid, r, r
  from (values ('c2', 'dentist'), ('c3', 'assistant'), ('c4', 'manager'), ('c5', 'front_desk'), ('c6', 'accountant')) s (u, r);
insert into ctx select role, id from public.staff_members where org_id = pg_temp.id('org') and role <> 'owner';

set local role authenticated;
select pg_temp.become('c5'); -- the front desk registers the patient
insert into public.patients (org_id, full_name, phone) values (pg_temp.id('org'), 'Asha Rao', '9876543210');
insert into ctx select 'patient', id from public.patients;
insert into public.medical_alerts (org_id, patient_id, kind, description)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'allergy', 'Penicillin');
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel, captured_by, granted_at)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'data_processing', 'v1', 'x', 'in_clinic', pg_temp.id('owner'), '2020-01-01'),
         (pg_temp.id('org'), pg_temp.id('patient'), 'whatsapp_messages', 'v2', 'x', 'in_clinic', null, now());
select results_eq($$select distinct captured_by, granted_at = now() from public.consents$$,
  $$select pg_temp.id('front_desk'), true$$, 'a consent names who recorded it and when, whatever was sent');

-- The assistant drafts a note and tries to sign it.
select pg_temp.become('c3');
insert into public.encounters (org_id, branch_id, patient_id, dentist_id, chief_complaint)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'), pg_temp.id('dentist'), 'Pain in 36');
insert into ctx select 'enc', id from public.encounters;
insert into public.tooth_findings (org_id, patient_id, tooth, condition) values (pg_temp.id('org'), pg_temp.id('patient'), 36, 'caries');
insert into public.attachments (org_id, patient_id, kind, storage_path)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'iopa', pg_temp.id('org') || '/' || pg_temp.id('patient') || '/xray.png');
insert into storage.objects (bucket_id, name) values ('clinical', pg_temp.id('org') || '/' || pg_temp.id('patient') || '/xray.png');
select lives_ok($$update public.encounters set notes = 'Deep caries'$$, 'an assistant can write a draft');
select throws_ok($$update public.encounters set signed_at = now()$$, '42501',
  'Only the treating dentist can sign this visit note.', 'an assistant cannot sign');
select throws_ok($$update public.encounters set dentist_id = pg_temp.id('assistant'), signed_at = now()$$, '42501',
  null, 'nor by naming themselves as the dentist');
select throws_ok($$insert into public.encounters (org_id, branch_id, patient_id, dentist_id, chief_complaint, signed_at)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'), pg_temp.id('dentist'), 'x', now())$$, '42501',
  null, 'nor by creating a note that is already signed');
select pg_temp.become('c1');
select throws_ok($$update public.encounters set signed_at = now()$$, '42501', null, 'the owner cannot sign for another dentist');

select pg_temp.become('c2');
update public.encounters set signed_at = '2020-01-01';
select is((select signed_at from public.encounters), now(), 'the treating dentist signs, at the server''s time');
insert into public.prescriptions (org_id, patient_id, encounter_id, prescribed_by)
  values (pg_temp.id('org'), pg_temp.id('patient'), pg_temp.id('enc'), pg_temp.id('owner'));
insert into public.prescription_items (org_id, prescription_id, drug) select org_id, id, 'Ibuprofen 400 mg' from public.prescriptions;
select is((select prescribed_by from public.prescriptions), pg_temp.id('dentist'), 'a prescription names the person who wrote it');
insert into public.encounter_addenda (org_id, encounter_id, patient_id, text, author_id)
  values (pg_temp.id('org'), pg_temp.id('enc'), pg_temp.id('patient'), 'Settled', pg_temp.id('owner'));
select is((select author_id from public.encounter_addenda), pg_temp.id('dentist'), 'so does an addendum');

-- Reading, role by role.
create function pg_temp.seen() returns text language sql stable as $$
  select concat_ws(' ', (select count(*) from public.encounters), (select count(*) from public.encounter_addenda),
    (select count(*) from public.tooth_findings), (select count(*) from public.prescriptions),
    (select count(*) from public.prescription_items), (select count(*) from public.attachments),
    (select count(*) from storage.objects))
$$;
select pg_temp.become('c1');
select is(pg_temp.seen(), '1 1 1 1 1 1 1', 'the owner reads clinical records');
select pg_temp.become('c2');
select is(pg_temp.seen(), '1 1 1 1 1 1 1', 'a dentist does');
select pg_temp.become('c3');
select is(pg_temp.seen(), '1 1 1 1 1 1 1', 'an assistant does');
select pg_temp.become('c4');
select is(pg_temp.seen(), '0 0 0 0 0 0 0', 'a manager does not');
select is((select count(*)::int from public.medical_alerts), 1, 'a manager sees alerts');
select pg_temp.become('c5');
select is(pg_temp.seen(), '0 0 0 0 0 0 0', 'the front desk does not');
select is((select count(*)::int from public.medical_alerts), 1, 'the front desk sees alerts');
select is((select count(*)::int from public.patients), 1, 'and the patient');
select pg_temp.become('c6');
select is(pg_temp.seen(), '0 0 0 0 0 0 0', 'an accountant does not');
select is((select count(*)::int from public.medical_alerts), 0, 'nor alerts');
select is((select count(*)::int from public.patients), 1, 'but sees the patient, for billing');
select pg_temp.become('c9');
select is(pg_temp.seen(), '0 0 0 0 0 0 0', 'another clinic''s owner sees nothing');

-- Signatures on accepted plans.
select pg_temp.become('c5');
select lives_ok($$insert into storage.objects (bucket_id, name)
  values ('clinical', pg_temp.id('org') || '/' || pg_temp.id('patient') || '/sign.svg')$$, 'the front desk can store a signature');
select throws_ok($$insert into storage.objects (bucket_id, name)
  values ('clinical', pg_temp.id('org') || '/' || pg_temp.id('patient') || '/photo.png')$$, '42501', null, 'but not other files');
select is((select count(*)::int from storage.objects), 0, 'a file that is not on a plan stays hidden');
reset role;
insert into public.treatment_plans (org_id, branch_id, patient_id) values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'));
insert into public.treatment_plan_versions (org_id, plan_id, version, snapshot, total_paise) select org_id, id, 1, '{}', 0 from public.treatment_plans;
insert into public.plan_acceptances (org_id, plan_id, version, selection, accepted_item_ids, channel, signed_name, signature_path)
  select org_id, id, 1, '{}', '{}', 'in_clinic', 'Asha Rao', org_id || '/' || patient_id || '/sign.svg' from public.treatment_plans;
set local role authenticated;
select pg_temp.become('c5');
select results_eq($$select name like '%/sign.svg' from storage.objects$$, array[true], 'the front desk reads the plan''s signature only');
select pg_temp.become('c4');
select lives_ok($$insert into storage.objects (bucket_id, name)
  values ('clinical', pg_temp.id('org') || '/' || pg_temp.id('patient') || '/sign2.svg')$$, 'a manager can store a signature too');
select pg_temp.become('c6');
select is((select count(*)::int from storage.objects), 1, 'an accountant can print the signed plan, and reads no other file');

-- Consent.
select pg_temp.become('c5');
select ok(private.whatsapp_allowed(pg_temp.id('patient')), 'messages are allowed before withdrawal');
select throws_ok($$update public.consents set version = 'v9'$$, '42501', 'a consent record can only be withdrawn', 'the wording version cannot be changed');
select throws_ok($$update public.consents set withdrawn_at = now(), text_sha256 = 'y'$$, '42501', null, 'not even while withdrawing');
update public.consents set withdrawn_at = '2020-01-01' where purpose = 'whatsapp_messages';
select is((select withdrawn_at from public.consents where purpose = 'whatsapp_messages'), now(), 'withdrawal is dated by the server');
select ok(not private.whatsapp_allowed(pg_temp.id('patient')) and not private.sms_allowed(pg_temp.id('patient')), 'messages stop');
select is((select count(*)::int from public.consents where purpose = 'data_processing' and withdrawn_at is null), 1,
  'stopping messages leaves the other consent');
select throws_ok($$update public.consents set withdrawn_at = null where purpose = 'whatsapp_messages'$$, '42501', null, 'a withdrawal cannot be undone');
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'whatsapp_messages', 'v2', 'x', 'in_clinic');
select ok(private.whatsapp_allowed(pg_temp.id('patient')), 'but the patient can agree again');
select pg_temp.become('c6');
update public.consents set withdrawn_at = now();
select is((select count(*)::int from public.consents where withdrawn_at is null), 2, 'an accountant cannot withdraw consent');
select pg_temp.become('c5');
update public.consents set withdrawn_at = now() where purpose = 'data_processing' and withdrawn_at is null;
select is((select count(*)::int from public.consents where withdrawn_at is null), 0, 'withdrawing the main consent also stops messages');
select is((select count(*)::int from public.consents), 3, 'and every record is kept');
reset role;
select throws_ok($$delete from public.consents$$, '42501', null, 'consent records cannot be deleted');
select is((select count(*)::int from public.audit_log where table_name = 'consents' and action = 'update'), 3, 'each withdrawal is in the audit log');

select * from finish();
rollback;
