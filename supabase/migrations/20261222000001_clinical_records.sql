-- Week 3: clinical records — visit notes with signing and addenda, immutable
-- prescriptions, findings that are superseded (never edited), attachment metadata.

alter table public.encounters
  add column treatment_done text,
  add column materials_used text,
  add column blood_pressure text check (blood_pressure is null or blood_pressure ~ '^\d{2,3}/\d{2,3}$'),
  add column updated_at timestamptz not null default now();

-- Signed notes are locked; corrections go in addenda.
create or replace function private.lock_signed_encounter() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'visit notes cannot be deleted' using errcode = '42501';
  end if;
  if old.signed_at is not null then
    raise exception 'a signed visit note cannot be changed; add an addendum' using errcode = '42501';
  end if;
  if new.signed_at is not null and (new.dentist_id is null or coalesce(new.chief_complaint, new.diagnosis, '') = '') then
    raise exception 'a visit note needs a dentist and a complaint or diagnosis before signing' using errcode = '22000';
  end if;
  new.updated_at := now();
  return new;
end $$;

create trigger encounters_lock before update or delete on public.encounters
  for each row execute function private.lock_signed_encounter();

create table public.encounter_addenda (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  encounter_id uuid not null references public.encounters (id),
  patient_id uuid not null references public.patients (id),
  text text not null check (length(trim(text)) > 0),
  author_id uuid references public.staff_members (id),
  created_at timestamptz not null default now()
);

alter table public.encounter_addenda enable row level security;
create policy encounter_addenda_read on public.encounter_addenda for select to authenticated
  using (org_id in (select private.my_org_ids()));
create policy encounter_addenda_insert on public.encounter_addenda for insert to authenticated
  with check (private.has_role(org_id, array['owner', 'dentist', 'assistant']));
create trigger encounter_addenda_immutable before update or delete on public.encounter_addenda
  for each row execute function private.forbid_change();
create trigger encounter_addenda_audit after insert on public.encounter_addenda
  for each row execute function private.audit_row();

-- Prescriptions are issued documents: never edited, re-issue instead.
create trigger prescriptions_immutable before update or delete on public.prescriptions
  for each row execute function private.forbid_change();
create trigger prescription_items_immutable before update or delete on public.prescription_items
  for each row execute function private.forbid_change();
create trigger prescription_items_audit after insert on public.prescription_items
  for each row execute function private.audit_row();

-- Findings: the only allowed change is marking one superseded.
create or replace function private.findings_supersede_only() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'findings cannot be deleted; mark them superseded' using errcode = '42501';
  end if;
  if old.superseded_at is not null
     or (to_jsonb(new) - 'superseded_at') is distinct from (to_jsonb(old) - 'superseded_at') then
    raise exception 'findings can only be marked superseded' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger tooth_findings_supersede_only before update or delete on public.tooth_findings
  for each row execute function private.findings_supersede_only();

alter table public.attachments
  add column file_name text,
  add column size_bytes bigint check (size_bytes is null or size_bytes between 1 and 26214400),
  add column uploaded_by uuid references public.staff_members (id);

-- Paths must be <org_id>/<patient_id>/<file>, matching the storage policy.
alter table public.attachments add constraint attachments_path_scoped
  check (storage_path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/.+$');
