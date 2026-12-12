-- Patients' requests about their data, and a full copy of a patient's data.
--
-- * patient_requests: a register of requests (a copy of records, a correction,
--   withdrawal of consent, deletion, a complaint), each with a date it is due.
--   Staff record them; owners and managers see and close them. Closing a
--   deletion request does not delete anything: that waits for the clinic's
--   retention rules.
-- * export_patient(): everything the database holds about one patient, for
--   the owner to give to the patient. The export is written to the audit log.

-- ---------------------------------------------------------------------------
-- Register
-- ---------------------------------------------------------------------------
create table public.patient_requests (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null,
  kind text not null check (kind in ('copy', 'correction', 'withdraw_consent', 'deletion', 'complaint', 'other')),
  details text check (length(details) <= 2000),
  received_on date not null,
  due_on date not null,
  status text not null default 'open' check (status in ('open', 'done', 'refused')),
  outcome text check (length(outcome) <= 2000),
  recorded_by uuid,
  closed_by uuid,
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  check ((status = 'open') = (closed_at is null)),
  check (status = 'open' or length(trim(outcome)) > 0),
  -- Each link also compares the clinic, as everywhere else.
  constraint patient_requests_patient_id_fkey foreign key (org_id, patient_id) references public.patients (org_id, id),
  constraint patient_requests_recorded_by_fkey foreign key (org_id, recorded_by) references public.staff_members (org_id, id),
  constraint patient_requests_closed_by_fkey foreign key (org_id, closed_by) references public.staff_members (org_id, id)
);
create index patient_requests_open_idx on public.patient_requests (org_id, status, due_on);
create index patient_requests_patient_idx on public.patient_requests (patient_id, received_on desc);

alter table public.patient_requests enable row level security;
create policy patient_requests_read on public.patient_requests for select to authenticated
  using (org_id in (select private.my_org_ids_as(array['owner', 'manager'])));
-- Written only through the two functions below.
revoke all on public.patient_requests from public, anon, authenticated;
grant select on public.patient_requests to authenticated;
grant select, insert, update, delete on public.patient_requests to service_role;

create trigger patient_requests_audit after insert or update or delete on public.patient_requests
  for each row execute function private.audit_row();

-- Days allowed to answer. A copy of medical records: 72 hours under the 2002
-- medical ethics regulations. Everything else: 90 days, the longest the DPDP
-- Rules allow for a grievance. The clinic's lawyer should confirm both.
create function private.patient_request_days(p_kind text) returns integer
language sql immutable set search_path = '' as $$
  select case p_kind when 'copy' then 3 else 90 end
$$;

-- Any staff member records a request, received today or up to 30 days ago.
create function public.record_patient_request(
  p_patient uuid, p_kind text, p_details text default null, p_received_on date default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_org uuid;
  v_today date := (now() at time zone 'Asia/Kolkata')::date;
  v_received date := coalesce(p_received_on, v_today);
  v_id uuid;
begin
  select org_id into v_org from public.patients where id = p_patient;
  if v_org is null or v_org not in (select private.my_org_ids()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if v_received > v_today or v_received < v_today - 30 then
    raise exception 'The date received must be within the last 30 days.' using errcode = '22000';
  end if;
  insert into public.patient_requests (org_id, patient_id, kind, details, received_on, due_on, recorded_by)
  values (v_org, p_patient, p_kind, nullif(trim(p_details), ''), v_received,
          v_received + private.patient_request_days(p_kind), private.my_staff_id(v_org))
  returning id into v_id;
  return v_id;
end $$;

-- An owner or manager closes a request once, saying what was done.
create function public.close_patient_request(p_request uuid, p_status text, p_outcome text) returns void
language plpgsql security definer set search_path = '' as $$
declare v public.patient_requests;
begin
  select * into v from public.patient_requests where id = p_request;
  if v.id is null or not private.has_role(v.org_id, array['owner', 'manager']) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if v.status <> 'open' then
    raise exception 'This request is already closed.' using errcode = '22000';
  end if;
  if p_status not in ('done', 'refused') then
    raise exception 'A request is closed as done or refused.' using errcode = '22023';
  end if;
  if length(trim(coalesce(p_outcome, ''))) = 0 then
    raise exception 'Say what was done.' using errcode = '22000';
  end if;
  update public.patient_requests
     set status = p_status, outcome = trim(p_outcome), closed_by = private.my_staff_id(v.org_id), closed_at = now()
   where id = p_request;
end $$;

-- ---------------------------------------------------------------------------
-- Export
-- ---------------------------------------------------------------------------
-- Rows are found through foreign keys, so a table added later is included
-- without changing this function: every table that points at the patient,
-- and every table that points at one of those rows. Keys are often two
-- columns (clinic, record); the column matched is the one pointing at "id".
create function public.export_patient(p_patient uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  -- Link tokens are secrets; the audit log holds copies of other records.
  v_skip text[] := array['patient_access_tokens', 'audit_log'];
  v_org uuid;
  v_tables jsonb := '{}';
  v_ids jsonb := '{}';
  v_rows jsonb;
  r record;
begin
  select org_id into v_org from public.patients where id = p_patient;
  if v_org is null or not private.has_role(v_org, array['owner']) then
    raise exception 'Only an owner can export a patient''s data.' using errcode = '42501';
  end if;

  select jsonb_agg(to_jsonb(p)) into v_rows from public.patients p where id = p_patient;
  v_tables := jsonb_build_object('patients', v_rows);

  -- Tables that point at the patient (some by more than one column).
  for r in
    select cl.relname::text as tbl, array_agg(a.attname::text) as cols
      from pg_constraint c
      join pg_class cl on cl.oid = c.conrelid and cl.relkind = 'r'
      join pg_namespace n on n.oid = cl.relnamespace and n.nspname = 'public'
      cross join lateral unnest(c.conkey, c.confkey) as k(col, refcol)
      join pg_attribute ra on ra.attrelid = c.confrelid and ra.attnum = k.refcol and ra.attname = 'id'
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.col
     where c.contype = 'f' and c.confrelid = 'public.patients'::regclass
       and cl.relname::text <> all (v_skip)
     group by cl.relname
  loop
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from public.%I x where %s', r.tbl,
      (select string_agg(format('%I = $1', col), ' or ') from unnest(r.cols) col))
      into v_rows using p_patient;
    v_tables := v_tables || jsonb_build_object(r.tbl, v_rows);
    v_ids := v_ids || jsonb_build_object(r.tbl,
      coalesce((select jsonb_agg(e -> 'id') from jsonb_array_elements(v_rows) e where e ? 'id'), '[]'));
  end loop;

  -- Tables that point at those rows: bill lines, refunds, plan versions…
  for r in
    select cl.relname::text as tbl, array_agg(a.attname::text) as cols, array_agg(ref.relname::text) as parents
      from pg_constraint c
      join pg_class cl on cl.oid = c.conrelid and cl.relkind = 'r'
      join pg_namespace n on n.oid = cl.relnamespace and n.nspname = 'public'
      join pg_class ref on ref.oid = c.confrelid
      cross join lateral unnest(c.conkey, c.confkey) as k(col, refcol)
      join pg_attribute ra on ra.attrelid = c.confrelid and ra.attnum = k.refcol and ra.attname = 'id'
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.col
     where c.contype = 'f'
       and v_ids ? ref.relname::text
       and cl.relname::text <> all (v_skip)
       and not v_tables ? cl.relname::text
     group by cl.relname
  loop
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from public.%I x where %s', r.tbl,
      (select string_agg(format('%I::text in (select jsonb_array_elements_text($1 -> %L))', col, parent), ' or ')
         from unnest(r.cols, r.parents) as u(col, parent)))
      into v_rows using v_ids;
    v_tables := v_tables || jsonb_build_object(r.tbl, v_rows);
  end loop;

  -- Messages: the links in them open the patient's page, so they are left out.
  if v_tables ? 'message_log' then
    v_tables := jsonb_set(v_tables, '{message_log}', coalesce((
      select jsonb_agg((m - 'vars') || jsonb_build_object('body',
               regexp_replace(m ->> 'body', 'https?://\S+', '[link]', 'g')))
        from jsonb_array_elements(v_tables -> 'message_log') m), '[]'));
  end if;

  insert into public.audit_log (org_id, actor, action, table_name, row_id, patient_id)
  values (v_org, auth.uid(), 'export', 'patients', p_patient, p_patient);

  return jsonb_build_object(
    'exported_at', now(),
    'clinic', (select name from public.organizations where id = v_org),
    'staff', (select coalesce(jsonb_agg(jsonb_build_object(
                'id', s.id, 'name', s.display_name, 'role', s.role, 'registration_number', s.registration_number)), '[]')
                from public.staff_members s where s.org_id = v_org),
    'tables', v_tables);
end $$;

revoke execute on function public.record_patient_request(uuid, text, text, date),
  public.close_patient_request(uuid, text, text), public.export_patient(uuid) from public, anon;
grant execute on function public.record_patient_request(uuid, text, text, date),
  public.close_patient_request(uuid, text, text), public.export_patient(uuid) to authenticated;
