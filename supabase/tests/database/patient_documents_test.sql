-- pgTAP tests for after-care instructions on procedures (patient documents page).
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000d1', 'owner-d@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic D', 'Main', '29', 'DMN', 'Dr D'));

select alike((select aftercare from public.procedures where code = 'EXT'), 'Keep biting on the gauze%',
  'a new clinic gets after-care for extractions');
select is((select aftercare from public.procedures where code = 'CONS'), null,
  'a consultation has no after-care');
select is((select count(*)::int from public.procedures where aftercare is not null), 17,
  'every treatment in the default catalogue has after-care');

-- A clinic's own procedure starts without advice, or with the text it brings.
insert into public.procedures (org_id, code, name, price_paise, aftercare)
values ((select v from ctx where k = 'org'), 'BLEACH', 'Internal bleaching', 400000, null),
       ((select v from ctx where k = 'org'), 'NGUARD', 'Night guard', 300000, 'Wear it every night.');
select results_eq(
  $$select code, aftercare from public.procedures where code in ('BLEACH', 'NGUARD') order by code$$,
  $$values ('BLEACH', null::text), ('NGUARD', 'Wear it every night.')$$,
  'an unknown code starts without after-care; given text is kept');

update public.procedures set aftercare = 'Bite on the gauze.' where code = 'EXT';
select is((select aftercare from public.procedures where code = 'EXT'), 'Bite on the gauze.', 'staff can edit the advice');
update public.procedures set aftercare = null where code = 'EXT';
select is((select aftercare from public.procedures where code = 'EXT'), null, 'and remove it');

select throws_ok(
  $$update public.procedures set aftercare = repeat('x', 4001) where code = 'SCL'$$,
  '23514', null, 'after-care is at most 4000 characters');

select * from finish();
rollback;
