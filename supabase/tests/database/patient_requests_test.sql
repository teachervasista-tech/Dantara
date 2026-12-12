-- pgTAP tests: the register of patients' requests, and the owner's export of
-- everything held about one patient.
begin;
create extension if not exists pgtap with schema extensions;
select plan(31);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000e1', 'req-owner@test.local', now()),
  ('00000000-0000-0000-0000-0000000000e2', 'req-manager@test.local', now()),
  ('00000000-0000-0000-0000-0000000000e3', 'req-desk@test.local', now()),
  ('00000000-0000-0000-0000-0000000000e9', 'req-other@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated', 'aal', 'aal1')::text, true)
$$;
create function pg_temp.today() returns date language sql stable as $$ select (now() at time zone 'Asia/Kolkata')::date $$;

set local role authenticated;
select pg_temp.become('e9');
insert into ctx values ('other', public.create_organization('Other R', 'Main', '29', 'OTR', 'Dr X'));
select pg_temp.become('e1');
insert into ctx values ('org', public.create_organization('Clinic R', 'Main', '29', 'REQ', 'Dr Owner'));
reset role;
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000e2', 'Manager', 'manager'),
         (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000e3', 'Desk', 'front_desk');
insert into public.patients (org_id, full_name, phone) values
  (pg_temp.id('org'), 'Req Patient', '+919800000003'),
  (pg_temp.id('org'), 'Someone Else', '+919800000004');
insert into ctx select 'patient', id from public.patients where full_name = 'Req Patient';
insert into ctx select 'else', id from public.patients where full_name = 'Someone Else';
insert into public.prescriptions (org_id, patient_id, notes) values
  (pg_temp.id('org'), pg_temp.id('patient'), 'mine'), (pg_temp.id('org'), pg_temp.id('else'), 'theirs');
insert into public.prescription_items (org_id, prescription_id, drug)
  select org_id, id, 'Drug for ' || notes from public.prescriptions where org_id = pg_temp.id('org');
insert into public.message_log (org_id, patient_id, template_key, channel, to_phone, body, vars)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'plan_share', 'whatsapp', '+919800000003',
          'Your plan: https://example.test/p/secret-token thanks', '{"link": "https://example.test/p/secret-token"}');

-- Recording: anyone on the staff.
set local role authenticated;
select pg_temp.become('e3');
select lives_ok($$insert into ctx values ('copy', public.record_patient_request(pg_temp.id('patient'), 'copy', 'Wants X-rays'))$$,
  'the front desk records a request');
select lives_ok($$insert into ctx values ('del', public.record_patient_request(pg_temp.id('patient'), 'deletion', null, pg_temp.today() - 5))$$,
  'one received a few days ago');
select throws_ok($$select public.record_patient_request(pg_temp.id('patient'), 'copy', null, pg_temp.today() + 1)$$, '22000', null,
  'not one received in the future');
select throws_ok($$select public.record_patient_request(pg_temp.id('patient'), 'copy', null, pg_temp.today() - 31)$$, '22000', null,
  'nor one more than 30 days old');
select throws_ok($$select public.record_patient_request(pg_temp.id('patient'), 'gossip')$$, '23514', null,
  'only the listed kinds');
select is((select count(*)::int from public.patient_requests), 0, 'the front desk cannot read the register');
select throws_ok($$insert into public.patient_requests (org_id, patient_id, kind, received_on, due_on)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'other', pg_temp.today(), pg_temp.today())$$, '42501', null,
  'nor write to it directly');

select pg_temp.become('e9');
select throws_ok($$select public.record_patient_request(pg_temp.id('patient'), 'copy')$$, '42501', null,
  'another clinic cannot record one');

-- Reading and closing: owners and managers.
select pg_temp.become('e2');
select is((select count(*)::int from public.patient_requests), 2, 'the manager sees the register');
select is((select due_on from public.patient_requests where id = pg_temp.id('copy')), pg_temp.today() + 3,
  'a copy of records is due in 72 hours');
select is((select due_on from public.patient_requests where id = pg_temp.id('del')), pg_temp.today() - 5 + 90,
  'other requests within 90 days of receipt');
select is((select recorded_by from public.patient_requests where id = pg_temp.id('copy')),
  (select id from public.staff_members where user_id = '00000000-0000-0000-0000-0000000000e3'), 'and who recorded it');
select throws_ok($$update public.patient_requests set due_on = due_on + 30$$, '42501', null,
  'nobody moves a due date');
select throws_ok($$select public.close_patient_request(pg_temp.id('copy'), 'done', '  ')$$, '22000', null,
  'closing says what was done');
select throws_ok($$select public.close_patient_request(pg_temp.id('copy'), 'open', 'x')$$, '22023', null,
  'as done or refused');
select lives_ok($$select public.close_patient_request(pg_temp.id('copy'), 'done', 'Copies handed over')$$,
  'the manager closes it');
select is((select status || ' ' || outcome from public.patient_requests where id = pg_temp.id('copy')),
  'done Copies handed over', 'with the outcome');
select throws_ok($$select public.close_patient_request(pg_temp.id('copy'), 'refused', 'Changed my mind')$$, '22000', null,
  'only once');
select pg_temp.become('e3');
select throws_ok($$select public.close_patient_request(pg_temp.id('del'), 'done', 'x')$$, '42501', null,
  'the front desk cannot close one');

-- Export: owners only.
select pg_temp.become('e2');
select throws_ok($$select public.export_patient(pg_temp.id('patient'))$$, '42501', null, 'a manager cannot export');
select pg_temp.become('e9');
select throws_ok($$select public.export_patient(pg_temp.id('patient'))$$, '42501', null, 'nor another clinic');
select pg_temp.become('e1');
create temp table export as select public.export_patient(pg_temp.id('patient')) as j;
select is((select j #>> '{tables,patients,0,full_name}' from export), 'Req Patient', 'the owner exports the patient');
select is((select jsonb_array_length(j #> '{tables,patient_requests}') from export), 2, 'with their requests');
select is((select j #>> '{tables,prescriptions,0,notes}' from export), 'mine', 'their prescriptions, and nobody else''s');
select is((select j #>> '{tables,prescription_items,0,drug}' from export), 'Drug for mine', 'and the lines of those');
select is((select jsonb_array_length(j #> '{tables,prescription_items}') from export), 1, 'only those');
select is((select j #>> '{tables,message_log,0,body}' from export), 'Your plan: [link] thanks',
  'links to the patient page are left out of messages');
select ok((select not (j -> 'tables') ? 'patient_access_tokens' and not (j #> '{tables,message_log,0}') ? 'vars' from export),
  'and so are link tokens');
select ok((select j -> 'staff' @> '[{"name": "Desk", "role": "front_desk"}]' from export), 'staff are named');
select ok((select (j -> 'tables') ?& array['medical_alerts', 'consents', 'appointments', 'recalls', 'encounters',
    'encounter_addenda', 'tooth_findings', 'attachments', 'treatment_plans', 'plan_items', 'treatment_plan_versions',
    'plan_acceptances', 'invoices', 'invoice_lines', 'payments', 'refunds', 'credit_notes', 'message_log']
  from export), 'every kind of record is included, even when empty');
reset role;
select is((select count(*)::int from public.audit_log
            where org_id = pg_temp.id('org') and action = 'export' and table_name = 'patients' and patient_id = pg_temp.id('patient')),
  1, 'the export is in the audit log');

select * from finish();
rollback;
