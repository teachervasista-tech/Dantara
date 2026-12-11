-- pgTAP tests: once two-step sign-in applies to someone, a password alone opens
-- nothing in the database.
begin;
create extension if not exists pgtap with schema extensions;
select plan(34);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000a1', 'step-owner@test.local', now()),
  ('00000000-0000-0000-0000-0000000000a2', 'step-dentist@test.local', now()),
  ('00000000-0000-0000-0000-0000000000a4', 'step-manager@test.local', now()),
  ('00000000-0000-0000-0000-0000000000a9', 'step-other@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text, p_aal text default 'aal1') returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated', 'aal', p_aal)::text, true)
$$;
create function pg_temp.add_factor(p text, p_status text default 'verified') returns void language sql as $$
  insert into auth.mfa_factors (id, user_id, friendly_name, factor_type, status, created_at, updated_at, secret)
  values (gen_random_uuid(), ('00000000-0000-0000-0000-0000000000' || p)::uuid, p || p_status, 'totp',
          p_status::auth.factor_status, now(), now(), 'x')
$$;

set local role authenticated;
select pg_temp.become('a9');
insert into ctx values ('other', public.create_organization('Other S', 'Main', '29', 'OTS', 'Dr X'));
select pg_temp.become('a1');
insert into ctx values ('org', public.create_organization('Clinic S', 'Main', '29', 'STP', 'Dr Owner'));
reset role;
insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000a2', 'Dr Dentist', 'dentist'),
         (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000a4', 'Manager', 'manager');
insert into ctx select 'dentist', id from public.staff_members where user_id = '00000000-0000-0000-0000-0000000000a2' and org_id = pg_temp.id('org');
insert into ctx select 'owner', id from public.staff_members where user_id = '00000000-0000-0000-0000-0000000000a1' and org_id = pg_temp.id('org');
insert into public.patients (org_id, full_name, phone) values (pg_temp.id('org'), 'Step Patient', '+919800000001');
insert into ctx select 'patient', id from public.patients where org_id = pg_temp.id('org');
insert into public.encounters (org_id, branch_id, patient_id, dentist_id)
  select pg_temp.id('org'), id, pg_temp.id('patient'), pg_temp.id('dentist') from public.branches where org_id = pg_temp.id('org');
insert into storage.objects (bucket_id, name) values ('clinical', pg_temp.id('org') || '/x/scan.jpg');

-- Nobody has to use it yet.
set local role authenticated;
select pg_temp.become('a2');
select is(public.sign_in_step(), 'ready', 'without an authenticator the password is enough');
select is((select count(*)::int from public.patients), 1, 'and patients can be read');
reset role;
select pg_temp.add_factor('a2', 'unverified');
set local role authenticated;
select is(public.sign_in_step(), 'ready', 'a set-up that was never finished locks nobody out');

-- An authenticator, once set up, must be used.
reset role;
select pg_temp.add_factor('a2');
set local role authenticated;
select is(public.sign_in_step(), 'code', 'with an authenticator the code is asked for');
select throws_ok('select * from public.patients', 'DT2SV', null, 'a password alone reads no patients');
select throws_ok('select * from public.organizations', 'DT2SV', null, 'nor the clinic');
select throws_ok('select * from public.encounters', 'DT2SV', null, 'nor visit notes');
select throws_ok('select * from storage.objects', 'DT2SV', null, 'nor files');
select throws_ok($$update public.patients set full_name = 'Changed'$$, 'DT2SV', null, 'nor changes a patient');
select throws_ok($$insert into public.tooth_findings (org_id, patient_id, tooth, condition)
  values (pg_temp.id('org'), pg_temp.id('patient'), 11, 'caries')$$, 'DT2SV', null, 'nor adds to the chart');
select throws_ok($$select public.log_patient_access(pg_temp.id('patient'))$$, 'DT2SV', null, 'nor calls the functions');
select is((select count(*)::int from pg_policies where schemaname = 'public'
            and concat(qual, with_check) !~ 'my_org_ids|my_org_ids_as|has_role|my_staff_id'), 0,
  'every access rule goes through the checks above');
select pg_temp.become('a2', 'aal2');
select is(public.sign_in_step(), 'ready', 'after the code');
select is((select count(*)::int from public.patients), 1, 'patients can be read again');
select is((select full_name from public.patients), 'Step Patient', 'and nothing had changed');

-- The clinic's rule.
select throws_ok($$select public.require_two_step(pg_temp.id('org'), true)$$, '42501', null, 'a dentist cannot switch it on for everyone');
select pg_temp.become('a4');
select throws_ok($$select public.require_two_step(pg_temp.id('org'), true)$$, '42501', null, 'nor a manager');
select throws_ok($$select public.staff_with_two_step(pg_temp.id('org'))$$, '42501', null, 'who cannot see who uses it either');
select pg_temp.become('a1');
select throws_ok($$select public.require_two_step(pg_temp.id('org'), true)$$, '22000',
  'Set up two-step sign-in for yourself first.', 'an owner sets up their own first');
reset role;
select pg_temp.add_factor('a1');
set local role authenticated;
select pg_temp.become('a1', 'aal2');
select lives_ok($$select public.require_two_step(pg_temp.id('org'), true)$$, 'then the owner can require it');
select results_eq($$select * from public.staff_with_two_step(pg_temp.id('org')) order by 1$$,
  $$select v from ctx where k in ('owner', 'dentist') order by 1$$, 'and sees who has it');
select is((select changed -> 'two_step_required' ->> 'new' from public.audit_log where table_name = 'organizations'), 'true',
  'the audit log shows the new rule');
select pg_temp.become('a4');
select is(public.sign_in_step(), 'setup', 'a member without an authenticator is asked to set one up');
select throws_ok('select * from public.patients', 'DT2SV', null, 'and sees nothing until then');
select pg_temp.become('a4', 'aal2');
select is(public.sign_in_step(), 'setup', 'a token from an authenticator that is gone does not count');
select pg_temp.become('a9');
select is(public.sign_in_step(), 'ready', 'another clinic is not affected');

-- A lost phone.
select throws_ok($$select public.reset_two_step(pg_temp.id('dentist'))$$, '42501', null, 'another clinic''s owner cannot reset it');
select pg_temp.become('a1', 'aal2');
select throws_ok($$select public.reset_two_step(pg_temp.id('owner'))$$, '22000', 'Another owner has to do this for you.', 'nor can owners reset their own');
reset role;
insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('other'), '00000000-0000-0000-0000-0000000000a2', 'Dr Dentist', 'dentist');
set local role authenticated;
select throws_like($$select public.reset_two_step(pg_temp.id('dentist'))$$, '%another clinic%', 'one clinic cannot weaken a sign-in used at another');
reset role;
update public.staff_members set active = false where org_id = pg_temp.id('other') and display_name = 'Dr Dentist';
insert into auth.sessions (id, user_id, created_at, updated_at)
  values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a2', now(), now());
set local role authenticated;
select lives_ok($$select public.reset_two_step(pg_temp.id('dentist'))$$, 'the owner resets a dentist''s');
reset role;
select is((select count(*)::int from auth.mfa_factors where user_id = '00000000-0000-0000-0000-0000000000a2')
        + (select count(*)::int from auth.sessions where user_id = '00000000-0000-0000-0000-0000000000a2'), 0,
  'their authenticators and sign-ins are gone');
set local role authenticated;
select is((select actor from public.audit_log where changed ? 'two_step_sign_in'), '00000000-0000-0000-0000-0000000000a1'::uuid,
  'the audit log shows who did it');
select pg_temp.become('a2');
select is(public.sign_in_step(), 'setup', 'and they set up a new one at the next sign-in');

set local role anon;
select throws_ok('select public.sign_in_step()', '42501', null, 'visitors cannot call any of this');

select * from finish();
rollback;
