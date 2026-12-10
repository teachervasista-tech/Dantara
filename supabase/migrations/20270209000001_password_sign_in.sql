-- Staff sign in with email and password instead of an emailed code.
-- Signing in with a password no longer proves the person owns the email, so a
-- staff invitation is only accepted once the email itself has been confirmed
-- (the link in Supabase's confirmation email, or an emailed code).
-- Keep "Confirm email" switched on in Supabase Auth: with it off, every new
-- account counts as confirmed and anyone could claim an invited address.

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
   where id = auth.uid() and email_confirmed_at is not null;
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
