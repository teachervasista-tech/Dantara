-- pgTAP tests for table permissions: what staff and the server functions may
-- reach, and Razorpay's events recorded as the server function records them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

-- ---------------------------------------------------------------------------
-- Permissions
-- ---------------------------------------------------------------------------
create temp view api_tables as
  select c.oid, c.relname from pg_class c
   where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'v', 'p');

select is_empty(
  $$select relname from api_tables where not has_table_privilege('authenticated', oid, 'select')$$,
  'staff can reach every table and view; row-level security picks the rows');
select is_empty(
  $$select relname from api_tables where not has_table_privilege('service_role', oid, 'select')$$,
  'server functions can read every table and view');
select is_empty(
  $$select t.relname, p.priv from api_tables t cross join (values ('insert'), ('update'), ('delete')) p(priv)
     where not has_table_privilege('service_role', t.oid, p.priv)$$,
  'server functions can write to every table');
select is_empty(
  $$select t.relname, p.priv from api_tables t
     cross join (values ('select'), ('insert'), ('update'), ('delete'), ('truncate')) p(priv)
     where has_table_privilege('anon', t.oid, p.priv)$$,
  'visitors who are not signed in can reach nothing');
select is_empty(
  $$select t.relname, p.polcmd from pg_policy p join api_tables t on t.oid = p.polrelid
     where p.polcmd in ('a', 'w', 'd')
       -- Written only through issue_credit_note() and close_cash_up(), since week 5.
       and t.relname not in ('credit_notes', 'cash_up_sessions')
       and not has_table_privilege('authenticated', t.oid,
         case p.polcmd when 'a' then 'insert' when 'w' then 'update' else 'delete' end)$$,
  'every row rule that lets staff write has the table permission it needs');
select results_eq(
  $$select relname::text collate "default" from api_tables where has_table_privilege('authenticated', oid, 'delete')$$,
  $$values ('plan_items')$$,
  'staff can delete only plan items');
select is_empty(
  $$select relname from api_tables where has_table_privilege('authenticated', oid, 'truncate')$$,
  'staff can empty no table');
select is_empty(
  $$select t, p.priv from unnest(array['audit_log', 'cash_up_sessions', 'credit_notes', 'credit_note_series',
       'invoice_series', 'invoices', 'invoice_lines', 'message_log', 'opt_outs', 'patient_access_tokens']) t
     cross join (values ('insert'), ('update')) p(priv)
     where has_table_privilege('authenticated', format('public.%I', t), p.priv)$$,
  'staff cannot write directly to bills, logs, opt-outs or patient links');

-- ---------------------------------------------------------------------------
-- Razorpay events
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a9', 'owner-p@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated, service_role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a9","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic P', 'HSR', '29', 'HSP', 'Dr P'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Asha Rao', '9876543210');
insert into ctx select 'patient', id from public.patients limit 1;
insert into ctx select 'invoice', (public.issue_invoice(
  jsonb_build_object('branch_id', (select v from ctx where k = 'branch'), 'patient_id', (select v from ctx where k = 'patient'),
    'supply_type', 'intra_state', 'taxable_paise', 600000, 'total_paise', 600000),
  jsonb_build_array(jsonb_build_object('description', 'Root canal', 'sac_hsn', '999312', 'unit_price_paise', 600000,
    'taxable_paise', 600000, 'total_paise', 600000)))).id;

set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';
select lives_ok(
  $$insert into public.payments (org_id, branch_id, patient_id, invoice_id, amount_paise, method, status, gateway, gateway_ref)
    select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
           (select v from ctx where k = 'invoice'), a, 'payment_link', 'pending', 'razorpay', r
      from (values (200000, 'plink_paid'), (100000, 'plink_expired')) l(a, r)$$,
  'the server records the links it creates');
select lives_ok(
  $$update public.payments set status = 'captured', gateway_payment_id = 'pay_1', received_at = now()
     where gateway_ref = 'plink_paid' and status = 'pending'$$,
  'a paid link is recorded');
select lives_ok(
  $$update public.payments set status = 'failed' where gateway_ref = 'plink_expired' and status = 'pending'$$,
  'an expired link is recorded');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a9","role":"authenticated"}';
select results_eq(
  $$select gateway_ref, status from public.payments order by gateway_ref$$,
  $$values ('plink_expired', 'failed'), ('plink_paid', 'captured')$$,
  'staff see both results');
select is(private.invoice_outstanding((select v from ctx where k = 'invoice')), 400000::bigint,
  'only the paid link reduces what is due');
select throws_ok(
  $$update public.payments set status = 'pending' where gateway_ref = 'plink_paid'$$, '42501', null,
  'staff cannot change a recorded online payment');

select * from finish();
rollback;
