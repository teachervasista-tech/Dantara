-- Dantara core schema (MVP). Money is stored as bigint paise. All tenant data carries org_id.
create extension if not exists btree_gist;
create extension if not exists pgcrypto;

create schema if not exists private;

-- ---------------------------------------------------------------------------
-- Tenancy and identity
-- ---------------------------------------------------------------------------
create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) > 0),
  created_at timestamptz not null default now()
);

create table public.branches (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  name text not null,
  invoice_prefix text not null check (invoice_prefix ~ '^[A-Za-z0-9]{1,4}$'),
  gstin text check (gstin is null or gstin ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  state_code text not null check (state_code ~ '^[0-9]{2}$'),
  address jsonb not null default '{}',
  phone text,
  timezone text not null default 'Asia/Kolkata',
  created_at timestamptz not null default now(),
  unique (org_id, invoice_prefix)
);

create table public.chairs (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  name text not null,
  active boolean not null default true,
  unique (branch_id, name)
);

create table public.staff_members (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  user_id uuid not null references auth.users (id),
  display_name text not null,
  role text not null check (role in ('owner', 'dentist', 'assistant', 'front_desk', 'manager', 'accountant')),
  branch_ids uuid[], -- null = all branches
  registration_number text, -- dental council registration, for dentists
  active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (org_id, user_id)
);

-- ---------------------------------------------------------------------------
-- Patients and consent
-- ---------------------------------------------------------------------------
create table public.patients (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  home_branch_id uuid references public.branches (id),
  patient_code text not null,
  full_name text not null check (length(trim(full_name)) > 0),
  phone text not null check (phone ~ '^\+?[0-9]{10,15}$'),
  phone_alt text,
  email text,
  date_of_birth date,
  age_years_at_registration smallint check (age_years_at_registration between 0 and 130),
  gender text check (gender in ('female', 'male', 'other', 'undisclosed')),
  address jsonb not null default '{}',
  state_code text check (state_code ~ '^[0-9]{2}$'),
  emergency_contact jsonb,
  abha_number text,  -- reserved for ABDM integration
  abha_address text, -- reserved for ABDM integration
  preferred_language text not null default 'en',
  notes text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (org_id, patient_code)
);
create index patients_org_phone_idx on public.patients (org_id, phone);
create index patients_org_name_idx on public.patients using gin (to_tsvector('simple', full_name));

create table public.patient_family_links (
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  related_patient_id uuid not null references public.patients (id),
  relation text not null,
  primary key (patient_id, related_patient_id),
  check (patient_id <> related_patient_id)
);

create table public.medical_alerts (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  kind text not null check (kind in ('condition', 'allergy', 'medication')),
  description text not null,
  severity text not null default 'medium' check (severity in ('low', 'medium', 'high')),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

-- DPDP-style consent records: never updated except to mark withdrawal.
create table public.consents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  purpose text not null check (purpose in ('data_processing', 'whatsapp_messages', 'treatment_plan', 'procedure', 'abdm_sharing')),
  version text not null,
  text_sha256 text not null,
  channel text not null check (channel in ('in_clinic', 'patient_link', 'whatsapp')),
  granted_at timestamptz not null default now(),
  withdrawn_at timestamptz,
  captured_by uuid references public.staff_members (id),
  signature_path text,
  ip inet,
  user_agent text
);
create index consents_patient_idx on public.consents (patient_id, purpose);

-- ---------------------------------------------------------------------------
-- Procedure catalogue
-- ---------------------------------------------------------------------------
create table public.procedures (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  code text not null,
  name text not null,
  category text not null default 'general',
  default_minutes smallint not null default 30 check (default_minutes > 0),
  price_paise bigint not null check (price_paise >= 0),
  doctor_fee_paise bigint not null default 0,
  lab_fee_paise bigint not null default 0,
  tax_treatment text not null default 'exempt' check (tax_treatment in ('exempt', 'taxable')),
  gst_rate_bps integer not null default 0 check (gst_rate_bps between 0 and 2800),
  sac_hsn text not null default '999312',
  followup_days integer check (followup_days > 0),
  tooth_level boolean not null default true,
  materials jsonb not null default '[]', -- placeholder for inventory auto-deduction
  active boolean not null default true,
  unique (org_id, code),
  check ((tax_treatment = 'exempt') = (gst_rate_bps = 0))
);

-- ---------------------------------------------------------------------------
-- Scheduling
-- ---------------------------------------------------------------------------
create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  patient_id uuid not null references public.patients (id),
  dentist_id uuid references public.staff_members (id),
  chair_id uuid references public.chairs (id),
  procedure_id uuid references public.procedures (id),
  plan_item_id uuid, -- fk added after plan_items exists
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'booked'
    check (status in ('booked', 'confirmed', 'arrived', 'in_chair', 'completed', 'no_show', 'cancelled')),
  source text not null default 'staff' check (source in ('walk_in', 'phone', 'whatsapp', 'patient_link', 'staff')),
  notes text,
  cancelled_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  -- A chair cannot hold two live appointments at once.
  constraint appointments_no_chair_overlap exclude using gist (
    chair_id with =, tstzrange(starts_at, ends_at) with &&
  ) where (chair_id is not null and status not in ('cancelled', 'no_show'))
  -- Dentists may overlap: one dentist often works two chairs while assistants prep.
);
create index appointments_branch_day_idx on public.appointments (branch_id, starts_at);
create index appointments_patient_idx on public.appointments (patient_id, starts_at desc);

create table public.waitlist (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  patient_id uuid not null references public.patients (id),
  preferred jsonb not null default '{}',
  note text,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

create table public.recalls (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  procedure_id uuid references public.procedures (id),
  reason text not null,
  due_date date not null,
  status text not null default 'due' check (status in ('due', 'messaged', 'booked', 'done', 'dismissed')),
  appointment_id uuid references public.appointments (id),
  created_at timestamptz not null default now()
);
create index recalls_due_idx on public.recalls (org_id, status, due_date);

-- ---------------------------------------------------------------------------
-- Clinical records
-- ---------------------------------------------------------------------------
create or replace function private.is_fdi(t smallint) returns boolean
language sql immutable as $$
  select (t / 10 between 1 and 4 and t % 10 between 1 and 8)
      or (t / 10 between 5 and 8 and t % 10 between 1 and 5)
$$;

create table public.encounters (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  patient_id uuid not null references public.patients (id),
  appointment_id uuid references public.appointments (id),
  dentist_id uuid references public.staff_members (id),
  chief_complaint text,
  diagnosis text,
  notes text,
  next_visit_plan text,
  created_at timestamptz not null default now(),
  signed_at timestamptz
);

create table public.tooth_findings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  encounter_id uuid references public.encounters (id),
  tooth smallint not null check (private.is_fdi(tooth)),
  surfaces text[] not null default '{}' check (surfaces <@ array['M', 'O', 'D', 'B', 'L']),
  condition text not null,
  status text not null default 'existing' check (status in ('existing', 'planned', 'completed')),
  note text,
  plan_item_id uuid,
  created_at timestamptz not null default now(),
  superseded_at timestamptz
);
create index tooth_findings_patient_idx on public.tooth_findings (patient_id, tooth);

create table public.prescriptions (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  encounter_id uuid references public.encounters (id),
  prescribed_by uuid references public.staff_members (id),
  notes text,
  created_at timestamptz not null default now()
);

create table public.prescription_items (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  prescription_id uuid not null references public.prescriptions (id),
  drug text not null,
  dose text,
  frequency text,
  duration text,
  instructions text
);

create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  encounter_id uuid references public.encounters (id),
  kind text not null check (kind in ('photo', 'iopa', 'opg', 'cbct', 'scan', 'document', 'signature')),
  teeth smallint[] not null default '{}',
  storage_path text not null unique,
  mime_type text,
  caption text,
  taken_at timestamptz,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Treatment plans
-- ---------------------------------------------------------------------------
create table public.treatment_plans (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  patient_id uuid not null references public.patients (id),
  title text not null default 'Treatment plan',
  status text not null default 'draft'
    check (status in ('draft', 'presented', 'accepted', 'partially_accepted', 'declined', 'completed')),
  current_version integer not null default 1,
  plan_discount_paise bigint not null default 0 check (plan_discount_paise >= 0),
  created_by uuid references public.staff_members (id),
  created_at timestamptz not null default now(),
  presented_at timestamptz,
  accepted_at timestamptz
);

create table public.plan_items (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  plan_id uuid not null references public.treatment_plans (id),
  procedure_id uuid references public.procedures (id),
  procedure_code text not null,
  description text not null,
  tooth smallint check (tooth is null or private.is_fdi(tooth)),
  surfaces text[] not null default '{}' check (surfaces <@ array['M', 'O', 'D', 'B', 'L']),
  phase smallint not null default 1 check (phase > 0),
  option_group text,
  option_key text,
  option_label text,
  price_paise bigint not null check (price_paise >= 0),
  discount_paise bigint not null default 0 check (discount_paise between 0 and price_paise),
  tax_treatment text not null default 'exempt' check (tax_treatment in ('exempt', 'taxable')),
  gst_rate_bps integer not null default 0,
  sac_hsn text not null default '999312',
  chair_minutes smallint not null default 30,
  status text not null default 'planned' check (status in ('planned', 'scheduled', 'completed', 'declined')),
  sort integer not null default 0,
  completed_at timestamptz,
  check ((option_group is null) = (option_key is null))
);
create index plan_items_plan_idx on public.plan_items (plan_id, sort);

alter table public.appointments
  add constraint appointments_plan_item_fk foreign key (plan_item_id) references public.plan_items (id);
alter table public.tooth_findings
  add constraint tooth_findings_plan_item_fk foreign key (plan_item_id) references public.plan_items (id);

-- Immutable snapshot of what was shown to the patient.
create table public.treatment_plan_versions (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  plan_id uuid not null references public.treatment_plans (id),
  version integer not null,
  snapshot jsonb not null,
  total_paise bigint not null,
  created_by uuid references public.staff_members (id),
  created_at timestamptz not null default now(),
  unique (plan_id, version)
);

create table public.plan_acceptances (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  plan_id uuid not null references public.treatment_plans (id),
  version integer not null,
  selection jsonb not null default '{}',
  accepted_item_ids uuid[] not null,
  consent_id uuid references public.consents (id),
  channel text not null check (channel in ('in_clinic', 'patient_link')),
  signed_name text,
  signature_path text,
  ip inet,
  user_agent text,
  accepted_at timestamptz not null default now(),
  foreign key (plan_id, version) references public.treatment_plan_versions (plan_id, version)
);

-- ---------------------------------------------------------------------------
-- Billing
-- ---------------------------------------------------------------------------
create table public.invoice_series (
  branch_id uuid not null references public.branches (id),
  fy_start integer not null,
  last_seq integer not null default 0,
  primary key (branch_id, fy_start)
);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  patient_id uuid not null references public.patients (id),
  plan_id uuid references public.treatment_plans (id),
  number text not null check (length(number) <= 16 and number ~ '^[A-Za-z0-9/-]+$'),
  invoice_date date not null default current_date,
  supply_type text not null check (supply_type in ('intra_state', 'inter_state')),
  place_of_supply text not null check (place_of_supply ~ '^[0-9]{2}$'),
  customer_gstin text,
  taxable_paise bigint not null,
  cgst_paise bigint not null default 0,
  sgst_paise bigint not null default 0,
  igst_paise bigint not null default 0,
  total_paise bigint not null,
  status text not null default 'issued' check (status in ('issued', 'cancelled')),
  irn text, -- reserved for e-invoicing
  issued_by uuid references public.staff_members (id),
  created_at timestamptz not null default now(),
  unique (org_id, number),
  check (total_paise = taxable_paise + cgst_paise + sgst_paise + igst_paise)
);

create table public.invoice_lines (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  invoice_id uuid not null references public.invoices (id),
  plan_item_id uuid references public.plan_items (id),
  description text not null,
  sac_hsn text not null,
  quantity integer not null default 1 check (quantity > 0),
  unit_price_paise bigint not null,
  discount_paise bigint not null default 0,
  gst_rate_bps integer not null default 0,
  taxable_paise bigint not null,
  cgst_paise bigint not null default 0,
  sgst_paise bigint not null default 0,
  igst_paise bigint not null default 0,
  total_paise bigint not null,
  check (taxable_paise = unit_price_paise * quantity - discount_paise),
  check (total_paise = taxable_paise + cgst_paise + sgst_paise + igst_paise)
);

create table public.cash_up_sessions (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  business_date date not null,
  expected jsonb not null,
  counted jsonb not null,
  variance_paise bigint not null,
  note text,
  closed_by uuid references public.staff_members (id),
  closed_at timestamptz not null default now(),
  unique (branch_id, business_date)
);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  branch_id uuid not null references public.branches (id),
  patient_id uuid not null references public.patients (id),
  invoice_id uuid references public.invoices (id), -- null = advance/deposit
  amount_paise bigint not null check (amount_paise > 0),
  method text not null check (method in ('cash', 'card', 'upi', 'payment_link', 'bank_transfer')),
  status text not null default 'captured' check (status in ('pending', 'captured', 'failed')),
  gateway text,
  gateway_ref text unique,
  received_by uuid references public.staff_members (id),
  received_at timestamptz not null default now(),
  cash_up_id uuid references public.cash_up_sessions (id)
);
create index payments_branch_day_idx on public.payments (branch_id, received_at);

create table public.refunds (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  payment_id uuid not null references public.payments (id),
  amount_paise bigint not null check (amount_paise > 0),
  method text not null check (method in ('cash', 'card', 'upi', 'payment_link', 'bank_transfer')),
  reason text not null,
  gateway_ref text,
  created_by uuid references public.staff_members (id),
  created_at timestamptz not null default now()
);

create table public.credit_notes (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  invoice_id uuid not null references public.invoices (id),
  number text not null,
  amount_paise bigint not null check (amount_paise > 0),
  reason text not null,
  created_by uuid references public.staff_members (id),
  created_at timestamptz not null default now(),
  unique (org_id, number)
);

-- ---------------------------------------------------------------------------
-- Messaging
-- ---------------------------------------------------------------------------
create table public.message_templates (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  key text not null check (key in (
    'appointment_confirmation', 'appointment_reminder', 'plan_share', 'post_op',
    'payment_link', 'receipt', 'review_request', 'recall')),
  wa_template_name text not null,
  language text not null default 'en',
  body_preview text not null,
  active boolean not null default true,
  unique (org_id, key, language)
);

create table public.message_log (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid references public.patients (id),
  template_key text not null,
  channel text not null check (channel in ('whatsapp', 'sms')),
  to_phone text not null,
  status text not null default 'queued' check (status in ('queued', 'sent', 'delivered', 'read', 'failed', 'skipped_no_consent')),
  provider_message_id text unique,
  related_type text,
  related_id uuid,
  error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.opt_outs (
  org_id uuid not null references public.organizations (id),
  phone text not null,
  channel text not null check (channel in ('whatsapp', 'sms')),
  source text not null,
  opted_out_at timestamptz not null default now(),
  primary key (org_id, phone, channel)
);

-- Tokens behind patient links (/p/<token>). Only the hash is stored.
create table public.patient_access_tokens (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  patient_id uuid not null references public.patients (id),
  purpose text not null check (purpose in ('appointment', 'plan', 'payment', 'documents')),
  entity_id uuid not null,
  token_sha256 text not null unique,
  expires_at timestamptz not null,
  otp_verified_at timestamptz,
  used_at timestamptz,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Derived views (security_invoker so RLS of the caller applies)
-- ---------------------------------------------------------------------------
create view public.patient_ledger_v with (security_invoker = true) as
  select org_id, patient_id, 'invoice'::text as kind, id as ref_id, total_paise as amount_paise, created_at as at
    from public.invoices where status = 'issued'
  union all
  select org_id, patient_id, 'payment', id, -amount_paise, received_at
    from public.payments where status = 'captured'
  union all
  select r.org_id, p.patient_id, 'refund', r.id, r.amount_paise, r.created_at
    from public.refunds r join public.payments p on p.id = r.payment_id
  union all
  select c.org_id, i.patient_id, 'credit_note', c.id, -c.amount_paise, c.created_at
    from public.credit_notes c join public.invoices i on i.id = c.invoice_id;

create view public.patient_balances_v with (security_invoker = true) as
  select org_id, patient_id, sum(amount_paise)::bigint as balance_paise
  from public.patient_ledger_v group by org_id, patient_id;
