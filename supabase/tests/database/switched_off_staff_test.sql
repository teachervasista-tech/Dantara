-- pgTAP tests for telling a switched-off staff member why they see no clinic.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000c1', 'owner-c@test.local', now()),
  ('00000000-0000-0000-0000-0000000000c2', 'ravi@test.local', now()),
  ('00000000-0000-0000-0000-0000000000c3', 'new@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic C', 'Main', '29', 'CMN', 'Dr C'));
insert into public.staff_invites (org_id, email, display_name, role)
values ((select v from ctx where k = 'org'), 'ravi@test.local', 'Ravi', 'front_desk');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}';
select is(public.accept_staff_invites(), 1, 'Ravi joins');
select is(public.my_staff_access_switched_off(), false, 'an active member is not switched off');

-- The owner switches Ravi off.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}';
update public.staff_members set active = false where user_id = '00000000-0000-0000-0000-0000000000c2';
select is(public.my_staff_access_switched_off(), false, 'the owner is not switched off');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}';
select is(public.my_staff_access_switched_off(), true, 'a switched-off member is told so');

-- Someone with no clinic at all is new, not switched off.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}';
select is(public.my_staff_access_switched_off(), false, 'a new person is not switched off');

reset role;
set local role anon;
select throws_ok($$select public.my_staff_access_switched_off()$$, '42501', null, 'visitors who are not signed in cannot ask');

select * from finish();
rollback;
