-- pgTAP tests: each clinic's own WhatsApp, SMS and Razorpay accounts, with the
-- keys in Vault where no staff member can read them.
begin;
create extension if not exists pgtap with schema extensions;
select plan(31);

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000f1', 'acc-owner@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f2', 'acc-manager@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f3', 'acc-desk@test.local', now()),
  ('00000000-0000-0000-0000-0000000000f9', 'acc-other@test.local', now());
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated, service_role;
create function pg_temp.id(p text) returns uuid language sql stable as $$ select v from ctx where k = p $$;
create function pg_temp.become(p text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || p, 'role', 'authenticated', 'aal', 'aal1')::text, true)
$$;

set local role authenticated;
select pg_temp.become('f9');
insert into ctx values ('other', public.create_organization('Other A', 'Main', '29', 'OTA', 'Dr Y'));
select pg_temp.become('f1');
insert into ctx values ('org', public.create_organization('Clinic A', 'Main', '29', 'ACC', 'Dr Owner'));
reset role;
insert into ctx select 'branch', id from public.branches where org_id = pg_temp.id('org');
insert into ctx select 'other_branch', id from public.branches where org_id = pg_temp.id('other');
insert into public.staff_members (org_id, user_id, display_name, role)
  values (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000f2', 'Manager', 'manager'),
         (pg_temp.id('org'), '00000000-0000-0000-0000-0000000000f3', 'Desk', 'front_desk');

set local role authenticated;

-- Who may change them
select pg_temp.become('f2');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'sms', '{}', '{"auth_key": "abcdefghijkl"}') $$,
  '42501', null, 'a manager cannot add an account');
select pg_temp.become('f3');
select throws_ok(
  $$ select public.remove_clinic_account(pg_temp.id('branch'), 'sms') $$,
  '42501', null, 'front desk cannot remove an account');
select pg_temp.become('f1');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('other_branch'), 'sms', '{}', '{"auth_key": "abcdefghijkl"}') $$,
  '42501', null, 'an owner cannot add an account to another clinic');

-- Checks on what is typed
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'telegram', '{}', '{}') $$,
  '22023', null, 'unknown account');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'whatsapp', '{"phone_number_id": "12ab"}', '{"token": "t0123456789", "app_secret": "s0123456789"}') $$,
  '22000', null, 'a phone number id is digits only');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'whatsapp', '{"phone_number_id": "1234567890"}', '{"token": "t0123456789"}') $$,
  '22000', 'Enter every key the first time.', 'the first save needs every key');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'whatsapp', '{"phone_number_id": "1234567890", "otp_languages": ["en", "fr"]}', '{"token": "t0123456789", "app_secret": "s0123456789"}') $$,
  '22000', null, 'only known languages for codes');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'whatsapp', '{"phone_number_id": "1234567890"}', '{"token": "t0123 456789", "app_secret": "s0123456789"}') $$,
  '22000', null, 'a key with a space inside is refused');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'razorpay', '{"key_id": "key_123456"}', '{"key_secret": "k0123456789", "webhook_secret": "w0123456789"}') $$,
  '22000', null, 'a Razorpay key id starts with rzp_');

-- Saving
select is(
  public.save_clinic_account(pg_temp.id('branch'), 'whatsapp',
    '{"phone_number_id": " 1234567890 ", "otp_languages": ["hi"]}', '{"token": "EAAtoken0123456789", "app_secret": "secret0123456789"}') - 'verify_token',
  '{"phone_number_id": "1234567890", "otp_template": "dantara_otp", "otp_languages": ["en", "hi"]}'::jsonb,
  'WhatsApp saved, with English always among the code languages');
select ok(
  (select settings ->> 'verify_token' from public.clinic_accounts where provider = 'whatsapp') ~ '^[0-9a-f]{32}$',
  'a webhook verify token is made for the owner to copy');
select lives_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'razorpay', '{"key_id": "rzp_test_ABC123xyz"}', '{"key_secret": "ksecret0123456", "webhook_secret": "whsecret0123456"}') $$,
  'Razorpay saved');
select lives_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'sms', '{"otp_template_id": "64ab12cd34ef"}', '{"auth_key": "msgkey0123456"}') $$,
  'SMS saved');

-- Nobody reads the keys back
select throws_ok(
  $$ select count(*) from vault.secrets $$,
  '42501', null, 'staff cannot see the stored keys, even encrypted');
select throws_ok(
  $$ select public.clinic_account_keys(pg_temp.id('org'), 'razorpay') $$,
  '42501', null, 'staff cannot call the function that reads keys');
select throws_ok(
  $$ select count(*) from vault.decrypted_secrets $$,
  '42501', null, 'staff cannot read Vault');
select is(
  (select count(*)::int from public.clinic_accounts where settings::text ~ 'secret0123456789|ksecret|msgkey'),
  0, 'no key is stored in the visible settings');
select is(
  (select count(*)::int from public.clinic_accounts where org_id = pg_temp.id('org')), 3, 'the owner sees the three accounts');
select pg_temp.become('f2');
select is(
  (select count(*)::int from public.clinic_accounts), 3, 'a manager sees which accounts are set up');
select pg_temp.become('f3');
select is((select count(*)::int from public.clinic_accounts), 0, 'front desk does not');
select pg_temp.become('f9');
select is((select count(*)::int from public.clinic_accounts), 0, 'another clinic does not');

-- Changing
select pg_temp.become('f1');
select throws_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'razorpay', '{"key_id": "rzp_live_NEW123xyz"}', '{}') $$,
  '22000', 'A new key ID needs its key secret too.', 'a new Razorpay key id needs its secret');
select lives_ok(
  $$ select public.save_clinic_account(pg_temp.id('branch'), 'whatsapp', '{"phone_number_id": "1234567890", "otp_template": "clinic_code"}', '{"token": "", "app_secret": null}') $$,
  'empty keys keep the saved ones');
select is(
  (select settings ->> 'otp_template' from public.clinic_accounts where provider = 'whatsapp'), 'clinic_code', 'settings replaced');

reset role;
set local role service_role;
select is(
  public.clinic_account_keys(pg_temp.id('org'), 'whatsapp') -> 'keys',
  '{"token": "EAAtoken0123456789", "app_secret": "secret0123456789"}'::jsonb,
  'the server functions read the keys, unchanged by a save with empty keys');
select is(
  public.clinic_account_keys(pg_temp.id('org'), 'razorpay') #>> '{settings,key_id}', 'rzp_test_ABC123xyz', 'and the settings');
select is(public.clinic_account_keys(pg_temp.id('other'), 'whatsapp'), null, 'a clinic without an account gets none');

-- Audit and removal
reset role;
select ok(
  exists (select 1 from public.audit_log where table_name = 'clinic_accounts' and org_id = pg_temp.id('org'))
  and not exists (select 1 from public.audit_log where table_name = 'clinic_accounts'
                  and coalesce(row_data, changed)::text ~ 'EAAtoken|secret0123456789|ksecret|msgkey'),
  'changes are in the audit log, without the keys');
insert into ctx select 'sms_secret', id from vault.secrets where name = 'clinic_account_' || pg_temp.id('org') || '_sms';
set local role authenticated;
select pg_temp.become('f1');
select lives_ok($$ select public.remove_clinic_account(pg_temp.id('branch'), 'sms') $$, 'the owner removes the SMS account');
reset role;
select is(
  (select count(*)::int from vault.secrets where id = pg_temp.id('sms_secret')), 0, 'its keys are deleted from Vault');
select isnt(pg_temp.id('sms_secret'), null, 'they were there before');

select * from finish();
rollback;
