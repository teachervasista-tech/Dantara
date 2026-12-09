-- pgTAP tests for week 3 clinical record rules.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000d1', 'owner-d@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic D', 'Jayanagar', '29', 'JYN', 'Dr D'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into ctx select 'staff', id from public.staff_members limit 1;
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Lakshmi S', '9811111111');
insert into ctx select 'patient', id from public.patients limit 1;

insert into public.encounters (org_id, branch_id, patient_id, dentist_id, chief_complaint)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
       (select v from ctx where k = 'staff'), 'Pain in 36';
insert into ctx select 'enc', id from public.encounters limit 1;

select lives_ok(
  format($$update public.encounters set notes = 'Deep caries 36', signed_at = now() where id = %L$$, (select v from ctx where k = 'enc')),
  'a draft can be completed and signed');
select throws_ok(
  format($$update public.encounters set notes = 'edited later' where id = %L$$, (select v from ctx where k = 'enc')),
  '42501', null, 'a signed note cannot be edited');
select lives_ok(
  format($$insert into public.encounter_addenda (org_id, encounter_id, patient_id, text) values (%L, %L, %L, 'Pain settled on review')$$,
    (select v from ctx where k = 'org'), (select v from ctx where k = 'enc'), (select v from ctx where k = 'patient')),
  'addenda can be added to a signed note');

insert into public.prescriptions (org_id, patient_id, encounter_id, prescribed_by)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'patient'), (select v from ctx where k = 'enc'), (select v from ctx where k = 'staff');
select throws_ok($$update public.prescriptions set notes = 'x'$$, '42501', null, 'prescriptions are immutable');

insert into public.tooth_findings (org_id, patient_id, tooth, surfaces, condition)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'patient'), 36, '{O}', 'caries';
select throws_ok($$update public.tooth_findings set tooth = 46$$, '42501', null, 'findings cannot be edited');
select lives_ok($$update public.tooth_findings set superseded_at = now()$$, 'findings can be superseded');
select throws_ok(
  format($$insert into public.attachments (org_id, patient_id, kind, storage_path) values (%L, %L, 'photo', 'elsewhere/x.jpg')$$,
    (select v from ctx where k = 'org'), (select v from ctx where k = 'patient')),
  '23514', null, 'attachment paths must be scoped to org and patient');

select * from finish();
rollback;
