-- pgTAP tests for week 5: payments, refunds, credit notes, cash-up, message
-- queue and reminders, and patient-link actions.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000f1', 'owner-f@test.local');
create temp table ctx (k text primary key, v uuid);
grant all on ctx to authenticated, service_role;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}';
insert into ctx values ('org', public.create_organization('Clinic F', 'HSR', '29', 'HSR', 'Dr F'));
insert into ctx select 'branch', id from public.branches limit 1;
insert into ctx select 'chair', id from public.chairs limit 1;
insert into public.patients (org_id, full_name, phone) values ((select v from ctx where k = 'org'), 'Asha Rao', '9876543210');
insert into ctx select 'patient', id from public.patients limit 1;

-- An exempt invoice of 6,000.
insert into ctx select 'invoice', (public.issue_invoice(
  jsonb_build_object('branch_id', (select v from ctx where k = 'branch'), 'patient_id', (select v from ctx where k = 'patient'),
    'supply_type', 'intra_state', 'taxable_paise', 600000, 'total_paise', 600000),
  jsonb_build_array(jsonb_build_object('description', 'Root canal', 'sac_hsn', '999312', 'unit_price_paise', 600000,
    'taxable_paise', 600000, 'total_paise', 600000)))).id;

create function pg_temp.pay(p_amount bigint, p_method text default 'cash', p_status text default 'captured', p_gateway text default null)
returns uuid language sql as $$
  insert into public.payments (org_id, branch_id, patient_id, invoice_id, amount_paise, method, status, gateway, received_at)
  values ((select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
          (select v from ctx where k = 'invoice'), p_amount, p_method, p_status, p_gateway, now() - interval '3 days')
  returning id
$$;

-- Payments
select throws_ok($$select pg_temp.pay(700000)$$, '22000', null, 'a payment cannot be more than what is due');
insert into ctx select 'cash', pg_temp.pay(200000);
select ok((select received_at > now() - interval '1 minute' from public.payments where id = (select v from ctx where k = 'cash')),
  'counter payments are stamped now, whatever the client sends');
insert into ctx select 'upi', pg_temp.pay(300000, 'upi');
select is(private.invoice_outstanding((select v from ctx where k = 'invoice')), 100000::bigint, '1,000 is still due');
select throws_ok($$select pg_temp.pay(100000, 'payment_link', 'pending', 'razorpay')$$, '42501', null,
  'staff cannot create gateway payments');
select throws_ok(
  format($$update public.payments set amount_paise = 1 where id = %L$$, (select v from ctx where k = 'cash')),
  '42501', null, 'payments cannot be edited');

-- Refunds
select throws_ok(
  format($$insert into public.refunds (org_id, payment_id, amount_paise, method, reason) values (%L, %L, 200001, 'cash', 'x')$$,
    (select v from ctx where k = 'org'), (select v from ctx where k = 'cash')),
  '22000', null, 'a refund cannot be more than the payment');
select lives_ok(
  format($$insert into public.refunds (org_id, payment_id, amount_paise, method, reason) values (%L, %L, 50000, 'cash', 'Overcharged')$$,
    (select v from ctx where k = 'org'), (select v from ctx where k = 'cash')),
  'a partial refund is recorded');
select is(private.invoice_outstanding((select v from ctx where k = 'invoice')), 150000::bigint, 'the refund is owed again');

-- Credit notes
select throws_ok(
  format($$insert into public.credit_notes (org_id, invoice_id, number, amount_paise, reason) values (%L, %L, 'X1', 100, 'x')$$,
    (select v from ctx where k = 'org'), (select v from ctx where k = 'invoice')),
  '42501', null, 'credit notes are issued only through issue_credit_note');
select is((public.issue_credit_note((select v from ctx where k = 'invoice'), 50000, 'Goodwill')).number,
  'HSRC/' || lpad((private.fy_start(current_date) % 100)::text, 2, '0') || '-'
    || lpad(((private.fy_start(current_date) + 1) % 100)::text, 2, '0') || '/0001',
  'credit notes have their own series');
select throws_ok(format($$select public.issue_credit_note(%L, 600000, 'too much')$$, (select v from ctx where k = 'invoice')),
  '22000', null, 'a credit note cannot exceed what is left on the invoice');

-- Cash-up: 2,000 cash - 500 refund = 1,500 expected; 1,450 counted.
select is((public.close_cash_up((select v from ctx where k = 'branch'), (now() at time zone 'Asia/Kolkata')::date, 145000)).variance_paise,
  -5000::bigint, 'cash-up variance is counted minus expected cash');
select is((select count(*)::int from public.payments where cash_up_id is not null), 2, 'the day''s payments are linked to the cash-up');
select throws_ok(format($$select public.close_cash_up(%L, (now() at time zone 'Asia/Kolkata')::date, 0)$$, (select v from ctx where k = 'branch')),
  '23505', null, 'a day is closed once');

-- Messages
select is((public.queue_message((select v from ctx where k = 'patient'), 'receipt')).status, 'skipped_no_consent',
  'no WhatsApp without consent');
insert into public.consents (org_id, patient_id, purpose, version, text_sha256, channel)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'patient'), 'whatsapp_messages', 'v1', 'x', 'in_clinic';
select is((public.queue_message((select v from ctx where k = 'patient'), 'receipt')).status, 'queued', 'queued with consent');

insert into public.appointments (org_id, branch_id, patient_id, chair_id, starts_at, ends_at)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'branch'), (select v from ctx where k = 'patient'),
       (select v from ctx where k = 'chair'), now() + interval '20 hours', now() + interval '21 hours';
insert into ctx select 'appt', id from public.appointments limit 1;
select is((select count(*)::int from public.message_log where template_key = 'appointment_confirmation'), 1,
  'a new booking queues a confirmation');

reset role;
select private.queue_due_reminders(now());
select is((select count(*)::int from public.message_log
            where template_key = 'appointment_reminder' and related_id = (select v from ctx where k = 'appt')), 1,
  'the day-before reminder is queued');
select is(private.queue_due_reminders(now()), 0, 'and only once');

-- Patient links: only the service role may act, and only with a live token.
insert into public.patient_access_tokens (org_id, patient_id, purpose, entity_id, token_sha256, expires_at)
select (select v from ctx where k = 'org'), (select v from ctx where k = 'patient'), 'appointment',
       (select v from ctx where k = 'appt'), 'hash-appt', now() + interval '7 days';
set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';
select is(public.appointment_action_via_link('hash-appt', 'confirm'), 'confirmed', 'the patient confirms from their link');

select * from finish();
rollback;
