-- The clinic's letterhead (names, address, phone) can be edited in the app, and
-- changes to clinic settings are written to the audit log.

-- Saves both records in one step. A manager can correct everything except the
-- clinic's own name, which only an owner may change.
create function public.save_clinic_details(p_branch uuid, p_clinic_name text, p_branch_name text, p_address text, p_phone text)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_org uuid;
begin
  select org_id into v_org from public.branches where id = p_branch;
  if v_org is null or not private.has_role(v_org, array['owner', 'manager']) then
    raise exception 'Only an owner or a manager can change the clinic''s details.' using errcode = '42501';
  end if;
  if trim(coalesce(p_clinic_name, '')) = '' or trim(coalesce(p_branch_name, '')) = ''
     or trim(coalesce(p_address, '')) = '' or trim(coalesce(p_phone, '')) = '' then
    raise exception 'Enter the clinic''s name, branch, address and phone number.' using errcode = '22000';
  end if;
  if length(p_clinic_name) > 100 or length(p_branch_name) > 60 or length(p_address) > 200 or length(p_phone) > 20 then
    raise exception 'These details are too long to print on a bill.' using errcode = '22000';
  end if;
  if trim(p_clinic_name) <> (select name from public.organizations where id = v_org) then
    if not private.has_role(v_org, array['owner']) then
      raise exception 'Only an owner can change the clinic''s name.' using errcode = '42501';
    end if;
    update public.organizations set name = trim(p_clinic_name) where id = v_org;
  end if;
  update public.branches
     set name = trim(p_branch_name), address = jsonb_build_object('text', trim(p_address)), phone = trim(p_phone)
   where id = p_branch;
end $$;
revoke execute on function public.save_clinic_details(uuid, text, text, text, text) from public, anon;
grant execute on function public.save_clinic_details(uuid, text, text, text, text) to authenticated;

-- Audit log: the branch (letterhead, GST, opening hours), message wording, and
-- the clinic's name. An organization has no org_id column: it is the clinic.
create trigger branches_audit after insert or update or delete on public.branches
  for each row execute function private.audit_row();
create trigger message_templates_audit after update or delete on public.message_templates
  for each row execute function private.audit_row();

create function private.audit_organization() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.name is distinct from old.name then
    insert into public.audit_log (org_id, actor, action, table_name, row_id, changed)
    values (new.id, auth.uid(), 'update', 'organizations', new.id,
            jsonb_build_object('name', jsonb_build_object('old', old.name, 'new', new.name)));
  end if;
  return new;
end $$;
revoke execute on function private.audit_organization() from public, anon, authenticated;
create trigger organizations_audit after update on public.organizations
  for each row execute function private.audit_organization();
