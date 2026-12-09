-- Default procedure catalogue and message templates for a new clinic.
-- Prices are placeholders (typical urban India, INR) that each clinic edits in Settings.
-- Tax: dental treatment is treated as exempt healthcare (SAC 999312); cosmetic work is
-- taxable at 18%. Clinics must confirm these settings with their CA.

create or replace function private.seed_org_defaults(p_org uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.procedures
    (org_id, code, name, category, default_minutes, price_paise, tax_treatment, gst_rate_bps, sac_hsn, followup_days, tooth_level)
  values
    (p_org, 'CONS',  'Consultation & examination',      'diagnostic',   15,   50000, 'exempt', 0,    '999312', null, false),
    (p_org, 'IOPA',  'IOPA X-ray',                      'diagnostic',   10,   30000, 'exempt', 0,    '999312', null, true),
    (p_org, 'OPG',   'OPG X-ray',                       'diagnostic',   15,   80000, 'exempt', 0,    '999312', null, false),
    (p_org, 'SCL',   'Scaling & polishing',             'preventive',   30,  150000, 'exempt', 0,    '999312', 180,  false),
    (p_org, 'FLU',   'Fluoride application',            'preventive',   15,   80000, 'exempt', 0,    '999312', 180,  false),
    (p_org, 'PFS',   'Pit & fissure sealant',           'preventive',   20,   80000, 'exempt', 0,    '999312', null, true),
    (p_org, 'GIC',   'GIC filling',                     'restorative',  30,  100000, 'exempt', 0,    '999312', null, true),
    (p_org, 'CMP',   'Composite filling',               'restorative',  45,  200000, 'exempt', 0,    '999312', null, true),
    (p_org, 'RCT',   'Root canal treatment',            'endodontic',   60,  600000, 'exempt', 0,    '999312', 14,   true),
    (p_org, 'PULP',  'Pulpectomy (primary tooth)',      'pedodontic',   45,  350000, 'exempt', 0,    '999312', null, true),
    (p_org, 'PFM',   'PFM crown',                       'prosthodontic',45,  500000, 'exempt', 0,    '999312', 365,  true),
    (p_org, 'ZRC',   'Zirconia crown',                  'prosthodontic',45, 1200000, 'exempt', 0,    '999312', 365,  true),
    (p_org, 'EXT',   'Simple extraction',               'surgical',     30,  100000, 'exempt', 0,    '999312', 7,    true),
    (p_org, 'SEXT',  'Surgical extraction / impaction', 'surgical',     60,  500000, 'exempt', 0,    '999312', 7,    true),
    (p_org, 'IMP',   'Implant (fixture + abutment)',    'implant',      90, 3000000, 'exempt', 0,    '999312', 90,   true),
    (p_org, 'CRP',   'Deep cleaning / root planing (per quadrant)', 'periodontic', 45, 200000, 'exempt', 0, '999312', 90, false),
    (p_org, 'CD',    'Complete denture (per arch)',     'prosthodontic',45, 1500000, 'exempt', 0,    '999312', 180,  false),
    (p_org, 'ORTH',  'Orthodontic adjustment visit',    'orthodontic',  20,  100000, 'exempt', 0,    '999312', 30,   false),
    (p_org, 'WHT',   'Teeth whitening (cosmetic)',      'cosmetic',     60, 1000000, 'taxable', 1800, '999722', null, false),
    (p_org, 'VEN',   'Veneer (cosmetic)',               'cosmetic',     60, 1200000, 'taxable', 1800, '999722', null, true)
  on conflict (org_id, code) do nothing;

  insert into public.message_templates (org_id, key, wa_template_name, language, body_preview) values
    (p_org, 'appointment_confirmation', 'appt_confirm_v1', 'en',
      'Hi {{name}}, your appointment at {{clinic}} is booked for {{datetime}}. Reply 1 to confirm, 2 to reschedule.'),
    (p_org, 'appointment_reminder', 'appt_reminder_v1', 'en',
      'Reminder: {{name}}, you have a dental appointment at {{clinic}} on {{datetime}}. Reply 1 to confirm.'),
    (p_org, 'plan_share', 'plan_share_v1', 'en',
      'Hi {{name}}, Dr. {{dentist}} has shared your treatment plan. View options and costs: {{link}}'),
    (p_org, 'post_op', 'post_op_v1', 'en',
      'Care instructions after your {{procedure}} today: {{link}}. Call {{phone}} if you have concerns.'),
    (p_org, 'payment_link', 'payment_link_v1', 'en',
      'Hi {{name}}, pay {{amount}} to {{clinic}} securely via UPI or card: {{link}}'),
    (p_org, 'receipt', 'receipt_v1', 'en',
      'Thank you {{name}}. We received {{amount}}. Your receipt: {{link}}'),
    (p_org, 'review_request', 'review_request_v1', 'en',
      'Hi {{name}}, how was your visit to {{clinic}}? Tell us here: {{link}}'),
    (p_org, 'recall', 'recall_v2', 'en',
      'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Call {{phone}} to book a visit.')
  on conflict (org_id, key, language) do nothing;
end $$;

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
  perform private.seed_org_defaults(v_org);
  return v_org;
end $$;

-- Patient codes (P0001, P0002, ...) assigned per organization without races.
create table private.patient_code_counters (
  org_id uuid primary key references public.organizations (id),
  last_value integer not null default 0
);

create or replace function private.assign_patient_code() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v int;
begin
  if new.patient_code is null or new.patient_code = '' then
    insert into private.patient_code_counters (org_id, last_value) values (new.org_id, 1)
    on conflict (org_id) do update set last_value = private.patient_code_counters.last_value + 1
    returning last_value into v;
    new.patient_code := 'P' || lpad(v::text, 4, '0');
  end if;
  return new;
end $$;

alter table public.patients alter column patient_code drop not null;
create trigger patients_assign_code before insert on public.patients
  for each row execute function private.assign_patient_code();
alter table public.patients add constraint patients_code_present check (patient_code is not null) not valid;
