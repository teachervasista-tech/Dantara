-- pgTAP tests for Telugu: drafts come switched off, English stays the
-- fallback, and the patient's language does not change who may be messaged.
begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000f1', 'owner-f@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic F', 'Main', '29', 'FMN', 'Dr F'));

-- Treatment names and after-care.
select is((select count(*)::int from public.procedures where coalesce(translations #>> '{te,name}', '') = ''), 0,
  'every standard procedure has a Telugu name');
select is((select count(*)::int from public.procedures
            where (aftercare is null) <> (translations #>> '{te,aftercare}' = '')), 0,
  'after-care is in Telugu exactly where it is in English');
select is((select count(*)::int from public.procedures
            where aftercare is not null
              and cardinality(string_to_array(aftercare, e'\n'))
               <> cardinality(string_to_array(translations #>> '{te,aftercare}', e'\n'))), 0,
  'with the same number of steps');
select is((select count(*)::int from public.procedures where translations #>> '{te,checked}' <> 'false'), 0,
  'and none is marked as checked');
insert into public.procedures (org_id, code, name, price_paise) values ((select v from ctx where k = 'org'), 'XYZ', 'Own treatment', 100);
select is((select translations from public.procedures where code = 'XYZ'), '{}'::jsonb, 'a clinic''s own treatment starts without one');
select throws_ok($$update public.procedures set translations = '[]' where code = 'XYZ'$$, '23514', null, 'translations are kept by language');

-- Messages.
select is((select count(*)::int from public.message_templates where language = 'te'), 8, 'every message has a Telugu version');
select is((select count(*)::int from public.message_templates where language = 'te' and (active or sms_template_id is not null)), 0,
  'switched off, with no SMS template');
select is((select count(*)::int from public.message_templates t join public.message_templates e
             on e.org_id = t.org_id and e.key = t.key and e.language = 'en'
            where t.language = 'te' and t.wa_template_name = e.wa_template_name), 8,
  'under the same WhatsApp template name');
select is((select count(*)::int from public.message_templates t join public.message_templates e
             on e.org_id = t.org_id and e.key = t.key and e.language = 'en'
            where t.language = 'te'
              and (select array_agg(distinct m[1] order by m[1]) from regexp_matches(t.body_preview, '\{\{(\w+)\}\}', 'g') m)
                  is distinct from
                  (select array_agg(distinct m[1] order by m[1]) from regexp_matches(e.body_preview, '\{\{(\w+)\}\}', 'g') m)), 0,
  'with the same placeholders as the English');

select is((select count(*)::int from public.message_templates where key = 'appointment_confirmation'
            and wa_template_name = 'appt_confirm_v2' and body_preview like '%{{phone}}%'), 2,
  'the confirmation gives a number to call, in both languages');
select is((select count(*)::int from public.message_templates where body_preview ~ '\m2\M'), 0,
  'no message asks for a reply of 2, which nothing acts on');
select is((select count(*)::int from public.message_templates where key in ('appointment_confirmation', 'appointment_reminder')
            and sms_body like '%{{phone}}%' and sms_body not like '%{{link}}%'), 4,
  'the SMS confirmation and reminder give a number to call, in both languages, and need no patient website');

update public.message_templates set active = true where key = 'recall' and language = 'te';
select ok((select active from public.message_templates where key = 'recall' and language = 'te'), 'Telugu can be switched on');
update public.message_templates set active = false where key = 'recall' and language = 'en';
select ok(not (select active from public.message_templates where key = 'recall' and language = 'te'),
  'switching the English message off stops the Telugu one');
select throws_ok($$update public.message_templates set active = true where key = 'recall' and language = 'te'$$,
  '22000', 'switch on the English message first', 'Telugu cannot be on without English');

-- SMS.
insert into public.patients (org_id, full_name, phone, preferred_language) values
  ((select v from ctx where k = 'org'), 'Sita Devi', '9876543211', 'te'),    -- agreed to the Telugu v2 wording
  ((select v from ctx where k = 'org'), 'Anil Rao', '9876543212', 'en'),     -- v2
  ((select v from ctx where k = 'org'), 'Gita Rani', '9876543213', 'te');    -- v1: WhatsApp only
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel)
select org_id, id, 'whatsapp_messages',
       case full_name when 'Sita Devi' then 'v2-te' when 'Anil Rao' then 'v2' else 'v1' end, repeat('ab', 32), 'in_clinic'
  from public.patients;

reset role;
select ok(private.sms_allowed((select id from public.patients where full_name = 'Sita Devi')), 'consent to the Telugu v2 wording covers SMS');
select ok(not private.sms_allowed((select id from public.patients where full_name = 'Gita Rani')), 'and v1 still does not');

create function pg_temp.sms_after_failure(p_name text) returns int language plpgsql as $$
declare v_id uuid; v_count int;
begin
  insert into public.message_log (org_id, patient_id, template_key, channel, to_phone, status, vars)
  select org_id, id, 'post_op', 'whatsapp', phone, 'queued', '{}' from public.patients where full_name = p_name
  returning id into v_id;
  update public.message_log set status = 'failed' where id = v_id;
  select count(*) into v_count from public.message_log where fallback_for = v_id;
  return v_count;
end $$;
-- Only the Telugu SMS is registered.
update public.message_templates set active = true, sms_template_id = '65f1c0a2d6fc0513' where key = 'post_op' and language = 'te';
select is(pg_temp.sms_after_failure('Sita Devi'), 1, 'a Telugu reader gets the Telugu SMS');
select is(pg_temp.sms_after_failure('Anil Rao'), 0, 'an English reader does not get an SMS because of the Telugu one');
update public.message_templates set active = false where key = 'post_op' and language = 'te';
select is(pg_temp.sms_after_failure('Sita Devi'), 0, 'nor anyone once it is switched off');

select * from finish();
rollback;
