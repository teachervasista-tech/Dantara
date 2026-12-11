-- pgTAP tests for week 6: function privileges, link replacement, balances view.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

-- Privileges: anon reaches nothing; staff-only and service-only stay apart.
select ok(not has_function_privilege('anon', 'public.issue_invoice(jsonb, jsonb)', 'execute'), 'anon cannot issue invoices');
select ok(not has_function_privilege('anon', 'public.create_organization(text, text, text, text, text)', 'execute'), 'anon cannot create clinics');
select ok(has_function_privilege('authenticated', 'public.issue_invoice(jsonb, jsonb)', 'execute'), 'staff can issue invoices');
select ok(not has_function_privilege('authenticated', 'public.appointment_action_via_link(text, text)', 'execute'),
  'staff cannot act as a patient link');
select ok(has_function_privilege('service_role', 'public.decide_plan_via_link(text, text, integer, jsonb, uuid[], text, text, text, inet, text)', 'execute'),
  'edge functions can record link decisions');
select ok(not has_table_privilege('anon', 'public.patients', 'select'), 'anon cannot read patients');

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a6', 'owner-w6@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated, service_role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a6","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic W6', 'Main', '29', 'MAIN', 'Dr W'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Ravi Kumar', '9811111111');
insert into ctx select 'patient', id from public.patients limit 1;
insert into ctx select 'invoice', (public.issue_invoice(
  jsonb_build_object('branch_id', (select v from ctx where k = 'branch'), 'patient_id', (select v from ctx where k = 'patient'),
    'supply_type', 'intra_state', 'taxable_paise', 500000, 'total_paise', 500000),
  jsonb_build_array(jsonb_build_object('description', 'Crown', 'sac_hsn', '999312', 'unit_price_paise', 500000,
    'taxable_paise', 500000, 'total_paise', 500000)))).id;
insert into public.payments (org_id, branch_id, patient_id, invoice_id, amount_paise, method)
values ((select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
        (select v from ctx where k = 'invoice'), 200000, 'cash');
select public.issue_credit_note((select v from ctx where k = 'invoice'), 50000, 'Goodwill');

select results_eq(
  'select paid_paise, credited_paise, outstanding_paise from public.invoice_balances_v',
  $$values (200000::bigint, 50000::bigint, 250000::bigint)$$,
  'the balances view nets payments and credit notes');
select is((select count(*)::int from public.patient_access_tokens), 0, 'staff cannot read link tokens');

-- A newer link for the same appointment replaces the older one.
reset role;
insert into public.patient_access_tokens (org_id, patient_id, purpose, entity_id, token_sha256, expires_at)
values ((select v from ctx where k = 'org'), (select v from ctx where k = 'patient'), 'payment',
        (select v from ctx where k = 'patient'), 'old-hash', now() + interval '7 days');
insert into public.patient_access_tokens (org_id, patient_id, purpose, entity_id, token_sha256, expires_at)
values ((select v from ctx where k = 'org'), (select v from ctx where k = 'patient'), 'payment',
        (select v from ctx where k = 'patient'), 'new-hash', now() + interval '7 days');
select isnt((select revoked_at from public.patient_access_tokens where token_sha256 = 'old-hash'), null, 'the old link is revoked');
select is((select revoked_at from public.patient_access_tokens where token_sha256 = 'new-hash'), null, 'the new link works');

select * from finish();
rollback;
