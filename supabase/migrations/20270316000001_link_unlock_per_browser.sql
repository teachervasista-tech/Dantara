-- The one-time code unlocks a plan or documents link only in the browser where
-- it was entered, for 24 hours. Before this, one right code unlocked the link
-- for everyone who held it, until the link expired.
--
-- The edge function makes a random key when the code is right and gives it to
-- that browser. Only the key's hash is stored here. The table is in the private
-- schema, so the API cannot reach it.

create table private.link_unlocks (
  key_sha256 text primary key,
  token_id uuid not null references public.patient_access_tokens(id) on delete cascade,
  expires_at timestamptz not null
);
create index on private.link_unlocks (token_id);
revoke all on private.link_unlocks from public, anon, authenticated, service_role;

-- Whether this browser's key opens this link.
create function public.link_unlocked(p_token_sha256 text, p_unlock_sha256 text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.link_unlocks u
    join public.patient_access_tokens t on t.id = u.token_id
    where u.key_sha256 = p_unlock_sha256 and u.expires_at > now()
      and t.token_sha256 = p_token_sha256 and t.revoked_at is null and t.expires_at > now())
$$;

-- 'ok', 'wrong', 'expired', 'locked' (5 wrong tries: ask for a new code),
-- 'limit' (too many today) or 'none' (no code was asked for). A right code
-- stores the hash of the key that the browser is about to get.
drop function public.check_link_code(text, text);
create function public.check_link_code(p_token_sha256 text, p_code_sha256 text, p_unlock_sha256 text) returns text
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens := private.locked_code_link(p_token_sha256);
begin
  if t.otp_day_wrong >= 10 then return 'limit'; end if;
  if t.otp_sha256 is null or t.otp_expires_at is null then return 'none'; end if;
  if t.otp_attempts >= 5 then return 'locked'; end if;
  if t.otp_expires_at < now() then return 'expired'; end if;
  if t.otp_sha256 is distinct from p_code_sha256 then
    update public.patient_access_tokens
       set otp_attempts = otp_attempts + 1, otp_day_wrong = otp_day_wrong + 1 where id = t.id;
    return 'wrong';
  end if;
  update public.patient_access_tokens set otp_sha256 = null, otp_expires_at = null where id = t.id;
  delete from private.link_unlocks where token_id = t.id and expires_at <= now();
  insert into private.link_unlocks (key_sha256, token_id, expires_at)
    values (p_unlock_sha256, t.id, now() + interval '24 hours');
  return 'ok';
end $$;

-- The token row behind a link, if it is live. Whether a code was entered is a
-- separate question now, because it depends on the browser.
drop function private.live_token(text, text, boolean);
create function private.live_token(p_token_sha256 text, p_purpose text) returns public.patient_access_tokens
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens;
begin
  select * into t from public.patient_access_tokens where token_sha256 = p_token_sha256;
  if t.id is null or t.revoked_at is not null or t.expires_at < now() or t.purpose <> p_purpose then
    raise exception 'this link has expired; ask the clinic for a new one' using errcode = '42501';
  end if;
  return t;
end $$;

drop function public.decide_plan_via_link(text, integer, jsonb, uuid[], text, text, text, inet, text);
create function public.decide_plan_via_link(
  p_token_sha256 text, p_unlock_sha256 text, p_version integer, p_selection jsonb, p_accepted uuid[], p_signed_name text,
  p_consent_version text, p_consent_sha256 text, p_ip inet default null, p_user_agent text default null
) returns text
language plpgsql security definer set search_path = '' as $$
declare t public.patient_access_tokens;
begin
  t := private.live_token(p_token_sha256, 'plan');
  if not public.link_unlocked(p_token_sha256, p_unlock_sha256) then
    raise exception 'enter the code sent to your phone first' using errcode = '42501';
  end if;
  update public.patient_access_tokens set used_at = now() where id = t.id;
  return private.decide_plan(t.entity_id, p_version, p_selection, p_accepted, p_signed_name, null,
    p_consent_version, p_consent_sha256, 'patient_link', null, p_ip, p_user_agent);
end $$;

-- Unchanged, except for how it calls live_token.
create or replace function public.appointment_action_via_link(p_token_sha256 text, p_action text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t public.patient_access_tokens;
  a public.appointments;
begin
  t := private.live_token(p_token_sha256, 'appointment');
  select * into a from public.appointments where id = t.entity_id for update;
  if a.starts_at <= now() or a.status not in ('booked', 'confirmed') then
    raise exception 'this appointment can no longer be changed online; please call the clinic' using errcode = '22000';
  end if;
  if p_action = 'confirm' then
    update public.appointments set status = 'confirmed' where id = a.id and status = 'booked';
  elsif p_action = 'cancel' then
    update public.appointments set status = 'cancelled', cancelled_reason = 'Cancelled by the patient from their link'
     where id = a.id;
  elsif p_action = 'reschedule' then
    -- Staff pick the new time; the request shows on the schedule and waitlist.
    update public.appointments set reschedule_requested_at = now() where id = a.id;
    insert into public.waitlist (org_id, branch_id, patient_id, procedure_id, note)
    values (a.org_id, a.branch_id, a.patient_id, a.procedure_id,
            'Asked to reschedule the visit on ' || to_char(a.starts_at at time zone 'Asia/Kolkata', 'DD Mon, HH12:MI AM'));
  else
    raise exception 'unknown action %', p_action using errcode = '22000';
  end if;
  update public.patient_access_tokens set used_at = now() where id = t.id;
  return (select status from public.appointments where id = a.id);
end $$;

-- Nothing may treat a link as unlocked for everyone again.
alter table public.patient_access_tokens drop column otp_verified_at;

revoke execute on function private.live_token(text, text) from public, anon, authenticated;
revoke execute on function public.link_unlocked(text, text) from public, anon, authenticated;
revoke execute on function public.check_link_code(text, text, text) from public, anon, authenticated;
revoke execute on function public.decide_plan_via_link(text, text, integer, jsonb, uuid[], text, text, text, inet, text) from public, anon, authenticated;
grant execute on function public.link_unlocked(text, text) to service_role;
grant execute on function public.check_link_code(text, text, text) to service_role;
grant execute on function public.decide_plan_via_link(text, text, integer, jsonb, uuid[], text, text, text, inet, text) to service_role;
