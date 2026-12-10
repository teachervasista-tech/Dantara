-- pgTAP tests for staff invitations, staff and chair guards, and opening hours.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000b1', 'owner-b@test.local', now()),
  ('00000000-0000-0000-0000-0000000000b2', 'anu@test.local', now()),
  ('00000000-0000-0000-0000-0000000000b3', 'late@test.local', now()),
  ('00000000-0000-0000-0000-0000000000b4', 'mgr@test.local', now());
-- Signed in with a password but never confirmed the email.
insert into auth.users (id, email, last_sign_in_at) values
  ('00000000-0000-0000-0000-0000000000b5', 'unconfirmed@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic B', 'Main', '29', 'BMN', 'Dr B'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into ctx select 'chair1', id from public.chairs limit 1;
insert into ctx select 'owner', id from public.staff_members where user_id = '00000000-0000-0000-0000-0000000000b1';

-- Invitations: owner invites a dentist and a manager; one invite is already expired.
insert into public.staff_invites (org_id, email, display_name, role, registration_number)
values ((select v from ctx where k = 'org'), 'anu@test.local', 'Dr Anu', 'dentist', 'KSDC-1'),
       ((select v from ctx where k = 'org'), 'mgr@test.local', 'Meena', 'manager', null),
       ((select v from ctx where k = 'org'), 'unconfirmed@test.local', 'Unconfirmed', 'assistant', null);
insert into public.staff_invites (org_id, email, display_name, role, expires_at)
values ((select v from ctx where k = 'org'), 'late@test.local', 'Late', 'assistant', now() - interval '1 day');

select throws_ok(
  format($$insert into public.staff_invites (org_id, email, display_name, role) values (%L, 'anu@test.local', 'Again', 'assistant')$$,
         (select v from ctx where k = 'org')),
  '23505', null, 'one open invitation per email');

select throws_ok(
  $$update public.staff_invites set accepted_at = now() where email = 'anu@test.local'$$,
  '42501', null, 'staff cannot mark an invitation accepted');

-- Anu signs in and joins as a dentist.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}';
select is(public.accept_staff_invites(), 1, 'signing in with the invited email joins the clinic');
select is((select role || ' ' || registration_number from public.staff_members
            where user_id = '00000000-0000-0000-0000-0000000000b2'), 'dentist KSDC-1', 'joined with the invited role');
select is(public.accept_staff_invites(), 0, 'an invitation works once');

-- An unconfirmed email does not claim its invitation.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b5","role":"authenticated"}';
select is(public.accept_staff_invites(), 0, 'an unconfirmed email cannot claim an invitation');

-- An expired invitation does nothing.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b3","role":"authenticated"}';
select is(public.accept_staff_invites(), 0, 'expired invitations are ignored');

-- A manager cannot invite or create owners.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b4","role":"authenticated"}';
select is(public.accept_staff_invites(), 1, 'manager joins');
select throws_ok(
  format($$insert into public.staff_invites (org_id, email, display_name, role) values (%L, 'x@test.local', 'X', 'owner')$$,
         (select v from ctx where k = 'org')),
  '42501', null, 'managers cannot invite owners');

-- Staff guards.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
select throws_ok(
  format($$update public.staff_members set active = false where id = %L$$, (select v from ctx where k = 'owner')),
  '22000', null, 'nobody switches themselves off');
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b4","role":"authenticated"}';
update public.staff_members set role = 'assistant' where user_id = '00000000-0000-0000-0000-0000000000b1';
select is((select role from public.staff_members where user_id = '00000000-0000-0000-0000-0000000000b1'), 'owner',
  'a manager cannot demote the owner (row not visible to the update)');

-- Chairs: retiring one with a booking ahead is refused; an idle one is fine.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Ravi K', '9812345670');
insert into public.appointments (org_id, branch_id, patient_id, chair_id, starts_at, ends_at)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), id, (select v from ctx where k = 'chair1'),
       now() + interval '2 days', now() + interval '2 days 30 minutes'
from public.patients limit 1;
select throws_ok(
  format($$update public.chairs set active = false where id = %L$$, (select v from ctx where k = 'chair1')),
  '22000', null, 'a chair with bookings ahead cannot be retired');

-- Opening hours.
select throws_ok(
  format($$update public.branches set opening_hours = '{"sessions":[{"open":600,"close":540}],"slot_minutes":15,"closed_weekdays":[]}' where id = %L$$,
         (select v from ctx where k = 'branch')),
  '23514', null, 'a session must close after it opens');
update public.branches
   set opening_hours = '{"sessions":[{"open":600,"close":1200}],"slot_minutes":30,"closed_weekdays":[]}'
 where id = (select v from ctx where k = 'branch');
select is((select opening_hours ->> 'slot_minutes' from public.branches where id = (select v from ctx where k = 'branch')), '30',
  'valid hours are saved');

select * from finish();
rollback;
