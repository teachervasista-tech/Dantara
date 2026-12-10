-- Clinical privacy:
--   * visit notes, charts, prescriptions and files are read only by clinical
--     roles (until now, by everyone on staff),
--   * only the treating dentist signs a visit note,
--   * notes and prescriptions carry the name of the person who wrote them,
--   * a consent record only ever changes by being withdrawn.

-- ---------------------------------------------------------------------------
-- Who may read what
-- ---------------------------------------------------------------------------
create or replace function private.my_org_ids_as(p_roles text[]) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select org_id from public.staff_members where user_id = auth.uid() and active and role = any (p_roles)
$$;
grant execute on function private.my_org_ids_as(text[]) to authenticated;

do $$
declare t text;
begin
  foreach t in array array['encounters', 'encounter_addenda', 'tooth_findings', 'prescriptions', 'prescription_items', 'attachments'] loop
    execute format('drop policy %I on public.%I', t || '_read', t);
    execute format(
      'create policy %I on public.%I for select to authenticated using (org_id in (select private.my_org_ids_as(array[''owner'', ''dentist'', ''assistant''])))',
      t || '_read', t);
  end loop;
end $$;

-- The front desk records alerts at registration and has to see them;
-- accountants have no need to.
drop policy medical_alerts_read on public.medical_alerts;
create policy medical_alerts_read on public.medical_alerts for select to authenticated
  using (org_id in (select private.my_org_ids_as(array['owner', 'manager', 'dentist', 'assistant', 'front_desk'])));

-- Files follow the same rule. The one exception is the signature on an
-- accepted plan: staff who present plans store it, and it prints on the plan.
create index plan_acceptances_signature_idx on public.plan_acceptances (signature_path) where signature_path is not null;

drop policy clinical_read on storage.objects;
create policy clinical_read on storage.objects for select to authenticated
  using (bucket_id = 'clinical' and (
    (storage.foldername(name))[1]::uuid in (select private.my_org_ids_as(array['owner', 'dentist', 'assistant']))
    or (
      (storage.foldername(name))[1]::uuid in (select private.my_org_ids())
      and exists (select 1 from public.plan_acceptances a where a.signature_path = objects.name)
    )));

drop policy clinical_write on storage.objects;
create policy clinical_write on storage.objects for insert to authenticated
  with check (bucket_id = 'clinical' and (
    private.has_role((storage.foldername(name))[1]::uuid, array['owner', 'dentist', 'assistant'])
    or (private.has_role((storage.foldername(name))[1]::uuid, array['manager', 'front_desk']) and name like '%.svg')));

-- ---------------------------------------------------------------------------
-- Signing. auth.uid() is null only for the service role and migrations.
-- ---------------------------------------------------------------------------
create or replace function private.lock_signed_encounter() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'visit notes cannot be deleted' using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' then
    if old.signed_at is not null then
      raise exception 'a signed visit note cannot be changed; add an addendum' using errcode = '42501';
    end if;
    new.updated_at := now();
  end if;
  if new.signed_at is not null then
    if new.dentist_id is null or coalesce(new.chief_complaint, new.diagnosis, '') = '' then
      raise exception 'a visit note needs a dentist and a complaint or diagnosis before signing' using errcode = '22000';
    end if;
    if auth.uid() is not null and (
         new.dentist_id is distinct from private.my_staff_id(new.org_id)
         or not private.has_role(new.org_id, array['owner', 'dentist'])) then
      raise exception 'Only the treating dentist can sign this visit note.' using errcode = '42501';
    end if;
    if auth.uid() is not null then
      new.signed_at := now(); -- the server's clock, not the caller's
    end if;
  end if;
  return new;
end $$;

drop trigger encounters_lock on public.encounters;
create trigger encounters_lock before insert or update or delete on public.encounters
  for each row execute function private.lock_signed_encounter();

-- The author is whoever is signed in, whatever the app sends.
create or replace function private.stamp_author() returns trigger
language plpgsql set search_path = '' as $$
begin
  if auth.uid() is not null then
    new.created_at := now();
    if tg_table_name = 'prescriptions' then
      new.prescribed_by := private.my_staff_id(new.org_id);
    else
      new.author_id := private.my_staff_id(new.org_id);
    end if;
  end if;
  return new;
end $$;

create trigger prescriptions_author before insert on public.prescriptions
  for each row execute function private.stamp_author();
create trigger encounter_addenda_author before insert on public.encounter_addenda
  for each row execute function private.stamp_author();

-- ---------------------------------------------------------------------------
-- Consent: the record is evidence. It can be withdrawn once, and never edited.
-- ---------------------------------------------------------------------------
create or replace function private.consents_guard() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'consent records cannot be deleted' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' then
    if auth.uid() is not null then
      new.granted_at := now();
      new.withdrawn_at := null;
      new.captured_by := private.my_staff_id(new.org_id);
    end if;
    return new;
  end if;
  if old.withdrawn_at is not null or new.withdrawn_at is null
     or (to_jsonb(new) - 'withdrawn_at') is distinct from (to_jsonb(old) - 'withdrawn_at') then
    raise exception 'a consent record can only be withdrawn' using errcode = '42501';
  end if;
  new.withdrawn_at := now();
  return new;
end $$;

create trigger consents_guard before insert or update or delete on public.consents
  for each row execute function private.consents_guard();

-- Someone who no longer agrees to their details being used gets no messages
-- either. Messages already waiting are checked again before they are sent.
create or replace function private.consents_withdraw_messages() returns trigger
language plpgsql set search_path = '' as $$
begin
  update public.consents set withdrawn_at = now()
   where patient_id = new.patient_id and purpose = 'whatsapp_messages' and withdrawn_at is null;
  return null;
end $$;

create trigger consents_withdraw_messages after update of withdrawn_at on public.consents
  for each row when (new.purpose = 'data_processing' and new.withdrawn_at is not null)
  execute function private.consents_withdraw_messages();
