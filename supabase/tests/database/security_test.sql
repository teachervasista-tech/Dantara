-- pgTAP tests: run with `supabase test db`.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

-- Two users, each owning a clinic.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner-a@test.local'),
  ('00000000-0000-0000-0000-0000000000b1', 'owner-b@test.local'),
  ('00000000-0000-0000-0000-0000000000a2', 'acct-a@test.local');

create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

-- Owner A creates clinic A.
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';
insert into ctx values ('org_a', public.create_organization('Clinic A', 'Indiranagar', '29', 'IND', 'Dr A'));
insert into ctx select 'branch_a', id from public.branches where org_id = (select v from ctx where k = 'org_a');
insert into ctx select 'chair_a', id from public.chairs where org_id = (select v from ctx where k = 'org_a');
insert into public.patients (org_id, patient_code, full_name, phone)
  values ((select v from ctx where k = 'org_a'), 'P0001', 'Asha Rao', '9876543210');
insert into ctx select 'patient_a', id from public.patients where patient_code = 'P0001';

select is((select count(*)::int from public.procedures), 20, 'new clinic gets the default catalogue');

-- Owner B creates clinic B and must not see clinic A's data.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
insert into ctx values ('org_b', public.create_organization('Clinic B', 'Anna Nagar', '33', 'ANN', 'Dr B'));
select is((select count(*)::int from public.patients), 0, 'owner B cannot read clinic A patients');
select is((select count(*)::int from public.organizations), 1, 'owner B sees only their organization');
select throws_ok(
  format($$insert into public.patients (org_id, patient_code, full_name, phone) values (%L, 'X1', 'Intruder', '9000000000')$$,
         (select v from ctx where k = 'org_a')),
  '42501', null, 'owner B cannot insert into clinic A');
select throws_ok(
  format($$select public.log_patient_access(%L)$$, (select v from ctx where k = 'patient_a')),
  '42501', null, 'owner B cannot log access to clinic A patient');

-- Back to owner A.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';
select lives_ok(format($$select public.log_patient_access(%L)$$, (select v from ctx where k = 'patient_a')),
  'owner A can open their patient');
select ok(exists (select 1 from public.audit_log where action = 'view' and patient_id = (select v from ctx where k = 'patient_a')),
  'patient view is audited');
select ok(exists (select 1 from public.audit_log where action = 'insert' and table_name = 'patients'),
  'patient insert is audited');

update public.patients set full_name = 'Asha R. Rao' where id = (select v from ctx where k = 'patient_a');
select is(
  (select changed -> 'full_name' ->> 'new' from public.audit_log where action = 'update' and table_name = 'patients'),
  'Asha R. Rao', 'update audit stores only changed columns');

-- Audit log is append-only, even for the owner.
reset role;
select throws_ok($$update public.audit_log set action = 'view'$$, '42501', null, 'audit_log cannot be updated');
select throws_ok($$delete from public.audit_log$$, '42501', null, 'audit_log cannot be deleted');

-- Chair double-booking is rejected.
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';
insert into public.appointments (org_id, branch_id, patient_id, chair_id, starts_at, ends_at)
  select (select v from ctx where k = 'org_a'), (select v from ctx where k = 'branch_a'),
         (select v from ctx where k = 'patient_a'), (select v from ctx where k = 'chair_a'),
         '2026-12-08 10:00+05:30', '2026-12-08 10:30+05:30';
select throws_ok(
  format($$insert into public.appointments (org_id, branch_id, patient_id, chair_id, starts_at, ends_at)
           values (%L, %L, %L, %L, '2026-12-08 10:15+05:30', '2026-12-08 10:45+05:30')$$,
         (select v from ctx where k = 'org_a'), (select v from ctx where k = 'branch_a'),
         (select v from ctx where k = 'patient_a'), (select v from ctx where k = 'chair_a')),
  '23P01', null, 'overlapping appointment in the same chair is rejected');

-- Invoices are numbered per branch per financial year. Whitening is taxable,
-- so the branch needs a GSTIN first (week 4 rule).
update public.branches set gstin = '29ABCDE1234F1Z5' where id = (select v from ctx where k = 'branch_a');
select is(
  (public.issue_invoice(
    jsonb_build_object('branch_id', (select v from ctx where k = 'branch_a'), 'patient_id', (select v from ctx where k = 'patient_a'),
      'invoice_date', '2026-12-08', 'supply_type', 'intra_state',
      'taxable_paise', 1000000, 'cgst_paise', 90000, 'sgst_paise', 90000, 'total_paise', 1180000),
    jsonb_build_array(jsonb_build_object('description', 'Whitening', 'sac_hsn', '999722', 'unit_price_paise', 1000000,
      'gst_rate_bps', 1800, 'taxable_paise', 1000000, 'cgst_paise', 90000, 'sgst_paise', 90000, 'total_paise', 1180000))
  )).number,
  'IND/26-27/00001', 'first invoice of FY 2026-27');

select throws_ok(
  format($$select public.issue_invoice(
    jsonb_build_object('branch_id', %L, 'patient_id', %L, 'supply_type', 'intra_state', 'taxable_paise', 100, 'total_paise', 100),
    jsonb_build_array(jsonb_build_object('description', 'x', 'sac_hsn', '999312', 'unit_price_paise', 90, 'taxable_paise', 90, 'total_paise', 90)))$$,
    (select v from ctx where k = 'branch_a'), (select v from ctx where k = 'patient_a')),
  '22000', null, 'invoice whose lines do not add up is rejected');

select * from finish();
rollback;
