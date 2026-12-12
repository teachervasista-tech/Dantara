-- pgTAP tests: opening, printing and saving files, and exporting reports, are
-- written to the audit log, and only by people who may see the thing used.
begin;
create extension if not exists pgtap with schema extensions;
select plan(23);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000f1', 'log-owner@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f2', 'log-dentist@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f3', 'log-desk@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f9', 'log-other@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated', 'aal', 'aal1')::text, true)
$$;
create function pg_temp.entries(p_action text, p_table text) returns int language sql as $$
  select count(*)::int from public.audit_log
   where org_id = pg_temp.id('org') and action = p_action and table_name = p_table
$$;

set local role authenticated;
select pg_temp.become('f9');
insert into ctx values ('other', public.create_organization('Other L', 'Main', '29', 'OTL', 'Dr X'));
select pg_temp.become('f1');
insert into ctx values ('org', public.create_organization('Clinic L', 'Main', '29', 'LOG', 'Dr Owner'));
reset role;
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
insert into ctx select 'other_branch', id from public.branches where org_id = pg_temp.id('other');
insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000f2', 'Dr Dentist', 'dentist'),
         (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000f3', 'Desk', 'front_desk');
insert into public.patients (org_id, full_name, phone) values (pg_temp.id('org'), 'Log Patient', '+919800000002');
insert into ctx select 'patient', id from public.patients where org_id = pg_temp.id('org');
insert into public.attachments (org_id, patient_id, kind, storage_path)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'iopa', pg_temp.id('org') || '/' || pg_temp.id('patient') || '/xray.jpg');
insert into ctx select 'file', id from public.attachments where org_id = pg_temp.id('org');
insert into public.prescriptions (org_id, patient_id) values (pg_temp.id('org'), pg_temp.id('patient'));
insert into ctx select 'rx', id from public.prescriptions where org_id = pg_temp.id('org');
insert into public.payments (org_id, branch_id, patient_id, amount_paise, method)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'), 50000, 'cash');
insert into ctx select 'payment', id from public.payments where org_id = pg_temp.id('org');
insert into public.treatment_plans (org_id, branch_id, patient_id)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'));
insert into ctx select 'plan', id from public.treatment_plans where org_id = pg_temp.id('org');

-- The dentist opens and saves an X-ray, and prints a prescription.
set local role authenticated;
select pg_temp.become('f2');
select lives_ok($$select public.log_file_use('view', 'attachments', pg_temp.id('file'))$$, 'opening a file is recorded');
select lives_ok($$select public.log_file_use('save', 'attachments', pg_temp.id('file'))$$, 'saving a copy is recorded');
select lives_ok($$select public.log_file_use('print', 'attachments', pg_temp.id('file'))$$, 'printing it is recorded');
select lives_ok($$select public.log_file_use('print', 'prescriptions', pg_temp.id('rx'))$$, 'printing a prescription is recorded');
select lives_ok($$select public.log_file_use('save', 'treatment_plans', pg_temp.id('plan'))$$, 'saving a plan is recorded');

-- The front desk prints a receipt and exports a report, but may not see X-rays.
select pg_temp.become('f3');
select lives_ok($$select public.log_file_use('print', 'payments', pg_temp.id('payment'))$$, 'printing a receipt is recorded');
select lives_ok($$select public.log_file_use('export', 'reports', pg_temp.id('branch'), '2027-04-01', '2027-04-30')$$,
  'exporting a report is recorded');
select throws_ok($$select public.log_file_use('view', 'attachments', pg_temp.id('file'))$$, '42501', null,
  'nobody records opening a file they may not see');
select throws_ok($$select public.log_file_use('print', 'prescriptions', pg_temp.id('rx'))$$, '42501', null,
  'nor printing a prescription they may not see');

-- Another clinic cannot write entries about this one.
select pg_temp.become('f9');
select throws_ok($$select public.log_file_use('print', 'payments', pg_temp.id('payment'))$$, '42501', null,
  'not about another clinic''s documents');
select throws_ok($$select public.log_file_use('export', 'reports', pg_temp.id('branch'), '2027-04-01', '2027-04-30')$$,
  '42501', null, 'nor its reports');
select lives_ok($$select public.log_file_use('export', 'reports', pg_temp.id('other_branch'), '2027-04-01', '2027-04-30')$$,
  'only its own');

-- Only the uses listed are accepted.
select pg_temp.become('f1');
select throws_ok($$select public.log_file_use('delete', 'attachments', pg_temp.id('file'))$$, '22023', null,
  'no other actions');
select throws_ok($$select public.log_file_use('view', 'patients', pg_temp.id('patient'))$$, '22023', null,
  'no other tables');
select throws_ok($$select public.log_file_use('export', 'reports', pg_temp.id('branch'))$$, '22023', null,
  'a report export needs its period');
select throws_ok($$select public.log_file_use('view', 'attachments', gen_random_uuid())$$, '42501', null,
  'nor a file that does not exist');

-- Not callable without signing in; the log itself stays append-only.
reset role;
set local role anon;
select throws_ok($$select public.log_file_use('view', 'attachments', gen_random_uuid())$$, '42501', null,
  'not without signing in');
reset role;

select is(pg_temp.entries('view', 'attachments'), 1, 'one file opened');
select is(pg_temp.entries('save', 'attachments') + pg_temp.entries('save', 'treatment_plans'), 2, 'two copies saved');
select is((select patient_id from public.audit_log where org_id = pg_temp.id('org') and action = 'print' and table_name = 'payments'),
  pg_temp.id('patient'), 'each entry names the patient');
select is((select actor from public.audit_log where org_id = pg_temp.id('org') and action = 'view' and table_name = 'attachments'),
  '00000000-0000-0000-0000-0000000000f2'::uuid, 'and the person');
select is((select row_data from public.audit_log where org_id = pg_temp.id('org') and action = 'export'),
  '{"from": "2027-04-01", "to": "2027-04-30"}'::jsonb, 'a report export keeps only its period');
set local role authenticated;
select pg_temp.become('f1');
select throws_ok($$update public.audit_log set action = 'view' where action = 'print'$$, '42501', null,
  'entries cannot be changed');

select * from finish();
rollback;
