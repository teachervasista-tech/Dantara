-- Two-step sign-in for staff: a password, then a code from an authenticator app.
--
-- Supabase Auth keeps the authenticators and marks a sign-in that passed both
-- steps as "aal2" in its token. The rules here make the database insist on it:
--   * a person who has set up an authenticator must have used it,
--   * a clinic can require every member to set one up.
-- A stolen password alone then opens nothing, whatever app is used to call the API.

alter table public.organizations add column two_step_required boolean not null default false;

-- ---------------------------------------------------------------------------
-- What the signed-in person still has to do: 'ready', 'code' or 'setup'
-- ---------------------------------------------------------------------------
create function private.sign_in_step() returns text
language sql stable security definer set search_path = '' as $$
  select case
    when auth.uid() is null then 'ready' -- server functions; the membership checks find nobody
    when exists (select 1 from auth.mfa_factors where user_id = auth.uid() and status = 'verified')
      then case when auth.jwt() ->> 'aal' = 'aal2' then 'ready' else 'code' end
    when exists (
      select 1 from public.staff_members s join public.organizations o on o.id = s.org_id
       where s.user_id = auth.uid() and s.active and o.two_step_required) then 'setup'
    else 'ready'
  end
$$;

create function public.sign_in_step() returns text
language sql stable security definer set search_path = '' as $$ select private.sign_in_step() $$;
revoke execute on function public.sign_in_step() from public, anon;
grant execute on function public.sign_in_step() to authenticated;

-- Refuses out loud. Quietly returning no rows would show staff an empty clinic,
-- and the app would take its queued changes for refused ones.
create function private.second_step_done() returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  if private.sign_in_step() <> 'ready' then
    raise exception 'Finish signing in: two-step sign-in is needed.' using errcode = 'DT2SV';
  end if;
  return true;
end $$;
revoke execute on function private.sign_in_step(), private.second_step_done() from public, anon;
grant execute on function private.sign_in_step(), private.second_step_done() to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Every access rule goes through these four
-- ---------------------------------------------------------------------------
create or replace function private.my_org_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select org_id from public.staff_members
   where user_id = auth.uid() and active and (select private.second_step_done())
$$;

create or replace function private.my_org_ids_as(p_roles text[]) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select org_id from public.staff_members
   where user_id = auth.uid() and active and role = any (p_roles) and (select private.second_step_done())
$$;

create or replace function private.has_role(p_org uuid, p_roles text[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff_members
    where user_id = auth.uid() and org_id = p_org and active and role = any (p_roles)
      and (select private.second_step_done())
  )
$$;

create or replace function private.my_staff_id(p_org uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select id from public.staff_members
   where user_id = auth.uid() and org_id = p_org and active and (select private.second_step_done())
$$;

-- ---------------------------------------------------------------------------
-- The clinic's rule, who has it on, and help for a lost phone
-- ---------------------------------------------------------------------------
create function public.require_two_step(p_org uuid, p_on boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.has_role(p_org, array['owner']) then
    raise exception 'Only an owner can change this.' using errcode = '42501';
  end if;
  -- Otherwise the owner would lock themselves out first.
  if p_on and not exists (select 1 from auth.mfa_factors where user_id = auth.uid() and status = 'verified') then
    raise exception 'Set up two-step sign-in for yourself first.' using errcode = '22000';
  end if;
  update public.organizations set two_step_required = p_on where id = p_org;
end $$;

create function public.staff_with_two_step(p_org uuid) returns setof uuid
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.has_role(p_org, array['owner']) then
    raise exception 'Only an owner can see this.' using errcode = '42501';
  end if;
  return query
    select s.id from public.staff_members s
     where s.org_id = p_org
       and exists (select 1 from auth.mfa_factors f where f.user_id = s.user_id and f.status = 'verified');
end $$;

-- Removes a member's authenticators and ends their sign-ins, so that they can
-- start again with their password. An authenticator belongs to the person, not
-- the clinic, so this must not weaken their sign-in at another clinic.
create function public.reset_two_step(p_staff uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v public.staff_members;
begin
  select * into v from public.staff_members where id = p_staff;
  if v.id is null or not private.has_role(v.org_id, array['owner']) then
    raise exception 'Only an owner can do this.' using errcode = '42501';
  end if;
  if v.user_id = auth.uid() then
    raise exception 'Another owner has to do this for you.' using errcode = '22000';
  end if;
  if exists (select 1 from public.staff_members where user_id = v.user_id and org_id <> v.org_id and active) then
    raise exception 'This person also works at another clinic. Ask the Dantara administrator to do this.' using errcode = '22000';
  end if;
  if not exists (select 1 from auth.mfa_factors where user_id = v.user_id and status = 'verified') then
    raise exception 'Two-step sign-in is not set up for this person.' using errcode = '22000';
  end if;
  delete from auth.mfa_factors where user_id = v.user_id;
  delete from auth.sessions where user_id = v.user_id;
  insert into public.audit_log (org_id, actor, action, table_name, row_id, changed)
  values (v.org_id, auth.uid(), 'update', 'staff_members', v.id,
          jsonb_build_object('two_step_sign_in', jsonb_build_object('old', 'on', 'new', 'reset')));
end $$;

revoke execute on function public.require_two_step(uuid, boolean), public.staff_with_two_step(uuid),
  public.reset_two_step(uuid) from public, anon;
grant execute on function public.require_two_step(uuid, boolean), public.staff_with_two_step(uuid),
  public.reset_two_step(uuid) to authenticated;

-- The audit log also shows the clinic's rule being switched on or off.
create or replace function private.audit_organization() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_diff jsonb := '{}';
begin
  if new.name is distinct from old.name then
    v_diff := v_diff || jsonb_build_object('name', jsonb_build_object('old', old.name, 'new', new.name));
  end if;
  if new.two_step_required is distinct from old.two_step_required then
    v_diff := v_diff || jsonb_build_object('two_step_required',
      jsonb_build_object('old', old.two_step_required, 'new', new.two_step_required));
  end if;
  if v_diff <> '{}' then
    insert into public.audit_log (org_id, actor, action, table_name, row_id, changed)
    values (new.id, auth.uid(), 'update', 'organizations', new.id, v_diff);
  end if;
  return new;
end $$;
