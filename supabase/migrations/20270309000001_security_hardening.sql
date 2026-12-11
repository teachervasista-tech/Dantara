-- Closes gaps that only someone calling the API directly could use:
--   * a record can only point to records of the same clinic,
--   * one-time codes are limited per link per day, and counted safely,
--   * only owners give access to clinical records,
--   * staff choose what to send a patient, but not the link or the values in it,
--   * plan versions and decisions are written only through their functions,
--   * the file store itself limits the size and type of files.

-- ---------------------------------------------------------------------------
-- Same clinic. Row-level security checks a row's own org_id; these keys check
-- that everything it points to has the same one. Each single-column key is
-- replaced, not added to: the API needs one key per relationship to join on.
-- ---------------------------------------------------------------------------
do $$
declare
  r record;
  v_unique text;
begin
  for r in
    select c.conname, c.conrelid::regclass as child, c.confrelid::regclass as parent, p.relname as parent_name, a.attname as col
      from pg_constraint c
      join pg_class p on p.oid = c.confrelid
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where c.contype = 'f' and c.connamespace = 'public'::regnamespace and cardinality(c.conkey) = 1
       and exists (select 1 from pg_attribute where attrelid = c.conrelid and attname = 'org_id' and not attisdropped)
       and exists (select 1 from pg_attribute where attrelid = c.confrelid and attname = 'org_id' and not attisdropped)
     order by c.oid
  loop
    v_unique := r.parent_name || '_org_id_id_key';
    if not exists (select 1 from pg_constraint where conname = v_unique and connamespace = 'public'::regnamespace) then
      execute format('alter table %s add constraint %I unique (org_id, id)', r.parent, v_unique);
    end if;
    execute format('alter table %s drop constraint %I', r.child, r.conname);
    execute format('alter table %s add constraint %I foreign key (org_id, %I) references %s (org_id, id)',
      r.child, r.conname, r.col, r.parent);
  end loop;
end $$;

-- A file belongs to the clinic and patient in its path.
alter table public.attachments drop constraint attachments_path_scoped;
alter table public.attachments add constraint attachments_path_scoped
  check (storage_path like org_id::text || '/' || patient_id::text || '/_%');

-- ---------------------------------------------------------------------------
-- Plan versions and decisions: only present_plan, record_plan_decision and the
-- patient's link write them. A decision's signature is readable by all staff,
-- so it must be a signature and not some other file of the patient.
-- ---------------------------------------------------------------------------
drop policy treatment_plan_versions_insert on public.treatment_plan_versions;
drop policy treatment_plan_versions_update on public.treatment_plan_versions;
drop policy plan_acceptances_insert on public.plan_acceptances;
drop policy plan_acceptances_update on public.plan_acceptances;
revoke insert, update on public.treatment_plan_versions, public.plan_acceptances from authenticated;

alter table public.plan_acceptances add constraint plan_acceptances_signature_is_drawing
  check (signature_path is null or signature_path like '%.svg');

-- ---------------------------------------------------------------------------
-- Staff. People join by invitation only. Owners, dentists and assistants read
-- clinical records, so only an owner gives someone one of those roles.
-- ---------------------------------------------------------------------------
drop policy staff_members_insert on public.staff_members;
drop policy staff_members_owner_guard_insert on public.staff_members;
revoke insert on public.staff_members from authenticated;

drop policy staff_invites_insert on public.staff_invites;
create policy staff_invites_insert on public.staff_invites for insert to authenticated
  with check (private.has_role(org_id, array['owner'])
              or (private.has_role(org_id, array['manager']) and role in ('manager', 'front_desk', 'accountant')));

create or replace function private.guard_staff_update() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if current_setting('dantara.accepting_invite', true) = 'on' then return new; end if;
  if new.org_id <> old.org_id or new.user_id <> old.user_id then
    raise exception 'A staff record cannot move to another person or clinic.' using errcode = '22000';
  end if;
  if auth.uid() is not null and old.user_id = auth.uid() and (new.role <> old.role or not new.active) then
    raise exception 'You cannot change your own role or switch yourself off. Ask another owner.' using errcode = '22000';
  end if;
  if auth.uid() is not null and new.role in ('owner', 'dentist', 'assistant')
     and (new.role <> old.role or (new.active and not old.active))
     and not private.has_role(old.org_id, array['owner']) then
    raise exception 'Only an owner can give access to clinical records.' using errcode = '42501';
  end if;
  if old.role = 'owner' and old.active and (new.role <> 'owner' or not new.active)
     and not exists (select 1 from public.staff_members
                      where org_id = old.org_id and role = 'owner' and active and id <> old.id) then
    raise exception 'The clinic needs at least one active owner.' using errcode = '22000';
  end if;
  return new;
end $$;

-- An invitation is only ever revoked, so its role cannot be changed after it
-- was checked.
create or replace function private.guard_invite_update() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.accepted_at is not null then
    raise exception 'This invitation has already been used.' using errcode = '22000';
  end if;
  if current_setting('dantara.accepting_invite', true) = 'on' then return new; end if;
  if old.revoked_at is not null or new.revoked_at is null
     or (to_jsonb(new) - 'revoked_at') is distinct from (to_jsonb(old) - 'revoked_at') then
    raise exception 'Invitations can only be revoked here.' using errcode = '42501';
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------------------
-- Messages from staff. The record must be the patient's own, and the values
-- come from that record: otherwise the clinic's number could be used to send a
-- misleading link, or one patient's plan to another.
-- ---------------------------------------------------------------------------
drop function public.queue_message(uuid, text, text, uuid, jsonb);

create function public.queue_message(
  p_patient uuid, p_key text, p_related_type text default null, p_related_id uuid default null
) returns public.message_log
language plpgsql security definer set search_path = '' as $$
declare
  v_org uuid;
  v_owner uuid; -- the patient the related record belongs to
  v_vars jsonb := '{}';
begin
  select org_id into v_org from public.patients where id = p_patient;
  if v_org is null or v_org not in (select private.my_org_ids()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  if p_related_type is not null or p_related_id is not null then
    case coalesce(p_related_type, '')
      when 'appointment' then select patient_id into v_owner from public.appointments where id = p_related_id;
      when 'treatment_plan' then select patient_id into v_owner from public.treatment_plans where id = p_related_id;
      when 'invoice' then select patient_id into v_owner from public.invoices where id = p_related_id;
      when 'payment' then select patient_id into v_owner from public.payments where id = p_related_id;
      when 'recall' then select patient_id into v_owner from public.recalls where id = p_related_id;
      when 'encounter' then select patient_id into v_owner from public.encounters where id = p_related_id;
      else raise exception 'unknown related type %', p_related_type using errcode = '22000';
    end case;
    if v_owner is distinct from p_patient then
      raise exception 'that record is not this patient''s' using errcode = '42501';
    end if;
  end if;

  if p_key = 'payment_link' then
    select jsonb_build_object('link', payment_url) into v_vars from public.payments
     where id = p_related_id and p_related_type = 'payment' and status = 'pending' and payment_url is not null;
    if v_vars is null then
      raise exception 'There is no open payment link to send.' using errcode = '22000';
    end if;
  elsif p_key = 'post_op' then
    select jsonb_build_object('procedure', coalesce(pr.name, 'visit')) into v_vars
      from public.appointments a left join public.procedures pr on pr.id = a.procedure_id
     where a.id = p_related_id and p_related_type = 'appointment';
  elsif p_key = 'recall' then
    select jsonb_build_object('reason', reason) into v_vars from public.recalls
     where id = p_related_id and p_related_type = 'recall';
  end if;
  return private.enqueue(p_patient, p_key, p_related_type, p_related_id, coalesce(v_vars, '{}'));
end $$;

revoke execute on function public.queue_message(uuid, text, text, uuid) from public, anon;
grant execute on function public.queue_message(uuid, text, text, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- One-time codes. The row is locked while a try is counted, so many tries sent
-- at once cannot slip past the limit. Per link: 5 codes and 10 wrong tries in
-- a day. A clinic can always send the patient a new link.
-- ---------------------------------------------------------------------------
alter table public.patient_access_tokens
  add column otp_day_start timestamptz,
  add column otp_day_sent integer not null default 0,
  add column otp_day_wrong integer not null default 0;

create function private.locked_code_link(p_token_sha256 text) returns public.patient_access_tokens
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens;
begin
  select * into t from public.patient_access_tokens
   where token_sha256 = p_token_sha256 and purpose in ('plan', 'documents')
     and revoked_at is null and expires_at > now()
   for update;
  if t.id is null then
    raise exception 'this link has expired; ask the clinic for a new one' using errcode = '42501';
  end if;
  if t.otp_day_start is null or t.otp_day_start <= now() - interval '24 hours' then
    update public.patient_access_tokens set otp_day_start = now(), otp_day_sent = 0, otp_day_wrong = 0
     where id = t.id returning * into t;
  end if;
  return t;
end $$;

-- Stores a new code (as a hash) before it is sent: 'ok', 'wait' (one a minute)
-- or 'limit'.
create function public.start_link_code(p_token_sha256 text, p_code_sha256 text) returns text
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens := private.locked_code_link(p_token_sha256);
begin
  if t.otp_day_sent >= 5 or t.otp_day_wrong >= 10 then return 'limit'; end if;
  if t.otp_expires_at > now() + interval '9 minutes' then return 'wait'; end if;
  update public.patient_access_tokens
     set otp_sha256 = p_code_sha256, otp_expires_at = now() + interval '10 minutes', otp_attempts = 0,
         otp_day_sent = otp_day_sent + 1
   where id = t.id;
  return 'ok';
end $$;

-- 'ok', 'wrong', 'expired', 'locked' (5 wrong tries: ask for a new code),
-- 'limit' (too many today) or 'none' (no code was asked for).
create function public.check_link_code(p_token_sha256 text, p_code_sha256 text) returns text
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens := private.locked_code_link(p_token_sha256);
begin
  if t.otp_day_wrong >= 10 then return 'limit'; end if;
  if t.otp_sha256 is null or t.otp_expires_at is null then return 'none'; end if;
  if t.otp_attempts >= 5 then return 'locked'; end if;
  if t.otp_expires_at < now() then return 'expired'; end if;
  if t.otp_sha256 is distinct from p_code_sha256 then
    update public.patient_access_tokens
       set otp_attempts = otp_attempts + 1, otp_day_wrong = otp_day_wrong + 1 where id = t.id;
    return 'wrong';
  end if;
  update public.patient_access_tokens
     set otp_verified_at = now(), otp_sha256 = null, otp_expires_at = null where id = t.id;
  return 'ok';
end $$;

revoke execute on function private.locked_code_link(text) from public, anon, authenticated;
revoke execute on function public.start_link_code(text, text) from public, anon, authenticated;
revoke execute on function public.check_link_code(text, text) from public, anon, authenticated;
grant execute on function public.start_link_code(text, text) to service_role;
grant execute on function public.check_link_code(text, text) to service_role;

-- ---------------------------------------------------------------------------
-- Files: the same limits as attachmentProblem() in the app, plus signatures.
-- ---------------------------------------------------------------------------
update storage.buckets
   set file_size_limit = 25 * 1024 * 1024,
       allowed_mime_types = array[
         'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf',
         'application/dicom', 'application/zip', 'model/stl', 'image/svg+xml']
 where id = 'clinical';
