-- Settings: staff invitations and roles, chairs, and opening hours.

-- ---------------------------------------------------------------------------
-- Staff invitations. An owner or manager invites an email address with a role;
-- when that person signs in with the same (verified) email, they join the
-- clinic. No email is sent by Dantara: the clinic tells them to sign in.
-- ---------------------------------------------------------------------------
create table public.staff_invites (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  email text not null check (email = lower(trim(email)) and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  display_name text not null check (length(trim(display_name)) > 0),
  role text not null check (role in ('owner', 'dentist', 'assistant', 'front_desk', 'manager', 'accountant')),
  registration_number text,
  branch_ids uuid[],
  invited_by uuid references public.staff_members (id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '14 days',
  accepted_at timestamptz,
  accepted_staff_id uuid references public.staff_members (id),
  revoked_at timestamptz
);
-- One open invite per email per clinic.
create unique index staff_invites_open_idx on public.staff_invites (org_id, email)
  where accepted_at is null and revoked_at is null;
create index staff_invites_email_idx on public.staff_invites (email) where accepted_at is null and revoked_at is null;

alter table public.staff_invites enable row level security;
create policy staff_invites_read on public.staff_invites for select to authenticated
  using (private.has_role(org_id, array['owner', 'manager']));
create policy staff_invites_insert on public.staff_invites for insert to authenticated
  with check (private.has_role(org_id, array['owner', 'manager'])
              and (role <> 'owner' or private.has_role(org_id, array['owner'])));
create policy staff_invites_update on public.staff_invites for update to authenticated
  using (private.has_role(org_id, array['owner', 'manager']))
  with check (private.has_role(org_id, array['owner', 'manager'])
              and (role <> 'owner' or private.has_role(org_id, array['owner'])));

-- Invites are only revoked from the client; accepting goes through the RPC.
create or replace function private.guard_invite_update() returns trigger
language plpgsql as $$
begin
  if old.accepted_at is not null then
    raise exception 'This invitation has already been used.' using errcode = '22000';
  end if;
  if new.accepted_at is distinct from old.accepted_at or new.accepted_staff_id is distinct from old.accepted_staff_id
     or new.email <> old.email or new.org_id <> old.org_id then
    if current_setting('dantara.accepting_invite', true) is distinct from 'on' then
      raise exception 'Invitations can only be revoked here.' using errcode = '42501';
    end if;
  end if;
  return new;
end $$;
create trigger staff_invites_guard before update on public.staff_invites
  for each row execute function private.guard_invite_update();
create trigger staff_invites_audit after insert or update on public.staff_invites
  for each row execute function private.audit_row();

-- Called after sign-in by someone who is not yet staff anywhere. Joins every
-- clinic with an open invite for the caller's verified email; returns how many.
create or replace function public.accept_staff_invites() returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v_email text;
  v_count int := 0;
  v_staff uuid;
  inv public.staff_invites;
begin
  if auth.uid() is null then raise exception 'sign in first' using errcode = '42501'; end if;
  select lower(email) into v_email from auth.users
   where id = auth.uid() and (email_confirmed_at is not null or last_sign_in_at is not null);
  if v_email is null then return 0; end if;

  perform set_config('dantara.accepting_invite', 'on', true);
  for inv in
    select * from public.staff_invites
     where email = v_email and accepted_at is null and revoked_at is null and expires_at > now()
     for update
  loop
    insert into public.staff_members (org_id, user_id, display_name, role, registration_number, branch_ids, active)
    values (inv.org_id, auth.uid(), inv.display_name, inv.role, inv.registration_number, inv.branch_ids, true)
    on conflict (org_id, user_id) do update
      set role = excluded.role, display_name = excluded.display_name,
          registration_number = coalesce(excluded.registration_number, public.staff_members.registration_number),
          branch_ids = excluded.branch_ids, active = true
    returning id into v_staff;
    update public.staff_invites set accepted_at = now(), accepted_staff_id = v_staff where id = inv.id;
    v_count := v_count + 1;
  end loop;
  perform set_config('dantara.accepting_invite', 'off', true);
  return v_count;
end $$;
grant execute on function public.accept_staff_invites() to authenticated;

-- ---------------------------------------------------------------------------
-- Staff changes: a clinic always keeps an active owner, and nobody can switch
-- themselves off or change their own role (ask another owner).
-- ---------------------------------------------------------------------------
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
  if old.role = 'owner' and old.active and (new.role <> 'owner' or not new.active)
     and not exists (select 1 from public.staff_members
                      where org_id = old.org_id and role = 'owner' and active and id <> old.id) then
    raise exception 'The clinic needs at least one active owner.' using errcode = '22000';
  end if;
  return new;
end $$;
create trigger staff_members_guard before update on public.staff_members
  for each row execute function private.guard_staff_update();

-- ---------------------------------------------------------------------------
-- Chairs: retire (active = false) instead of delete; not while booked ahead.
-- ---------------------------------------------------------------------------
create or replace function private.guard_chair_update() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_next timestamptz;
begin
  if new.branch_id <> old.branch_id or new.org_id <> old.org_id then
    raise exception 'A chair cannot move to another branch.' using errcode = '22000';
  end if;
  if old.active and not new.active then
    select min(starts_at) into v_next from public.appointments
     where chair_id = old.id and starts_at > now() and status not in ('cancelled', 'no_show', 'completed');
    if v_next is not null then
      raise exception '% has bookings from % onwards. Move them to another chair first.',
        old.name, to_char(v_next at time zone 'Asia/Kolkata', 'DD Mon YYYY') using errcode = '22000';
    end if;
  end if;
  return new;
end $$;
create trigger chairs_guard before update on public.chairs
  for each row execute function private.guard_chair_update();
create trigger chairs_audit after insert or update on public.chairs
  for each row execute function private.audit_row();
alter table public.chairs add constraint chairs_name_present check (length(trim(name)) > 0);

-- ---------------------------------------------------------------------------
-- Opening hours: the same rules as ClinicHours.problems() in the app.
-- ---------------------------------------------------------------------------
create or replace function private.opening_hours_valid(h jsonb) returns boolean
language plpgsql immutable as $$
declare
  s jsonb;
  prev_close int := -1;
  n int := 0;
begin
  if jsonb_typeof(h -> 'sessions') <> 'array' then return false; end if;
  if coalesce((h ->> 'slot_minutes')::int, 0) not in (5, 10, 15, 20, 30) then return false; end if;
  if jsonb_typeof(coalesce(h -> 'closed_weekdays', '[]')) <> 'array'
     or jsonb_array_length(coalesce(h -> 'closed_weekdays', '[]')) > 6
     or exists (select 1 from jsonb_array_elements_text(coalesce(h -> 'closed_weekdays', '[]')) d
                 where d !~ '^[1-7]$') then
    return false;
  end if;
  for s in select value from jsonb_array_elements(h -> 'sessions') order by (value ->> 'open')::int loop
    n := n + 1;
    if (s ->> 'open')::int < 0 or (s ->> 'close')::int > 1440 or (s ->> 'open')::int >= (s ->> 'close')::int
       or (s ->> 'open')::int < prev_close then
      return false;
    end if;
    prev_close := (s ->> 'close')::int;
  end loop;
  return n between 1 and 3;
exception when others then
  return false;
end $$;
alter table public.branches add constraint branches_opening_hours_valid check (private.opening_hours_valid(opening_hours));

grant execute on all functions in schema private to authenticated, service_role;
