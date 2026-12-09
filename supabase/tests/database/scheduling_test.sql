-- pgTAP tests for week 2 scheduling rules.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000c1', 'owner-c@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic C', 'Koramangala', '29', 'KRM', 'Dr C'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into ctx select 'chair', id from public.chairs limit 1;
insert into ctx select 'scl', id from public.procedures where code = 'SCL';
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Ravi K', '9812345678');
insert into ctx select 'patient', id from public.patients limit 1;

select is((select patient_code from public.patients limit 1), 'P0001', 'patient code assigned by trigger');

insert into public.appointments (org_id, branch_id, patient_id, chair_id, procedure_id, starts_at, ends_at)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
       (select v from ctx where k = 'chair'), (select v from ctx where k = 'scl'),
       '2026-12-08 10:00+05:30', '2026-12-08 10:30+05:30';
insert into ctx select 'appt', id from public.appointments limit 1;

select throws_ok(
  format($$update public.appointments set status = 'completed' where id = %L$$, (select v from ctx where k = 'appt')),
  '22000', null, 'cannot jump from booked to completed');

update public.appointments set status = 'arrived' where id = (select v from ctx where k = 'appt');
update public.appointments set status = 'in_chair' where id = (select v from ctx where k = 'appt');
update public.appointments set status = 'completed' where id = (select v from ctx where k = 'appt');

select is((select count(*)::int from public.recalls), 1, 'completing scaling opens a recall');
select is((select due_date from public.recalls limit 1), '2027-06-06'::date, 'recall due 180 days later (IST date)');

-- A second completed scaling moves the open recall instead of adding another.
insert into public.appointments (org_id, branch_id, patient_id, chair_id, procedure_id, starts_at, ends_at, status)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
       (select v from ctx where k = 'chair'), (select v from ctx where k = 'scl'),
       '2026-12-20 10:00+05:30', '2026-12-20 10:30+05:30', 'arrived';
update public.appointments set status = 'in_chair' where starts_at = '2026-12-20 10:00+05:30';
update public.appointments set status = 'completed' where starts_at = '2026-12-20 10:00+05:30';
select is((select count(*)::int from public.recalls), 1, 'still one open recall');
select is((select due_date from public.recalls limit 1), '2027-06-18'::date, 'recall moved to the new due date');

select * from finish();
rollback;
