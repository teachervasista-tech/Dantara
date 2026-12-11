-- pgTAP tests: a one-time code unlocks a link only for the browser that got the
-- key, for 24 hours, and a plan cannot be decided on without it.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

insert into auth.users (id, email, email_confirmed_at) values ('00000000-0000-0000-0000-0000000000e1', 'unlock-owner@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated, service_role;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
insert into ctx values ('org', public.create_organization('Clinic E', 'Main', '29', 'EMN', 'Dr Owner'));
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
insert into public.patients (org_id, full_name, phone) values (pg_temp.id('org'), 'Asha Rao', '9876543210');
insert into ctx select 'patient', id from public.patients where org_id = pg_temp.id('org');
insert into public.treatment_plans (org_id, branch_id, patient_id)
  values (pg_temp.id('org'), pg_temp.id('branch'), pg_temp.id('patient'));
insert into ctx select 'plan', id from public.treatment_plans where org_id = pg_temp.id('org');
insert into public.plan_items (org_id, plan_id, procedure_code, description, price_paise)
  values (pg_temp.id('org'), pg_temp.id('plan'), 'RCT', 'Root canal', 600000);
insert into ctx select 'item', id from public.plan_items where org_id = pg_temp.id('org');
select is(public.present_plan(pg_temp.id('plan'), jsonb_build_object('plan', jsonb_build_object('plan_discount_paise', 0, 'items',
    jsonb_build_array(jsonb_build_object('id', pg_temp.id('item'), 'price_paise', 600000, 'discount_paise', 0, 'gst_rate_bps', 0,
      'status', 'planned', 'phase', 1)))), 600000), 1, 'a plan to decide on');

select throws_ok($$select public.link_unlocked('e-plan', 'k')$$, '42501', null, 'staff cannot test keys');
select throws_ok($$select public.check_link_code('e-plan', 'c', 'k')$$, '42501', null, 'nor make one');
select throws_ok($$select * from private.link_unlocks$$, '42501', null, 'nor read them');

set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';
select throws_ok($$select * from private.link_unlocks$$, '42501', null, 'the API''s own role cannot read them either');
insert into public.patient_access_tokens (org_id, patient_id, purpose, entity_id, token_sha256, expires_at)
  values (pg_temp.id('org'), pg_temp.id('patient'), 'plan', pg_temp.id('plan'), 'e-plan', now() + interval '7 days'),
         (pg_temp.id('org'), pg_temp.id('patient'), 'documents', pg_temp.id('patient'), 'e-docs', now() + interval '7 days');
create function pg_temp.decide(p_unlock text) returns text language sql as $$
  select public.decide_plan_via_link('e-plan', p_unlock, 1, '{}', array[pg_temp.id('item')], 'Asha Rao', 'v1', repeat('a', 64))
$$;

select is(public.link_unlocked('e-plan', 'phone'), false, 'a key opens nothing before the code is entered');
select is(public.start_link_code('e-plan', 'c1'), 'ok', 'a code is sent');
select is(public.check_link_code('e-plan', 'bad', 'guess'), 'wrong', 'a wrong code');
select is(public.link_unlocked('e-plan', 'guess'), false, 'stores no key');
select is(public.check_link_code('e-plan', 'c1', 'phone'), 'ok', 'the right code');
select is(public.link_unlocked('e-plan', 'phone'), true, 'unlocks the browser it was entered in');
select is(public.check_link_code('e-plan', 'c1', 'other'), 'none', 'the same code cannot unlock a second browser');
select ok(not public.link_unlocked('e-plan', 'other') and public.link_unlocked('e-plan', null) is not true,
  'someone else with the link stays locked out');
select is(public.link_unlocked('e-docs', 'phone'), false, 'the key does not open the patient''s other links');
select throws_ok($$select pg_temp.decide('other')$$, '42501', 'enter the code sent to your phone first', 'no decision with another key');
select throws_ok($$select pg_temp.decide(null)$$, '42501', 'enter the code sent to your phone first', 'or with none');

reset role;
update private.link_unlocks set expires_at = now() where key_sha256 = 'phone';
set local role service_role;
select is(public.link_unlocked('e-plan', 'phone'), false, 'after its time the browser needs a new code');
reset role;
update private.link_unlocks set expires_at = now() + interval '1 hour' where key_sha256 = 'phone';
set local role service_role;
select is(pg_temp.decide('phone'), 'accepted', 'the patient who entered the code can decide');
update public.patient_access_tokens set revoked_at = now() where token_sha256 = 'e-plan';
select is(public.link_unlocked('e-plan', 'phone'), false, 'cancelling the link ends its unlocks');
select ok(not has_function_privilege('anon', 'public.link_unlocked(text, text)', 'execute'), 'visitors cannot call the check');

select * from finish();
rollback;
