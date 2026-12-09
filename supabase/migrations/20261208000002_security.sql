-- Row-level security, role checks, audit log and core RPCs.

-- ---------------------------------------------------------------------------
-- Membership helpers (security definer so they can read staff_members under RLS)
-- ---------------------------------------------------------------------------
create or replace function private.my_org_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select org_id from public.staff_members where user_id = auth.uid() and active
$$;

create or replace function private.has_role(p_org uuid, p_roles text[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff_members
    where user_id = auth.uid() and org_id = p_org and active and role = any (p_roles)
  )
$$;

create or replace function private.my_staff_id(p_org uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select id from public.staff_members where user_id = auth.uid() and org_id = p_org and active
$$;

grant usage on schema private to authenticated;
grant execute on all functions in schema private to authenticated;

-- ---------------------------------------------------------------------------
-- RLS: every member can read their org's rows; writes depend on role.
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
  -- table => roles allowed to insert/update
  write_roles jsonb := jsonb_build_object(
    'branches',               '["owner","manager"]',
    'chairs',                 '["owner","manager"]',
    'staff_members',          '["owner","manager"]',
    'procedures',             '["owner","manager"]',
    'message_templates',      '["owner","manager"]',
    'patients',               '["owner","manager","dentist","assistant","front_desk"]',
    'patient_family_links',   '["owner","manager","dentist","assistant","front_desk"]',
    'medical_alerts',         '["owner","manager","dentist","assistant","front_desk"]',
    'consents',               '["owner","manager","dentist","assistant","front_desk"]',
    'appointments',           '["owner","manager","dentist","assistant","front_desk"]',
    'waitlist',               '["owner","manager","dentist","assistant","front_desk"]',
    'recalls',                '["owner","manager","dentist","assistant","front_desk"]',
    'encounters',             '["owner","dentist","assistant"]',
    'tooth_findings',         '["owner","dentist","assistant"]',
    'prescriptions',          '["owner","dentist"]',
    'prescription_items',     '["owner","dentist"]',
    'attachments',            '["owner","dentist","assistant"]',
    'treatment_plans',        '["owner","manager","dentist","assistant"]',
    'plan_items',             '["owner","manager","dentist","assistant"]',
    'treatment_plan_versions','["owner","manager","dentist","assistant"]',
    'plan_acceptances',       '["owner","manager","dentist","assistant","front_desk"]',
    'payments',               '["owner","manager","dentist","front_desk","accountant"]',
    'cash_up_sessions',       '["owner","manager","front_desk","accountant"]',
    'refunds',                '["owner","manager","accountant"]',
    'credit_notes',           '["owner","manager","accountant"]'
  );
  read_only text[] := array['invoices', 'invoice_lines', 'message_log', 'opt_outs', 'patient_access_tokens'];
  roles text;
begin
  for t in select jsonb_object_keys(write_roles) union all select unnest(read_only) loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy %I on public.%I for select to authenticated using (org_id in (select private.my_org_ids()))',
      t || '_read', t);
    if write_roles ? t then
      roles := (select string_agg(quote_literal(r), ',') from jsonb_array_elements_text((write_roles ->> t)::jsonb) r);
      execute format(
        'create policy %I on public.%I for insert to authenticated with check (private.has_role(org_id, array[%s]))',
        t || '_insert', t, roles);
      execute format(
        'create policy %I on public.%I for update to authenticated using (private.has_role(org_id, array[%s])) with check (private.has_role(org_id, array[%s]))',
        t || '_update', t, roles, roles);
    end if;
  end loop;
end $$;

-- Only owners may create or promote owners (managers can manage other staff).
create policy staff_members_owner_guard_insert on public.staff_members as restrictive for insert to authenticated
  with check (role <> 'owner' or private.has_role(org_id, array['owner']));
create policy staff_members_owner_guard_update on public.staff_members as restrictive for update to authenticated
  using (role <> 'owner' or private.has_role(org_id, array['owner']))
  with check (role <> 'owner' or private.has_role(org_id, array['owner']));

-- No deletes from the client anywhere: records are soft-deleted or reversed.
-- (No delete policies exist, so RLS denies deletes.)

alter table public.organizations enable row level security;
create policy organizations_read on public.organizations for select to authenticated
  using (id in (select private.my_org_ids()));
create policy organizations_update on public.organizations for update to authenticated
  using (private.has_role(id, array['owner'])) with check (private.has_role(id, array['owner']));

alter table public.invoice_series enable row level security; -- only reached via issue_invoice()

-- Plan versions are immutable once written.
create or replace function private.forbid_change() returns trigger
language plpgsql as $$
begin
  raise exception '% is append-only', tg_table_name using errcode = '42501';
end $$;

create trigger treatment_plan_versions_immutable before update or delete on public.treatment_plan_versions
  for each row execute function private.forbid_change();
create trigger plan_acceptances_immutable before update or delete on public.plan_acceptances
  for each row execute function private.forbid_change();

-- ---------------------------------------------------------------------------
-- Audit log: append-only, written by triggers and by log_patient_access().
-- ---------------------------------------------------------------------------
create table public.audit_log (
  id bigint generated always as identity primary key,
  org_id uuid not null,
  actor uuid,          -- auth.users id; null for service/system
  action text not null check (action in ('insert', 'update', 'delete', 'view')),
  table_name text not null,
  row_id uuid,
  patient_id uuid,
  changed jsonb,       -- for updates: only the columns that changed (old/new)
  row_data jsonb,      -- for inserts/deletes: the full row
  at timestamptz not null default now()
);
create index audit_log_org_at_idx on public.audit_log (org_id, at desc);
create index audit_log_patient_idx on public.audit_log (patient_id, at desc);

alter table public.audit_log enable row level security;
create policy audit_log_owner_read on public.audit_log for select to authenticated
  using (private.has_role(org_id, array['owner']));

create trigger audit_log_append_only before update or delete on public.audit_log
  for each row execute function private.forbid_change();
revoke update, delete, truncate on public.audit_log from authenticated, anon;

create or replace function private.audit_row() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  old_j jsonb := case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) end;
  new_j jsonb := case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) end;
  rec jsonb := coalesce(new_j, old_j);
  diff jsonb;
begin
  if tg_op = 'UPDATE' then
    select jsonb_object_agg(k, jsonb_build_object('old', old_j -> k, 'new', new_j -> k))
      into diff
      from jsonb_object_keys(new_j) k
      where new_j -> k is distinct from old_j -> k;
    if diff is null then return new; end if;
  end if;

  insert into public.audit_log (org_id, actor, action, table_name, row_id, patient_id, changed, row_data)
  values (
    (rec ->> 'org_id')::uuid,
    auth.uid(),
    lower(tg_op),
    tg_table_name,
    case when rec ? 'id' then (rec ->> 'id')::uuid end,
    case when tg_table_name = 'patients' then (rec ->> 'id')::uuid else (rec ->> 'patient_id')::uuid end,
    diff,
    case when tg_op <> 'UPDATE' then rec end
  );
  return coalesce(new, old);
end $$;

do $$
declare t text;
begin
  foreach t in array array[
    'patients', 'medical_alerts', 'consents', 'appointments', 'encounters', 'tooth_findings',
    'prescriptions', 'attachments', 'treatment_plans', 'plan_items', 'plan_acceptances',
    'invoices', 'payments', 'refunds', 'credit_notes', 'cash_up_sessions', 'staff_members', 'procedures'
  ] loop
    execute format(
      'create trigger %I after insert or update or delete on public.%I for each row execute function private.audit_row()',
      t || '_audit', t);
  end loop;
end $$;

-- Called by the app whenever a patient record is opened.
create or replace function public.log_patient_access(p_patient uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_org uuid;
begin
  select org_id into v_org from public.patients where id = p_patient;
  if v_org is null or v_org not in (select private.my_org_ids()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into public.audit_log (org_id, actor, action, table_name, row_id, patient_id)
  values (v_org, auth.uid(), 'view', 'patients', p_patient, p_patient);
end $$;

-- ---------------------------------------------------------------------------
-- Onboarding: create an organization, its first branch, and make the caller owner.
-- ---------------------------------------------------------------------------
create or replace function public.create_organization(
  p_name text, p_branch_name text, p_state_code text, p_invoice_prefix text, p_display_name text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_org uuid; v_branch uuid;
begin
  if auth.uid() is null then raise exception 'sign in first' using errcode = '42501'; end if;
  insert into public.organizations (name) values (p_name) returning id into v_org;
  insert into public.branches (org_id, name, state_code, invoice_prefix)
    values (v_org, p_branch_name, p_state_code, upper(p_invoice_prefix)) returning id into v_branch;
  insert into public.chairs (org_id, branch_id, name) values (v_org, v_branch, 'Chair 1');
  insert into public.staff_members (org_id, user_id, display_name, role)
    values (v_org, auth.uid(), p_display_name, 'owner');
  return v_org;
end $$;

-- ---------------------------------------------------------------------------
-- Invoicing: numbers are assigned atomically per branch per financial year.
-- The client computes lines with dantara_core; the server re-checks arithmetic
-- (table CHECK constraints) and that line totals add up to the header.
-- ---------------------------------------------------------------------------
create or replace function private.fy_start(d date) returns integer
language sql immutable as $$
  select case when extract(month from d) >= 4 then extract(year from d)::int else extract(year from d)::int - 1 end
$$;

create or replace function public.issue_invoice(p_invoice jsonb, p_lines jsonb) returns public.invoices
language plpgsql security definer set search_path = '' as $$
declare
  v_branch public.branches;
  v_date date := coalesce((p_invoice ->> 'invoice_date')::date, current_date);
  v_fy int := private.fy_start(v_date);
  v_seq int;
  v_number text;
  v_inv public.invoices;
  v_line jsonb;
begin
  select * into v_branch from public.branches where id = (p_invoice ->> 'branch_id')::uuid;
  if v_branch.id is null
     or not private.has_role(v_branch.org_id, array['owner', 'manager', 'dentist', 'front_desk', 'accountant']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  insert into public.invoice_series (branch_id, fy_start, last_seq) values (v_branch.id, v_fy, 1)
  on conflict (branch_id, fy_start) do update set last_seq = public.invoice_series.last_seq + 1
  returning last_seq into v_seq;

  v_number := v_branch.invoice_prefix || '/' || lpad((v_fy % 100)::text, 2, '0') || '-'
              || lpad(((v_fy + 1) % 100)::text, 2, '0') || '/' || lpad(v_seq::text, 5, '0');

  insert into public.invoices (
    org_id, branch_id, patient_id, plan_id, number, invoice_date, supply_type, place_of_supply,
    customer_gstin, taxable_paise, cgst_paise, sgst_paise, igst_paise, total_paise, issued_by)
  values (
    v_branch.org_id, v_branch.id, (p_invoice ->> 'patient_id')::uuid, (p_invoice ->> 'plan_id')::uuid,
    v_number, v_date, p_invoice ->> 'supply_type', coalesce(p_invoice ->> 'place_of_supply', v_branch.state_code),
    p_invoice ->> 'customer_gstin',
    (p_invoice ->> 'taxable_paise')::bigint, coalesce((p_invoice ->> 'cgst_paise')::bigint, 0),
    coalesce((p_invoice ->> 'sgst_paise')::bigint, 0), coalesce((p_invoice ->> 'igst_paise')::bigint, 0),
    (p_invoice ->> 'total_paise')::bigint, private.my_staff_id(v_branch.org_id))
  returning * into v_inv;

  if (select org_id from public.patients where id = v_inv.patient_id) is distinct from v_branch.org_id then
    raise exception 'patient belongs to another organization' using errcode = '42501';
  end if;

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

grant execute on function public.issue_invoice(jsonb, jsonb) to authenticated;
grant execute on function public.create_organization(text, text, text, text, text) to authenticated;
grant execute on function public.log_patient_access(uuid) to authenticated;
revoke execute on function public.issue_invoice(jsonb, jsonb) from anon;
revoke execute on function public.create_organization(text, text, text, text, text) from anon;
revoke execute on function public.log_patient_access(uuid) from anon;

-- ---------------------------------------------------------------------------
-- Storage: private bucket for clinical files; path = <org_id>/<patient_id>/<file>.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('clinical', 'clinical', false)
  on conflict (id) do nothing;

create policy clinical_read on storage.objects for select to authenticated
  using (bucket_id = 'clinical' and (storage.foldername(name))[1]::uuid in (select private.my_org_ids()));
create policy clinical_write on storage.objects for insert to authenticated
  with check (bucket_id = 'clinical'
    and private.has_role((storage.foldername(name))[1]::uuid, array['owner', 'dentist', 'assistant', 'front_desk']));
