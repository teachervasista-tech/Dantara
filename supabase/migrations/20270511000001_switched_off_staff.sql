-- A staff member who was switched off can still sign in, but cannot read their
-- own staff record any more (only active members can). Without this, the app
-- took them for someone new and offered to set up a clinic. This tells the app,
-- for the signed-in person only, that they were switched off and are not active
-- anywhere else, so it can say so instead. It reveals nothing about the clinic.
create or replace function public.my_staff_access_switched_off() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.staff_members where user_id = auth.uid() and not active)
     and not exists (select 1 from public.staff_members where user_id = auth.uid() and active)
$$;

revoke all on function public.my_staff_access_switched_off() from public, anon;
grant execute on function public.my_staff_access_switched_off() to authenticated;
