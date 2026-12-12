-- The audit log also records who opened, printed or saved a copy of a patient's
-- files and documents, and who exported a report. Opening a patient record was
-- already logged by log_patient_access().
--
--   view    a file opened in the viewer (X-ray, photo, scan, document)
--   print   the print window opened for a file, invoice, receipt, prescription or plan
--   save    a copy saved to the device (a file, or one of those documents)
--   export  a report copied out of the app

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check
  check (action in ('insert', 'update', 'delete', 'view', 'print', 'save', 'export'));

-- Records one use. The caller must be able to read the thing used, under the
-- same rules as reading it directly, so nobody can write entries about records
-- they cannot see or about another clinic. For reports, p_row is the branch
-- and p_from / p_to the period; the entry stores only the period.
create function public.log_file_use(
  p_action text, p_table text, p_row uuid, p_from date default null, p_to date default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_org uuid;
  v_patient uuid;
  v_roles text[];
  v_data jsonb;
begin
  if not (
    (p_table = 'attachments' and p_action in ('view', 'print', 'save'))
    or (p_table in ('invoices', 'payments', 'prescriptions', 'treatment_plans') and p_action in ('print', 'save'))
    or (p_table = 'reports' and p_action = 'export')
  ) then
    raise exception 'This use of a file is not recorded.' using errcode = '22023';
  end if;
  if p_row is null then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  if p_table = 'reports' then
    if p_from is null or p_to is null or p_to < p_from then
      raise exception 'The report period is missing.' using errcode = '22023';
    end if;
    select org_id into v_org from public.branches where id = p_row;
    v_data := jsonb_build_object('from', p_from, 'to', p_to);
  else
    execute format('select org_id, patient_id from public.%I where id = $1', p_table)
      into v_org, v_patient using p_row;
  end if;

  -- The same people who may read the row: clinical records for clinical staff,
  -- everything else for everyone at the clinic.
  v_roles := case when p_table in ('attachments', 'prescriptions')
    then array['owner', 'dentist', 'assistant'] end;
  if v_org is null
     or (v_roles is null and v_org not in (select private.my_org_ids()))
     or (v_roles is not null and v_org not in (select private.my_org_ids_as(v_roles))) then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  insert into public.audit_log (org_id, actor, action, table_name, row_id, patient_id, row_data)
  values (v_org, auth.uid(), p_action, p_table, p_row, v_patient, v_data);
end $$;

revoke execute on function public.log_file_use(text, text, uuid, date, date) from public, anon;
grant execute on function public.log_file_use(text, text, uuid, date, date) to authenticated;
