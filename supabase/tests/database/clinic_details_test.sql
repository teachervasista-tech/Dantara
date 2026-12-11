-- pgTAP tests: who may change the clinic's letterhead, and that changes to
-- clinic settings reach the audit log.
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000f1', 'details-owner@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f4', 'details-manager@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f5', 'details-front@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f9', 'details-other@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated')::text, true)
$$;
create function pg_temp.save(p_clinic text, p_address text default '12 Example Road', p_phone text default '080 4000 0000') returns void language sql as $$
  select public.save_clinic_details(pg_temp.id('branch'), p_clinic, ' Koramangala ', p_address, p_phone)
$$;

set local role authenticated;
select pg_temp.become('f9');
insert into ctx values ('other', public.create_organization('Other F', 'Main', '29', 'OTF', 'Dr X'));
select pg_temp.become('f1');
insert into ctx values ('org', public.create_organization('Clinic F', 'Main', '29', 'FMN', 'Dr Owner'));
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
reset role;
insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000f4', 'Manager', 'manager'),
         (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000f5', 'Desk', 'front_desk');
set local role authenticated;

select pg_temp.become('f5');
select throws_ok($$select pg_temp.save('Clinic F')$$, '42501', null, 'the front desk cannot change the letterhead');
select pg_temp.become('f9');
select throws_ok($$select pg_temp.save('Clinic F')$$, '42501', null, 'nor another clinic''s owner');
select pg_temp.become('f4');
select lives_ok($$select pg_temp.save('Clinic F')$$, 'a manager can correct the address and phone');
select results_eq($$select name, address ->> 'text', phone from public.branches where id = pg_temp.id('branch')$$,
  $$values ('Koramangala'::text, '12 Example Road'::text, '080 4000 0000'::text)$$, 'and they are saved, without stray spaces');
select throws_ok($$select pg_temp.save('New Name')$$, '42501', 'Only an owner can change the clinic''s name.', 'but not the clinic''s name');
select pg_temp.become('f1');
select lives_ok($$select pg_temp.save('Clinic F Dental')$$, 'the owner can');
select is((select name from public.organizations where id = pg_temp.id('org')), 'Clinic F Dental', 'the name is saved');
select throws_ok($$select pg_temp.save('Clinic F Dental', ' ')$$, '22000', null, 'the address cannot be left empty');
select throws_ok($$select pg_temp.save('Clinic F Dental', repeat('x', 201))$$, '22000', null, 'or too long to print');
update public.branches set gstin = '29ABCDE1234F1Z5' where id = pg_temp.id('branch');
update public.message_templates set active = not active where org_id = pg_temp.id('org') and key = 'recall' and language = 'en';

select is((select count(*)::int from public.audit_log where table_name = 'branches' and action = 'update' and changed ? 'phone'), 1,
  'the audit log shows the new phone number once');
select is((select actor from public.audit_log where table_name = 'branches' and changed ? 'phone'),
  '00000000-0000-0000-0000-0000000000f4'::uuid, 'and who changed it');
select is((select changed -> 'gstin' ->> 'new' from public.audit_log where table_name = 'branches' and changed ? 'gstin'),
  '29ABCDE1234F1Z5', 'a GSTIN change is logged');
select is((select changed -> 'name' ->> 'old' from public.audit_log where table_name = 'organizations'), 'Clinic F', 'so is the clinic''s old name');
select ok(exists (select 1 from public.audit_log where table_name = 'message_templates' and changed ? 'active'), 'and a message switched on or off');
select pg_temp.become('f9');
select is_empty($$select 1 from public.audit_log where table_name = 'organizations'$$, 'another clinic sees none of it');

select * from finish();
rollback;
