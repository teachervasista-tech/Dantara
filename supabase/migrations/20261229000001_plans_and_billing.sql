-- Week 4: treatment plan versions and patient decisions, plan locking once
-- decided, and stricter invoicing (completed items only, billed once, GST
-- re-checked, GSTIN required for taxable lines).

-- current_version is now "last version shown to the patient"; 0 = never shown.
alter table public.treatment_plans alter column current_version set default 0;
update public.treatment_plans p set current_version = 0
  where not exists (select 1 from public.treatment_plan_versions v where v.plan_id = p.id);

-- ---------------------------------------------------------------------------
-- Plans: status moves only through present_plan / record_plan_decision.
-- ---------------------------------------------------------------------------
create or replace function private.in_plan_rpc() returns boolean
language sql stable as $$ select coalesce(current_setting('dantara.plan_rpc', true), '') = 'on' $$;

create or replace function private.guard_treatment_plans() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'treatment plans cannot be deleted' using errcode = '42501';
  end if;
  if not private.in_plan_rpc() then
    if new.current_version is distinct from old.current_version
       or (new.status is distinct from old.status and new.status in ('presented', 'accepted', 'partially_accepted', 'declined')) then
      raise exception 'present or decide a plan with present_plan / record_plan_decision' using errcode = '42501';
    end if;
    if new.status = 'draft' and old.status not in ('draft', 'presented') then
      raise exception 'a decided plan cannot be reopened; start a new plan' using errcode = '42501';
    end if;
    if new.status = 'completed' and old.status not in ('accepted', 'partially_accepted', 'completed') then
      raise exception 'only an accepted plan can be completed' using errcode = '42501';
    end if;
  end if;
  if (new.plan_discount_paise, new.title) is distinct from (old.plan_discount_paise, old.title) then
    if old.status not in ('draft', 'presented') then
      raise exception 'an accepted or declined plan cannot be changed' using errcode = '42501';
    end if;
    new.status := 'draft'; -- the patient must see the new version before deciding
  end if;
  return new;
end $$;

create trigger treatment_plans_guard before update or delete on public.treatment_plans
  for each row execute function private.guard_treatment_plans();

-- Plan items: edits only while the plan is open; a presented plan goes back to draft.
-- Status-only changes (scheduling, completing, declining) are always allowed
-- except out of the final states.
create or replace function private.guard_plan_items() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_plan_id uuid;
  v_status text;
begin
  if tg_op = 'DELETE' then v_plan_id := old.plan_id; else v_plan_id := new.plan_id; end if;
  select status into v_status from public.treatment_plans where id = v_plan_id for update;

  if tg_op = 'UPDATE' then
    if new.plan_id <> old.plan_id or new.org_id <> old.org_id then
      raise exception 'plan items cannot move between plans' using errcode = '42501';
    end if;
    if (to_jsonb(new) - 'status' - 'completed_at') = (to_jsonb(old) - 'status' - 'completed_at') then
      if new.status is distinct from old.status and old.status in ('completed', 'declined') then
        raise exception 'a % item cannot change status', old.status using errcode = '42501';
      end if;
      return new;
    end if;
  end if;
  if tg_op = 'DELETE' and old.status <> 'planned' then
    raise exception 'only planned items can be removed' using errcode = '42501';
  end if;
  if v_status not in ('draft', 'presented') then
    raise exception 'this plan was already decided; add further treatment to a new plan' using errcode = '42501';
  end if;
  if v_status = 'presented' then
    update public.treatment_plans set status = 'draft' where id = v_plan_id;
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end $$;

create trigger plan_items_guard before insert or update or delete on public.plan_items
  for each row execute function private.guard_plan_items();

-- Removing a planned item from an open plan (the guard checks the plan state).
create policy plan_items_delete on public.plan_items for delete to authenticated
  using (private.has_role(org_id, array['owner', 'manager', 'dentist', 'assistant']));

-- An accepted plan is completed when nothing is left to do.
create or replace function private.complete_finished_plan() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status in ('completed', 'declined') and old.status is distinct from new.status then
    update public.treatment_plans p set status = 'completed'
     where p.id = new.plan_id and p.status in ('accepted', 'partially_accepted')
       and not exists (select 1 from public.plan_items i where i.plan_id = p.id and i.status in ('planned', 'scheduled'));
  end if;
  return null;
end $$;

create trigger plan_items_complete_plan after update of status on public.plan_items
  for each row execute function private.complete_finished_plan();

-- ---------------------------------------------------------------------------
-- present_plan: stores an immutable snapshot and marks the plan presented.
-- Presenting an unchanged plan again returns the same version.
-- ---------------------------------------------------------------------------
create or replace function public.present_plan(p_plan uuid, p_snapshot jsonb, p_total_paise bigint) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v public.treatment_plans;
  v_version int;
  v_items jsonb := p_snapshot -> 'plan' -> 'items';
begin
  select * into v from public.treatment_plans where id = p_plan for update;
  if v.id is null or not private.has_role(v.org_id, array['owner', 'manager', 'dentist', 'assistant']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if v.status not in ('draft', 'presented') then
    raise exception 'this plan was already decided' using errcode = '42501';
  end if;
  if not exists (select 1 from public.plan_items where plan_id = p_plan and status <> 'declined') then
    raise exception 'add at least one procedure before presenting the plan' using errcode = '22000';
  end if;
  if v.status = 'presented' then
    return v.current_version;
  end if;

  -- The snapshot must show exactly the items, prices and discounts on file.
  if jsonb_typeof(v_items) is distinct from 'array'
     or jsonb_array_length(v_items) <> (select count(*) from public.plan_items where plan_id = p_plan)
     or coalesce((p_snapshot -> 'plan' ->> 'plan_discount_paise')::bigint, 0) <> v.plan_discount_paise
     or exists (
       select 1 from public.plan_items i where i.plan_id = p_plan and not exists (
         select 1 from jsonb_array_elements(v_items) s
          where s ->> 'id' = i.id::text
            and (s ->> 'price_paise')::bigint = i.price_paise
            and (s ->> 'discount_paise')::bigint = i.discount_paise
            and (s ->> 'gst_rate_bps')::int = i.gst_rate_bps
            and s ->> 'status' = i.status
            and (s ->> 'phase')::int = i.phase
            and (s ->> 'option_group') is not distinct from i.option_group
            and (s ->> 'option_key') is not distinct from i.option_key)) then
    raise exception 'the plan changed while it was being presented; refresh and try again' using errcode = '22000';
  end if;

  v_version := v.current_version + 1;
  insert into public.treatment_plan_versions (org_id, plan_id, version, snapshot, total_paise, created_by)
  values (v.org_id, p_plan, v_version, p_snapshot, p_total_paise, private.my_staff_id(v.org_id));

  perform set_config('dantara.plan_rpc', 'on', true);
  update public.treatment_plans
     set status = 'presented', current_version = v_version, presented_at = now()
   where id = p_plan;
  perform set_config('dantara.plan_rpc', 'off', true);
  return v_version;
end $$;

-- ---------------------------------------------------------------------------
-- record_plan_decision: the patient accepts all, part or none of the version
-- they were shown. Accepting needs a signature and records treatment consent.
-- ---------------------------------------------------------------------------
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
declare
  v public.treatment_plans;
  v_chosen uuid[];
  v_status text;
  v_consent uuid;
  v_staff uuid;
begin
  select * into v from public.treatment_plans where id = p_plan for update;
  if v.id is null or not private.has_role(v.org_id, array['owner', 'manager', 'dentist', 'assistant', 'front_desk']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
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
  v_staff := private.my_staff_id(v.org_id);

  if v_status <> 'declined' then
    if coalesce(trim(p_signed_name), '') = '' or p_signature_path is null
       or p_consent_version is null or p_consent_sha256 is null then
      raise exception 'the patient must sign to accept the plan' using errcode = '22000';
    end if;
    if p_signature_path not like v.org_id::text || '/' || v.patient_id::text || '/%' then
      raise exception 'signature must be stored with the patient''s files' using errcode = '42501';
    end if;
    insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel, captured_by, signature_path)
    values (v.org_id, v.patient_id, 'treatment_plan', p_consent_version, p_consent_sha256, 'in_clinic', v_staff, p_signature_path)
    returning id into v_consent;
  end if;

  insert into public.plan_acceptances (org_id, plan_id, version, selection, accepted_item_ids, consent_id, channel, signed_name, signature_path)
  values (v.org_id, p_plan, p_version, p_selection, p_accepted, v_consent, 'in_clinic', nullif(trim(p_signed_name), ''), p_signature_path);

  update public.plan_items set status = 'declined'
   where plan_id = p_plan and status in ('planned', 'scheduled') and not (id = any (p_accepted));

  perform set_config('dantara.plan_rpc', 'on', true);
  update public.treatment_plans
     set status = v_status, accepted_at = case when v_status = 'declined' then null else now() end
   where id = p_plan;
  perform set_config('dantara.plan_rpc', 'off', true);
  return v_status;
end $$;

grant execute on function public.present_plan(uuid, jsonb, bigint) to authenticated;
grant execute on function public.record_plan_decision(uuid, integer, jsonb, uuid[], text, text, text, text) to authenticated;
revoke execute on function public.present_plan(uuid, jsonb, bigint) from anon;
revoke execute on function public.record_plan_decision(uuid, integer, jsonb, uuid[], text, text, text, text) from anon;

-- ---------------------------------------------------------------------------
-- Invoicing
-- ---------------------------------------------------------------------------

-- A plan item is billed at most once. (Mistakes are reversed with credit notes,
-- which keep the original invoice line.)
create unique index invoice_lines_plan_item_once on public.invoice_lines (plan_item_id) where plan_item_id is not null;

-- Per-line GST must match the rate (within a paisa for the CGST/SGST split).
alter table public.invoice_lines add constraint invoice_lines_tax_matches_rate check (
  abs((cgst_paise + sgst_paise + igst_paise) - round(taxable_paise * gst_rate_bps / 10000.0)) <= 1
  and (cgst_paise = 0 and sgst_paise = 0 or igst_paise = 0)
);

create or replace function public.issue_invoice(p_invoice jsonb, p_lines jsonb) returns public.invoices
language plpgsql security definer set search_path = '' as $$
declare
  v_branch public.branches;
  v_date date := coalesce((p_invoice ->> 'invoice_date')::date, current_date);
  v_fy int := private.fy_start(v_date);
  v_patient uuid := (p_invoice ->> 'patient_id')::uuid;
  v_seq int;
  v_number text;
  v_inv public.invoices;
  v_line jsonb;
  v_item uuid;
begin
  select * into v_branch from public.branches where id = (p_invoice ->> 'branch_id')::uuid;
  if v_branch.id is null
     or not private.has_role(v_branch.org_id, array['owner', 'manager', 'dentist', 'front_desk', 'accountant']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if (select org_id from public.patients where id = v_patient) is distinct from v_branch.org_id then
    raise exception 'patient belongs to another organization' using errcode = '42501';
  end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) = 0 then
    raise exception 'an invoice needs at least one line' using errcode = '22000';
  end if;
  if v_branch.gstin is null and exists (
       select 1 from jsonb_array_elements(p_lines) l where coalesce((l ->> 'gst_rate_bps')::int, 0) > 0) then
    raise exception 'add the clinic GSTIN before billing taxable items' using errcode = '22000';
  end if;

  -- Plan items must be this patient's, completed, and not billed before.
  for v_line in select * from jsonb_array_elements(p_lines) loop
    v_item := (v_line ->> 'plan_item_id')::uuid;
    if v_item is not null and not exists (
         select 1 from public.plan_items i join public.treatment_plans p on p.id = i.plan_id
          where i.id = v_item and p.patient_id = v_patient and i.status = 'completed') then
      raise exception 'only completed treatment for this patient can be billed' using errcode = '22000';
    end if;
  end loop;

  insert into public.invoice_series (branch_id, fy_start, last_seq) values (v_branch.id, v_fy, 1)
  on conflict (branch_id, fy_start) do update set last_seq = public.invoice_series.last_seq + 1
  returning last_seq into v_seq;

  v_number := v_branch.invoice_prefix || '/' || lpad((v_fy % 100)::text, 2, '0') || '-'
              || lpad(((v_fy + 1) % 100)::text, 2, '0') || '/' || lpad(v_seq::text, 5, '0');

  insert into public.invoices (
    org_id, branch_id, patient_id, plan_id, number, invoice_date, supply_type, place_of_supply,
    customer_gstin, taxable_paise, cgst_paise, sgst_paise, igst_paise, total_paise, issued_by)
  values (
    v_branch.org_id, v_branch.id, v_patient, (p_invoice ->> 'plan_id')::uuid,
    v_number, v_date, p_invoice ->> 'supply_type', coalesce(p_invoice ->> 'place_of_supply', v_branch.state_code),
    p_invoice ->> 'customer_gstin',
    (p_invoice ->> 'taxable_paise')::bigint, coalesce((p_invoice ->> 'cgst_paise')::bigint, 0),
    coalesce((p_invoice ->> 'sgst_paise')::bigint, 0), coalesce((p_invoice ->> 'igst_paise')::bigint, 0),
    (p_invoice ->> 'total_paise')::bigint, private.my_staff_id(v_branch.org_id))
  returning * into v_inv;

  for v_line in select * from jsonb_array_elements(p_lines) loop
    insert into public.invoice_lines (
      org_id, invoice_id, plan_item_id, description, sac_hsn, quantity, unit_price_paise, discount_paise,
      gst_rate_bps, taxable_paise, cgst_paise, sgst_paise, igst_paise, total_paise)
    values (
      v_branch.org_id, v_inv.id, (v_line ->> 'plan_item_id')::uuid, v_line ->> 'description', v_line ->> 'sac_hsn',
      coalesce((v_line ->> 'quantity')::int, 1), (v_line ->> 'unit_price_paise')::bigint,
      coalesce((v_line ->> 'discount_paise')::bigint, 0), coalesce((v_line ->> 'gst_rate_bps')::int, 0),
      (v_line ->> 'taxable_paise')::bigint, coalesce((v_line ->> 'cgst_paise')::bigint, 0),
      coalesce((v_line ->> 'sgst_paise')::bigint, 0), coalesce((v_line ->> 'igst_paise')::bigint, 0),
      (v_line ->> 'total_paise')::bigint);
  end loop;

  if (select coalesce(sum(total_paise), 0) from public.invoice_lines where invoice_id = v_inv.id) <> v_inv.total_paise
     or (select coalesce(sum(taxable_paise), 0) from public.invoice_lines where invoice_id = v_inv.id) <> v_inv.taxable_paise then
    raise exception 'invoice lines do not add up to the invoice total' using errcode = '22000';
  end if;
  if v_inv.supply_type = 'intra_state' and v_inv.igst_paise <> 0
     or v_inv.supply_type = 'inter_state' and (v_inv.cgst_paise <> 0 or v_inv.sgst_paise <> 0) then
    raise exception 'tax split does not match supply type' using errcode = '22000';
  end if;

  return v_inv;
end $$;

-- Issued invoices and their lines are never edited (cancellation is the only change).
create or replace function private.invoices_cancel_only() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' or (to_jsonb(new) - 'status') <> (to_jsonb(old) - 'status') or old.status = 'cancelled' then
    raise exception 'issued invoices cannot be changed; issue a credit note' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger invoices_cancel_only before update or delete on public.invoices
  for each row execute function private.invoices_cancel_only();
create trigger invoice_lines_immutable before update or delete on public.invoice_lines
  for each row execute function private.forbid_change();
