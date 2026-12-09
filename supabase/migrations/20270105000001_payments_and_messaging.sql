-- Week 5: payments (counter and Razorpay), refunds, credit notes, daily cash-up,
-- WhatsApp message queue with consent checks, scheduled reminders and recalls,
-- and the actions a patient can take from a link (/p/<token>).
--
-- Who may do what:
--   * Staff record counter payments (always captured, stamped now).
--   * Only the service role (edge functions) creates pending gateway payments
--     and marks them captured or failed.
--   * Credit notes and cash-ups are created only through their RPCs.
--   * Patient-link actions are service-role-only functions; the edge function
--     verifies the token and one-time code first.

-- True for edge functions using the service key. (Not current_user: inside
-- security-definer triggers that is always the function owner.)
create or replace function private.is_service() returns boolean
language sql stable as $$ select coalesce(auth.role(), '') = 'service_role' $$;

-- ---------------------------------------------------------------------------
-- Payments
-- ---------------------------------------------------------------------------
alter table public.payments
  add column reference text,          -- UPI UTR / card slip typed by staff
  add column payment_url text,        -- Razorpay payment link (pending payments)
  add column gateway_payment_id text, -- Razorpay pay_... once paid
  add column note text;

-- What is still owed on an invoice: total - captured payments (net of refunds) - credit notes.
create or replace function private.invoice_outstanding(p_invoice uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select i.total_paise
       - coalesce((select sum(p.amount_paise - coalesce((select sum(r.amount_paise) from public.refunds r where r.payment_id = p.id), 0))
                     from public.payments p where p.invoice_id = i.id and p.status = 'captured'), 0)
       - coalesce((select sum(c.amount_paise) from public.credit_notes c where c.invoice_id = i.id), 0)
  from public.invoices i where i.id = p_invoice
$$;

create or replace function private.check_payment_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_inv public.invoices;
begin
  if (select org_id from public.patients where id = new.patient_id) is distinct from new.org_id
     or (select org_id from public.branches where id = new.branch_id) is distinct from new.org_id then
    raise exception 'patient and branch must belong to the organization' using errcode = '42501';
  end if;
  if new.invoice_id is not null then
    select * into v_inv from public.invoices where id = new.invoice_id;
    if v_inv.patient_id is distinct from new.patient_id or v_inv.status <> 'issued' then
      raise exception 'the invoice is not an issued invoice of this patient' using errcode = '22000';
    end if;
  end if;
  if not private.is_service() then
    -- Counter payments: received now, by the signed-in staff member, never pending.
    if new.status <> 'captured' or new.gateway is not null or new.cash_up_id is not null then
      raise exception 'staff record received payments only; payment links are created by the payment-link function'
        using errcode = '42501';
    end if;
    new.received_at := now();
    new.received_by := private.my_staff_id(new.org_id);
    if new.invoice_id is not null and new.amount_paise > private.invoice_outstanding(new.invoice_id) then
      raise exception 'payment is more than what is due on the invoice; record the rest as an advance'
        using errcode = '22000';
    end if;
  end if;
  return new;
end $$;

create trigger payments_check_insert before insert on public.payments
  for each row execute function private.check_payment_insert();

-- A payment changes only by: a pending link being paid or failing, or being
-- included in a cash-up. Staff may cancel (fail) a pending link.
create or replace function private.check_payment_update() returns trigger
language plpgsql as $$
declare
  v_keep text[] := array['status', 'gateway_payment_id', 'received_at', 'cash_up_id'];
begin
  if tg_op = 'DELETE' then
    raise exception 'payments cannot be deleted; refund instead' using errcode = '42501';
  end if;
  if (to_jsonb(new) - v_keep) <> (to_jsonb(old) - v_keep) then
    raise exception 'a payment cannot be edited; refund it and record it again' using errcode = '42501';
  end if;
  if new.status is distinct from old.status then
    if old.status <> 'pending' then
      raise exception 'a % payment cannot change status', old.status using errcode = '42501';
    end if;
    if new.status = 'captured' and not private.is_service() then
      raise exception 'only the payment gateway can mark a link paid' using errcode = '42501';
    end if;
  elsif (new.gateway_payment_id, new.received_at) is distinct from (old.gateway_payment_id, old.received_at) then
    raise exception 'a payment cannot be edited' using errcode = '42501';
  end if;
  if old.cash_up_id is not null and new.cash_up_id is distinct from old.cash_up_id then
    raise exception 'this payment is already in a closed cash-up' using errcode = '42501';
  end if;
  if new.cash_up_id is distinct from old.cash_up_id and new.status <> 'captured' then
    raise exception 'only received payments go into a cash-up' using errcode = '22000';
  end if;
  return new;
end $$;

create trigger payments_check_update before update or delete on public.payments
  for each row execute function private.check_payment_update();

-- ---------------------------------------------------------------------------
-- Refunds: never more than what is left of the payment; immutable.
-- ---------------------------------------------------------------------------
create or replace function private.check_refund_insert() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_pay public.payments;
begin
  select * into v_pay from public.payments where id = new.payment_id for update;
  if v_pay.org_id is distinct from new.org_id then
    raise exception 'payment belongs to another organization' using errcode = '42501';
  end if;
  if v_pay.status <> 'captured' then
    raise exception 'only a received payment can be refunded' using errcode = '22000';
  end if;
  if new.amount_paise > v_pay.amount_paise
       - coalesce((select sum(amount_paise) from public.refunds where payment_id = new.payment_id), 0) then
    raise exception 'refund is more than what is left of the payment' using errcode = '22000';
  end if;
  if length(trim(new.reason)) = 0 then
    raise exception 'a refund needs a reason' using errcode = '22000';
  end if;
  new.created_by := coalesce(new.created_by, private.my_staff_id(new.org_id));
  new.created_at := now();
  return new;
end $$;

create trigger refunds_check_insert before insert on public.refunds
  for each row execute function private.check_refund_insert();
create trigger refunds_immutable before update or delete on public.refunds
  for each row execute function private.forbid_change();

-- ---------------------------------------------------------------------------
-- Credit notes: own number series per branch per financial year (prefix + C).
-- ---------------------------------------------------------------------------
create table public.credit_note_series (
  branch_id uuid not null references public.branches (id),
  fy_start integer not null,
  last_seq integer not null default 0,
  primary key (branch_id, fy_start)
);
alter table public.credit_note_series enable row level security; -- only reached via issue_credit_note()

revoke insert, update, delete on public.credit_notes from authenticated;
create trigger credit_notes_immutable before update or delete on public.credit_notes
  for each row execute function private.forbid_change();

create or replace function public.issue_credit_note(p_invoice uuid, p_amount_paise bigint, p_reason text)
returns public.credit_notes
language plpgsql security definer set search_path = '' as $$
declare
  v_inv public.invoices;
  v_branch public.branches;
  v_fy int := private.fy_start(current_date);
  v_seq int;
  v_note public.credit_notes;
begin
  select * into v_inv from public.invoices where id = p_invoice for update;
  if v_inv.id is null or not private.has_role(v_inv.org_id, array['owner', 'manager', 'accountant']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'a credit note needs a reason' using errcode = '22000';
  end if;
  if p_amount_paise <= 0 or p_amount_paise > v_inv.total_paise
       - coalesce((select sum(amount_paise) from public.credit_notes where invoice_id = p_invoice), 0) then
    raise exception 'credit note is more than what is left on the invoice' using errcode = '22000';
  end if;
  select * into v_branch from public.branches where id = v_inv.branch_id;

  insert into public.credit_note_series (branch_id, fy_start, last_seq) values (v_branch.id, v_fy, 1)
  on conflict (branch_id, fy_start) do update set last_seq = public.credit_note_series.last_seq + 1
  returning last_seq into v_seq;

  insert into public.credit_notes (org_id, invoice_id, number, amount_paise, reason, created_by)
  values (
    v_inv.org_id, p_invoice,
    v_branch.invoice_prefix || 'C/' || lpad((v_fy % 100)::text, 2, '0') || '-' || lpad(((v_fy + 1) % 100)::text, 2, '0')
      || '/' || lpad(v_seq::text, 4, '0'),
    p_amount_paise, trim(p_reason), private.my_staff_id(v_inv.org_id))
  returning * into v_note;
  return v_note;
end $$;

-- ---------------------------------------------------------------------------
-- Cash-up: expected collections by method for the branch's business day,
-- counted cash, variance; every captured payment of the day is linked to it.
-- ---------------------------------------------------------------------------
revoke insert, update, delete on public.cash_up_sessions from authenticated;
create trigger cash_up_sessions_immutable before update or delete on public.cash_up_sessions
  for each row execute function private.forbid_change();

create or replace function public.close_cash_up(p_branch uuid, p_date date, p_counted_cash_paise bigint, p_note text default null)
returns public.cash_up_sessions
language plpgsql security definer set search_path = '' as $$
declare
  v_branch public.branches;
  v_expected jsonb;
  v_session public.cash_up_sessions;
begin
  select * into v_branch from public.branches where id = p_branch;
  if v_branch.id is null or not private.has_role(v_branch.org_id, array['owner', 'manager', 'front_desk', 'accountant']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_date > (now() at time zone v_branch.timezone)::date then
    raise exception 'a future day cannot be closed' using errcode = '22000';
  end if;
  if p_counted_cash_paise is null or p_counted_cash_paise < 0 then
    raise exception 'enter the cash counted in the drawer' using errcode = '22000';
  end if;

  with day_payments as (
    select method, amount_paise from public.payments
     where branch_id = p_branch and status = 'captured'
       and (received_at at time zone v_branch.timezone)::date = p_date
  ), day_refunds as (
    select r.method, -r.amount_paise as amount_paise
      from public.refunds r join public.payments p on p.id = r.payment_id
     where p.branch_id = p_branch and (r.created_at at time zone v_branch.timezone)::date = p_date
  )
  select coalesce(jsonb_object_agg(method, total), '{}') into v_expected
    from (select method, sum(amount_paise) as total from (select * from day_payments union all select * from day_refunds) x
          group by method) t;

  insert into public.cash_up_sessions (org_id, branch_id, business_date, expected, counted, variance_paise, note, closed_by)
  values (
    v_branch.org_id, p_branch, p_date, v_expected, jsonb_build_object('cash', p_counted_cash_paise),
    p_counted_cash_paise - coalesce((v_expected ->> 'cash')::bigint, 0), nullif(trim(p_note), ''),
    private.my_staff_id(v_branch.org_id))
  returning * into v_session;

  update public.payments set cash_up_id = v_session.id
   where branch_id = p_branch and status = 'captured' and cash_up_id is null
     and (received_at at time zone v_branch.timezone)::date = p_date;
  return v_session;
end $$;

-- ---------------------------------------------------------------------------
-- Messaging: a queue that the whatsapp-send function drains. Consent and
-- opt-outs are checked when a message is queued and again when it is sent.
-- ---------------------------------------------------------------------------
alter table public.message_log
  add column vars jsonb not null default '{}',
  add column body text,                 -- rendered text as sent (preview / SMS fallback)
  add column attempts integer not null default 0,
  add column send_after timestamptz not null default now(),
  add column reminder_kind text check (reminder_kind is null or reminder_kind in ('24h', '2h'));

create index message_log_queue_idx on public.message_log (status, send_after) where status = 'queued';
create unique index message_log_reminder_once on public.message_log (related_id, template_key, reminder_kind)
  where reminder_kind is not null;

create or replace function private.whatsapp_allowed(p_patient uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
      select 1 from public.consents c
       where c.patient_id = p_patient and c.purpose = 'whatsapp_messages' and c.withdrawn_at is null)
     and not exists (
      select 1 from public.opt_outs o join public.patients p on p.org_id = o.org_id and p.phone = o.phone
       where p.id = p_patient and o.channel = 'whatsapp')
$$;

create or replace function private.enqueue(
  p_patient uuid, p_key text, p_related_type text, p_related_id uuid, p_vars jsonb, p_reminder text default null
) returns public.message_log
language plpgsql security definer set search_path = '' as $$
declare
  v_patient public.patients;
  v_row public.message_log;
begin
  select * into v_patient from public.patients where id = p_patient;
  if not exists (select 1 from public.message_templates where org_id = v_patient.org_id and key = p_key and active) then
    raise exception 'the % message template is switched off', p_key using errcode = '22000';
  end if;
  insert into public.message_log (org_id, patient_id, template_key, channel, to_phone, status, related_type, related_id, vars, reminder_kind)
  values (
    v_patient.org_id, p_patient, p_key, 'whatsapp', v_patient.phone,
    case when private.whatsapp_allowed(p_patient) then 'queued' else 'skipped_no_consent' end,
    p_related_type, p_related_id, coalesce(p_vars, '{}'), p_reminder)
  on conflict (related_id, template_key, reminder_kind) where reminder_kind is not null do nothing
  returning * into v_row;
  return v_row;
end $$;

-- Recalls carry no link (there is no online booking yet): databases created
-- before this change get the new default wording. It needs WhatsApp approval
-- as recall_v2.
update public.message_templates
   set wa_template_name = 'recall_v2',
       body_preview = 'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Call {{phone}} to book a visit.'
 where key = 'recall' and wa_template_name = 'recall_v1'
   and body_preview = 'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Book a slot: {{link}}';

-- Staff queue a message (plan share, payment link, receipt, post-op, recall...).
-- Links are created when the message is sent, so raw tokens are never stored.
create or replace function public.queue_message(
  p_patient uuid, p_key text, p_related_type text default null, p_related_id uuid default null, p_vars jsonb default '{}'
) returns public.message_log
language plpgsql security definer set search_path = '' as $$
declare v_org uuid;
begin
  select org_id into v_org from public.patients where id = p_patient;
  if v_org is null or v_org not in (select private.my_org_ids()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if p_related_type is not null and p_related_type not in ('appointment', 'treatment_plan', 'invoice', 'payment', 'recall', 'encounter') then
    raise exception 'unknown related type %', p_related_type using errcode = '22000';
  end if;
  return private.enqueue(p_patient, p_key, p_related_type, p_related_id, p_vars);
end $$;

-- The same for edge functions (receipts after a gateway payment, OTP-free flows).
create or replace function public.enqueue_message_service(
  p_patient uuid, p_key text, p_related_type text, p_related_id uuid, p_vars jsonb default '{}'
) returns public.message_log
language sql security definer set search_path = '' as $$
  select * from private.enqueue(p_patient, p_key, p_related_type, p_related_id, p_vars)
$$;

-- A new future booking (not a walk-in) gets a confirmation message.
create or replace function private.queue_booking_confirmation() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'booked' and new.source <> 'walk_in' and new.starts_at > now()
     and exists (select 1 from public.message_templates where org_id = new.org_id and key = 'appointment_confirmation' and active) then
    perform private.enqueue(new.patient_id, 'appointment_confirmation', 'appointment', new.id, '{}');
  end if;
  return null;
end $$;

create trigger appointments_queue_confirmation after insert on public.appointments
  for each row execute function private.queue_booking_confirmation();

-- Reminders: the day before (within 24 h) and 2 hours before, each once.
-- Patients without consent are skipped silently (no log row per reminder).
create or replace function private.queue_due_reminders(p_now timestamptz default now()) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v_count int := 0;
  a record;
begin
  for a in
    select ap.id, ap.patient_id, ap.org_id,
           case when ap.starts_at <= p_now + interval '2 hours' then '2h' else '24h' end as kind
      from public.appointments ap
     where ap.status in ('booked', 'confirmed')
       and ap.starts_at > p_now and ap.starts_at <= p_now + interval '24 hours'
       and private.whatsapp_allowed(ap.patient_id)
       and exists (select 1 from public.message_templates t where t.org_id = ap.org_id and t.key = 'appointment_reminder' and t.active)
  loop
    if (private.enqueue(a.patient_id, 'appointment_reminder', 'appointment', a.id, '{}', a.kind)).id is not null then
      v_count := v_count + 1;
    end if;
  end loop;
  return v_count;
end $$;

-- Recalls due within a week get one WhatsApp message and move to "messaged".
create or replace function private.queue_due_recalls(p_today date default current_date) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v_count int := 0;
  r record;
begin
  for r in
    select rc.id, rc.patient_id, rc.reason from public.recalls rc
     where rc.status = 'due' and rc.due_date <= p_today + 7
       and private.whatsapp_allowed(rc.patient_id)
       and exists (select 1 from public.message_templates t where t.org_id = rc.org_id and t.key = 'recall' and t.active)
  loop
    perform private.enqueue(r.patient_id, 'recall', 'recall', r.id, jsonb_build_object('reason', r.reason));
    update public.recalls set status = 'messaged' where id = r.id;
    v_count := v_count + 1;
  end loop;
  return v_count;
end $$;

-- Schedules, when pg_cron is available (Supabase: enable it under Database → Extensions).
-- The whatsapp-send function is scheduled separately because it needs the
-- project URL and service key from Vault; see README.
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('dantara-reminders', '*/10 * * * *', 'select private.queue_due_reminders(now())');
    perform cron.schedule('dantara-recalls', '30 3 * * *', 'select private.queue_due_recalls(current_date)'); -- 09:00 IST
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Patient links
-- ---------------------------------------------------------------------------
alter table public.patient_access_tokens
  add column otp_sha256 text,
  add column otp_expires_at timestamptz,
  add column otp_attempts integer not null default 0,
  add column revoked_at timestamptz;

alter table public.appointments add column reschedule_requested_at timestamptz;

-- Plan decisions: one core used by staff (in clinic) and by patient links.
create or replace function private.decide_plan(
  p_plan uuid, p_version integer, p_selection jsonb, p_accepted uuid[], p_signed_name text, p_signature_path text,
  p_consent_version text, p_consent_sha256 text, p_channel text, p_staff uuid, p_ip inet, p_user_agent text
) returns text
language plpgsql security definer set search_path = '' as $$
declare
  v public.treatment_plans;
  v_chosen uuid[];
  v_status text;
  v_consent uuid;
begin
  select * into v from public.treatment_plans where id = p_plan for update;
  if v.status <> 'presented' or v.current_version <> p_version then
    raise exception 'the plan has changed since it was shown; present it again' using errcode = '22000';
  end if;
  if exists (
    select 1 from public.plan_items
     where plan_id = p_plan and status <> 'declined' and option_group is not null
       and not coalesce(p_selection ? option_group, false)) then
    raise exception 'choose an option for every set of alternatives' using errcode = '22000';
  end if;

  select coalesce(array_agg(id), '{}') into v_chosen from public.plan_items
   where plan_id = p_plan and status <> 'declined'
     and (option_group is null or p_selection ->> option_group = option_key);

  p_accepted := coalesce(p_accepted, '{}');
  if not (p_accepted <@ v_chosen) then
    raise exception 'accepted items must belong to the chosen options' using errcode = '22000';
  end if;
  if exists (select 1 from public.plan_items where id = any (v_chosen) and status = 'completed' and not (id = any (p_accepted))) then
    raise exception 'treatment already done cannot be declined' using errcode = '22000';
  end if;

  v_status := case
    when cardinality(p_accepted) = 0 then 'declined'
    when cardinality(p_accepted) < cardinality(v_chosen) then 'partially_accepted'
    else 'accepted' end;

  if v_status <> 'declined' then
    if coalesce(trim(p_signed_name), '') = '' or p_consent_version is null or p_consent_sha256 !~ '^[0-9a-f]{64}$' then
      raise exception 'the patient must sign to accept the plan' using errcode = '22000';
    end if;
    -- In clinic the patient signs on screen; on a link they type their name after a one-time code.
    if p_channel = 'in_clinic' and p_signature_path is null then
      raise exception 'the patient must sign to accept the plan' using errcode = '22000';
    end if;
    if p_signature_path is not null and p_signature_path not like v.org_id::text || '/' || v.patient_id::text || '/%' then
      raise exception 'signature must be stored with the patient''s files' using errcode = '42501';
    end if;
    insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel, captured_by, signature_path, ip, user_agent)
    values (v.org_id, v.patient_id, 'treatment_plan', p_consent_version, p_consent_sha256, p_channel, p_staff,
            p_signature_path, p_ip, p_user_agent)
    returning id into v_consent;
  end if;

  insert into public.plan_acceptances
    (org_id, plan_id, version, selection, accepted_item_ids, consent_id, channel, signed_name, signature_path, ip, user_agent)
  values (v.org_id, p_plan, p_version, p_selection, p_accepted, v_consent, p_channel, nullif(trim(p_signed_name), ''),
          p_signature_path, p_ip, p_user_agent);

  update public.plan_items set status = 'declined'
   where plan_id = p_plan and status in ('planned', 'scheduled') and not (id = any (p_accepted));

  perform set_config('dantara.plan_rpc', 'on', true);
  update public.treatment_plans
     set status = v_status, accepted_at = case when v_status = 'declined' then null else now() end
   where id = p_plan;
  perform set_config('dantara.plan_rpc', 'off', true);
  return v_status;
end $$;

-- Staff entry point (same signature as week 4).
create or replace function public.record_plan_decision(
  p_plan uuid,
  p_version integer,
  p_selection jsonb,
  p_accepted uuid[],
  p_signed_name text default null,
  p_signature_path text default null,
  p_consent_version text default null,
  p_consent_sha256 text default null
) returns text
language plpgsql security definer set search_path = '' as $$
declare v_org uuid;
begin
  select org_id into v_org from public.treatment_plans where id = p_plan;
  if v_org is null or not private.has_role(v_org, array['owner', 'manager', 'dentist', 'assistant', 'front_desk']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return private.decide_plan(p_plan, p_version, p_selection, p_accepted, p_signed_name, p_signature_path,
    p_consent_version, p_consent_sha256, 'in_clinic', private.my_staff_id(v_org), null, null);
end $$;

-- The token row behind a link, if it is live. Codes are required for plans and documents.
create or replace function private.live_token(p_token_sha256 text, p_purpose text, p_need_otp boolean)
returns public.patient_access_tokens
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens;
begin
  select * into t from public.patient_access_tokens where token_sha256 = p_token_sha256;
  if t.id is null or t.revoked_at is not null or t.expires_at < now() or t.purpose <> p_purpose then
    raise exception 'this link has expired; ask the clinic for a new one' using errcode = '42501';
  end if;
  if p_need_otp and t.otp_verified_at is null then
    raise exception 'enter the code sent to your phone first' using errcode = '42501';
  end if;
  return t;
end $$;

create or replace function public.decide_plan_via_link(
  p_token_sha256 text, p_version integer, p_selection jsonb, p_accepted uuid[], p_signed_name text,
  p_consent_version text, p_consent_sha256 text, p_ip inet default null, p_user_agent text default null
) returns text
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens;
begin
  t := private.live_token(p_token_sha256, 'plan', true);
  update public.patient_access_tokens set used_at = now() where id = t.id;
  return private.decide_plan(t.entity_id, p_version, p_selection, p_accepted, p_signed_name, null,
    p_consent_version, p_consent_sha256, 'patient_link', null, p_ip, p_user_agent);
end $$;

-- Confirm, cancel or ask to reschedule an appointment from its link.
create or replace function public.appointment_action_via_link(p_token_sha256 text, p_action text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t public.patient_access_tokens;
  a public.appointments;
begin
  t := private.live_token(p_token_sha256, 'appointment', false);
  select * into a from public.appointments where id = t.entity_id for update;
  if a.starts_at <= now() or a.status not in ('booked', 'confirmed') then
    raise exception 'this appointment can no longer be changed online; please call the clinic' using errcode = '22000';
  end if;
  if p_action = 'confirm' then
    update public.appointments set status = 'confirmed' where id = a.id and status = 'booked';
  elsif p_action = 'cancel' then
    update public.appointments set status = 'cancelled', cancelled_reason = 'Cancelled by the patient from their link'
     where id = a.id;
  elsif p_action = 'reschedule' then
    -- Staff pick the new time; the request shows on the schedule and waitlist.
    update public.appointments set reschedule_requested_at = now() where id = a.id;
    insert into public.waitlist (org_id, branch_id, patient_id, procedure_id, note)
    values (a.org_id, a.branch_id, a.patient_id, a.procedure_id,
            'Asked to reschedule the visit on ' || to_char(a.starts_at at time zone 'Asia/Kolkata', 'DD Mon, HH12:MI AM'));
  else
    raise exception 'unknown action %', p_action using errcode = '22000';
  end if;
  update public.patient_access_tokens set used_at = now() where id = t.id;
  return (select status from public.appointments where id = a.id);
end $$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant execute on function public.issue_credit_note(uuid, bigint, text) to authenticated;
grant execute on function public.close_cash_up(uuid, date, bigint, text) to authenticated;
grant execute on function public.queue_message(uuid, text, text, uuid, jsonb) to authenticated;
revoke execute on function public.issue_credit_note(uuid, bigint, text) from anon;
revoke execute on function public.close_cash_up(uuid, date, bigint, text) from anon;
revoke execute on function public.queue_message(uuid, text, text, uuid, jsonb) from anon;

-- Patient-link actions: only edge functions (service role) after checking the token.
revoke execute on function public.decide_plan_via_link(text, integer, jsonb, uuid[], text, text, text, inet, text) from public, anon, authenticated;
revoke execute on function public.appointment_action_via_link(text, text) from public, anon, authenticated;
revoke execute on function public.enqueue_message_service(uuid, text, text, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.enqueue_message_service(uuid, text, text, uuid, jsonb) to service_role;
grant execute on function public.decide_plan_via_link(text, integer, jsonb, uuid[], text, text, text, inet, text) to service_role;
grant execute on function public.appointment_action_via_link(text, text) to service_role;
