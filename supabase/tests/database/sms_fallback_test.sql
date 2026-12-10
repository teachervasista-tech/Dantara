-- pgTAP tests for the SMS fallback: a failed WhatsApp message is queued again
-- as an SMS, once, only with SMS consent, no opt-out and an SMS template.
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e1', 'owner-e@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic E', 'Main', '29', 'EMN', 'Dr E'));
insert into public.patients (org_id, full_name, phone) values
  ((select v from ctx where k = 'org'), 'Asha Rao', '9876543210'),     -- consent v2: WhatsApp and SMS
  ((select v from ctx where k = 'org'), 'Ravi Kumar', '9876500001'),   -- consent v1: WhatsApp only
  ((select v from ctx where k = 'org'), 'Leela Das', '9876500002');    -- consent v2, replied STOP
insert into ctx select 'asha', id from public.patients where full_name = 'Asha Rao';
insert into ctx select 'ravi', id from public.patients where full_name = 'Ravi Kumar';
insert into ctx select 'leela', id from public.patients where full_name = 'Leela Das';
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel)
select (select v from ctx where k = 'org'), id, 'whatsapp_messages', case when full_name = 'Ravi Kumar' then 'v1' else 'v2' end,
       repeat('ab', 32), 'in_clinic'
  from public.patients;

select is((select count(*)::int from public.message_templates where language = 'en' and sms_body is not null), 8,
  'every message type comes with suggested SMS wording');
select is((select count(*)::int from public.message_templates where sms_template_id is not null), 0,
  'and no SMS template id until the clinic registers one');

-- The clinic registers the reminder SMS on DLT.
update public.message_templates set sms_template_id = '65f1c0a2d6fc0512' where key = 'appointment_reminder' and language = 'en';
select throws_ok($$update public.message_templates set sms_template_id = 'not valid!' where key = 'recall'$$,
  '23514', null, 'an SMS template id is letters and digits');

reset role;
insert into public.opt_outs (org_id, phone, channel, source)
values ((select v from ctx where k = 'org'), '9876500002', 'whatsapp', 'whatsapp_reply');

create function pg_temp.wa(p_patient text, p_key text default 'appointment_reminder', p_age interval default '0') returns uuid
language sql as $$
  insert into public.message_log (org_id, patient_id, template_key, channel, to_phone, status, vars, created_at)
  select org_id, id, p_key, 'whatsapp', phone, 'queued', '{"x":"1"}', now() - p_age
    from public.patients where id = (select v from ctx where k = p_patient)
  returning id
$$;
create function pg_temp.sms_for(p_message uuid) returns int language sql as $$
  select count(*)::int from public.message_log where fallback_for = p_message and channel = 'sms'
$$;

insert into ctx select 'm1', pg_temp.wa('asha');
update public.message_log set status = 'delivered' where id = (select v from ctx where k = 'm1');
select is(pg_temp.sms_for((select v from ctx where k = 'm1')), 0, 'a delivered WhatsApp message needs no SMS');

update public.message_log set status = 'failed', error = 'Message undeliverable' where id = (select v from ctx where k = 'm1');
select is(pg_temp.sms_for((select v from ctx where k = 'm1')), 1, 'a failed WhatsApp message is queued again as an SMS');
select results_eq(
  $$select status, template_key, to_phone, vars from public.message_log where fallback_for = (select v from ctx where k = 'm1')$$,
  $$values ('queued'::text, 'appointment_reminder'::text, '9876543210'::text, '{"x":"1"}'::jsonb)$$,
  'the SMS carries the same message, number and values');

-- Failing again (for example a late webhook) does not queue a second SMS.
update public.message_log set status = 'queued' where id = (select v from ctx where k = 'm1');
update public.message_log set status = 'failed' where id = (select v from ctx where k = 'm1');
select is(pg_temp.sms_for((select v from ctx where k = 'm1')), 1, 'one SMS per WhatsApp message');

-- A failed SMS does not start anything new.
update public.message_log set status = 'failed' where fallback_for = (select v from ctx where k = 'm1');
select is((select count(*)::int from public.message_log where channel = 'sms'), 1, 'a failed SMS is not retried as another SMS');

insert into ctx select 'm2', pg_temp.wa('ravi');
update public.message_log set status = 'failed' where id = (select v from ctx where k = 'm2');
select is(pg_temp.sms_for((select v from ctx where k = 'm2')), 0, 'no SMS when consent named only WhatsApp (v1)');

insert into ctx select 'm3', pg_temp.wa('leela');
update public.message_log set status = 'failed' where id = (select v from ctx where k = 'm3');
select is(pg_temp.sms_for((select v from ctx where k = 'm3')), 0, 'no SMS after STOP on WhatsApp');

insert into ctx select 'm4', pg_temp.wa('asha', 'recall');
update public.message_log set status = 'failed' where id = (select v from ctx where k = 'm4');
select is(pg_temp.sms_for((select v from ctx where k = 'm4')), 0, 'no SMS for a message without an SMS template');

insert into ctx select 'm5', pg_temp.wa('asha', 'appointment_reminder', '13 hours');
update public.message_log set status = 'failed' where id = (select v from ctx where k = 'm5');
select is(pg_temp.sms_for((select v from ctx where k = 'm5')), 0, 'no SMS for a WhatsApp message more than 12 hours old');

select * from finish();
rollback;
