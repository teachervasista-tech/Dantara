-- pgTAP tests for week 4: plan versions and decisions, plan locking, invoicing rules.
begin;
create extension if not exists pgtap with schema extensions;
select plan(16);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e1', 'owner-e@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic E', 'Koramangala', '29', 'KRM', 'Dr E'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Asha Rao', '9876543210');
insert into ctx select 'patient', id from public.patients limit 1;

insert into public.treatment_plans (org_id, branch_id, patient_id)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient');
insert into ctx select 'plan', id from public.treatment_plans limit 1;

insert into public.plan_items (org_id, plan_id, procedure_code, description, tooth, price_paise, sort)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'plan'), 'RCT', 'Root canal', 36, 600000, 1;
insert into public.plan_items (org_id, plan_id, procedure_code, description, price_paise, tax_treatment, gst_rate_bps, sac_hsn, sort)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'plan'), 'WHT', 'Whitening', 1000000, 'taxable', 1800, '999722', 2;
insert into ctx select 'rct', id from public.plan_items where procedure_code = 'RCT';
insert into ctx select 'wht', id from public.plan_items where procedure_code = 'WHT';

-- Builds the snapshot the app sends: the plan with every item as stored.
create function pg_temp.snapshot() returns jsonb language sql as $$
  select jsonb_build_object('plan', jsonb_build_object(
    'id', p.id, 'plan_discount_paise', p.plan_discount_paise,
    'items', (select jsonb_agg(jsonb_build_object(
      'id', i.id, 'price_paise', i.price_paise, 'discount_paise', i.discount_paise, 'gst_rate_bps', i.gst_rate_bps,
      'status', i.status, 'phase', i.phase, 'option_group', i.option_group, 'option_key', i.option_key))
      from public.plan_items i where i.plan_id = p.id)))
  from public.treatment_plans p where p.id = (select v from ctx where k = 'plan')
$$;

select throws_ok(
  format($$update public.treatment_plans set status = 'accepted' where id = %L$$, (select v from ctx where k = 'plan')),
  '42501', null, 'a plan cannot be marked accepted directly');

select is(public.present_plan((select v from ctx where k = 'plan'), pg_temp.snapshot(), 1780000), 1, 'first presentation is version 1');
select is(public.present_plan((select v from ctx where k = 'plan'), pg_temp.snapshot(), 1780000), 1, 'presenting again unchanged keeps version 1');

update public.plan_items set discount_paise = 50000 where id = (select v from ctx where k = 'rct');
select is((select status from public.treatment_plans), 'draft', 'editing a presented plan reopens it as a draft');
select throws_ok(
  format($$select public.present_plan(%L, '{"plan":{"items":[]}}', 0)$$, (select v from ctx where k = 'plan')),
  '22000', null, 'a snapshot that does not match the plan is refused');
select is(public.present_plan((select v from ctx where k = 'plan'), pg_temp.snapshot(), 1730000), 2, 'the edited plan is presented as version 2');

select throws_ok(
  format($$select public.record_plan_decision(%L, 1, '{}', array[%L]::uuid[], 'Asha Rao', %L, 'v1', 'x')$$,
    (select v from ctx where k = 'plan'), (select v from ctx where k = 'rct'),
    (select v from ctx where k = 'org') || '/' || (select v from ctx where k = 'patient') || '/sig.svg'),
  '22000', null, 'a decision on an old version is refused');
select throws_ok(
  format($$select public.record_plan_decision(%L, 2, '{}', array[%L]::uuid[])$$,
    (select v from ctx where k = 'plan'), (select v from ctx where k = 'rct')),
  '22000', null, 'accepting needs a signature');

select is(
  public.record_plan_decision((select v from ctx where k = 'plan'), 2, '{}', array[(select v from ctx where k = 'rct')],
    'Asha Rao', (select v from ctx where k = 'org') || '/' || (select v from ctx where k = 'patient') || '/sig.svg', 'v1', repeat('ab', 32)),
  'partially_accepted', 'accepting the RCT but not whitening is a partial acceptance');
select is((select status from public.plan_items where id = (select v from ctx where k = 'wht')), 'declined', 'the declined item is marked');
select is((select count(*)::int from public.consents where purpose = 'treatment_plan'), 1, 'treatment consent is recorded with the signature');

select throws_ok(
  format($$update public.plan_items set price_paise = 1 where id = %L$$, (select v from ctx where k = 'rct')),
  '42501', null, 'items of an accepted plan cannot be edited');

-- Invoicing
create function pg_temp.rct_invoice() returns jsonb language sql as $$
  select jsonb_build_object('branch_id', (select v from ctx where k = 'branch'), 'patient_id', (select v from ctx where k = 'patient'),
    'supply_type', 'intra_state', 'taxable_paise', 550000, 'total_paise', 550000)
$$;
create function pg_temp.rct_lines() returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('plan_item_id', (select v from ctx where k = 'rct'), 'description', 'Root canal — 36',
    'sac_hsn', '999312', 'unit_price_paise', 600000, 'discount_paise', 50000, 'taxable_paise', 550000, 'total_paise', 550000))
$$;

select throws_ok($$select public.issue_invoice(pg_temp.rct_invoice(), pg_temp.rct_lines())$$,
  '22000', null, 'treatment not yet done cannot be billed');
update public.plan_items set status = 'completed', completed_at = now() where id = (select v from ctx where k = 'rct');
select is((select status from public.treatment_plans), 'completed', 'the plan completes when nothing is left to do');
select is((public.issue_invoice(pg_temp.rct_invoice(), pg_temp.rct_lines())).number, 'KRM/' ||
  lpad((private.fy_start(current_date) % 100)::text, 2, '0') || '-' || lpad(((private.fy_start(current_date) + 1) % 100)::text, 2, '0') || '/00001',
  'completed treatment is billed with the next number');
select throws_ok($$select public.issue_invoice(pg_temp.rct_invoice(), pg_temp.rct_lines())$$,
  '23505', null, 'the same treatment cannot be billed twice');

select * from finish();
rollback;
