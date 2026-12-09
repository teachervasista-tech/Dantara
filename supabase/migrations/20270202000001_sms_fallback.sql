-- SMS fallback through MSG91. A WhatsApp message that fails (the number is
-- not on WhatsApp, or sending keeps failing) is queued again as an SMS, once,
-- when:
--   * the patient's messaging consent covers SMS (wording v2 or later),
--   * the patient has not opted out on either channel,
--   * the message type has an SMS template registered on DLT (Indian rules:
--     every business SMS must match an approved template), and
--   * the WhatsApp message is less than 12 hours old (an old reminder is no use).
-- whatsapp-send drains both channels.

alter table public.message_templates
  add column sms_template_id text check (sms_template_id is null or sms_template_id ~ '^[A-Za-z0-9_-]{4,64}$'),
  add column sms_body text check (sms_body is null or length(sms_body) between 1 and 1000);

comment on column public.message_templates.sms_template_id is
  'MSG91 template id for the DLT-approved SMS; null means this message is never sent by SMS.';
comment on column public.message_templates.sms_body is
  'The SMS wording with {{variables}}, exactly as registered on DLT and in MSG91 (variables as ##name##).';

alter table public.message_log
  add column fallback_for uuid references public.message_log (id);

-- One SMS per failed WhatsApp message.
create unique index message_log_one_fallback on public.message_log (fallback_for) where fallback_for is not null;

-- Suggested wording for DLT registration. SMS cannot take replies here, so
-- reminders carry the appointment link (confirm, cancel or move) instead of "Reply 1".
create or replace function private.default_sms_body(p_key text) returns text
language sql immutable set search_path = '' as $$
  select case p_key
    when 'appointment_confirmation' then 'Hi {{name}}, your appointment at {{clinic}} is on {{datetime}}. Confirm or change: {{link}}'
    when 'appointment_reminder' then 'Reminder: {{name}}, your dental appointment at {{clinic}} is on {{datetime}}. Confirm or change: {{link}}'
    when 'plan_share' then 'Hi {{name}}, your treatment plan from {{clinic}} is ready: {{link}}'
    when 'post_op' then 'Care instructions after your {{procedure}} at {{clinic}}: {{link}} Call {{phone}} if you have concerns.'
    when 'payment_link' then 'Hi {{name}}, pay {{amount}} to {{clinic}} securely: {{link}}'
    when 'receipt' then 'Thank you {{name}}. {{clinic}} received {{amount}}. Receipt: {{link}}'
    when 'review_request' then 'Hi {{name}}, how was your visit to {{clinic}}? Tell us: {{link}}'
    when 'recall' then 'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Call {{phone}} to book a visit.'
  end
$$;

create or replace function private.message_templates_default_sms() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.sms_body is null then
    new.sms_body := private.default_sms_body(new.key);
  end if;
  return new;
end $$;

create trigger message_templates_default_sms
  before insert on public.message_templates
  for each row execute function private.message_templates_default_sms();

update public.message_templates set sms_body = private.default_sms_body(key) where sms_body is null;

-- Consent wording v1 named only WhatsApp; v2 adds SMS. STOP on either channel stops both.
create or replace function private.sms_allowed(p_patient uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
      select 1 from public.consents c
       where c.patient_id = p_patient and c.purpose = 'whatsapp_messages' and c.withdrawn_at is null
         and c.version <> 'v1')
     and not exists (
      select 1 from public.opt_outs o join public.patients p on p.org_id = o.org_id and p.phone = o.phone
       where p.id = p_patient)
$$;

create or replace function private.queue_sms_fallback() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.channel = 'whatsapp' and new.status = 'failed' and old.status is distinct from 'failed'
     and new.patient_id is not null
     and new.created_at > now() - interval '12 hours'
     and private.sms_allowed(new.patient_id)
     and exists (
       select 1 from public.message_templates t
        where t.org_id = new.org_id and t.key = new.template_key and t.active
          and t.sms_template_id is not null and t.sms_body is not null) then
    insert into public.message_log
      (org_id, patient_id, template_key, channel, to_phone, status, related_type, related_id, vars, fallback_for)
    values
      (new.org_id, new.patient_id, new.template_key, 'sms', new.to_phone, 'queued', new.related_type, new.related_id,
       new.vars, new.id)
    on conflict (fallback_for) where fallback_for is not null do nothing;
  end if;
  return null;
end $$;

create trigger message_log_sms_fallback
  after update of status on public.message_log
  for each row execute function private.queue_sms_fallback();
