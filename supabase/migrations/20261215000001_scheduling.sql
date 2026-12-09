-- Week 2: scheduling support — recalls created on completion, updated_at upkeep,
-- waitlist procedure, and per-branch opening hours.

alter table public.waitlist add column procedure_id uuid references public.procedures (id);

-- Opening hours per branch: sessions in minutes from midnight; Sunday closed by default.
alter table public.branches add column opening_hours jsonb not null default
  '{"sessions":[{"open":540,"close":810},{"open":990,"close":1260}],"slot_minutes":15,"closed_weekdays":[7]}';

create or replace function private.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

create trigger appointments_touch before update on public.appointments
  for each row execute function private.touch_updated_at();

-- When an appointment is completed and its procedure has a follow-up interval,
-- open (or move) a recall for that patient and procedure, and close the recall
-- that this visit fulfilled.
create or replace function private.recall_on_completion() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_proc public.procedures;
  v_due date;
begin
  if new.status <> 'completed' or old.status = 'completed' then
    return new;
  end if;

  update public.recalls set status = 'done'
   where appointment_id = new.id and status = 'booked';

  if new.procedure_id is null then return new; end if;
  select * into v_proc from public.procedures where id = new.procedure_id;
  if v_proc.followup_days is null then return new; end if;

  v_due := (new.ends_at at time zone 'Asia/Kolkata')::date + v_proc.followup_days;

  update public.recalls set due_date = v_due, status = 'due'
   where patient_id = new.patient_id and procedure_id = new.procedure_id and status in ('due', 'messaged');
  if not found then
    insert into public.recalls (org_id, patient_id, procedure_id, reason, due_date)
    values (new.org_id, new.patient_id, new.procedure_id, v_proc.name, v_due);
  end if;
  return new;
end $$;

create trigger appointments_recall_on_completion after update of status on public.appointments
  for each row execute function private.recall_on_completion();

-- Appointment status may only move along the allowed transitions (mirrors dantara_core).
create or replace function private.check_appointment_transition() returns trigger
language plpgsql as $$
begin
  if new.status = old.status then return new; end if;
  if not (
       (old.status = 'booked'    and new.status in ('confirmed', 'arrived', 'no_show', 'cancelled'))
    or (old.status = 'confirmed' and new.status in ('arrived', 'no_show', 'cancelled'))
    or (old.status = 'arrived'   and new.status in ('in_chair', 'cancelled'))
    or (old.status = 'in_chair'  and new.status = 'completed')
  ) then
    raise exception 'cannot change appointment from % to %', old.status, new.status using errcode = '22000';
  end if;
  return new;
end $$;

create trigger appointments_check_transition before update of status on public.appointments
  for each row execute function private.check_appointment_transition();
