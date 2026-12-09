-- Week 6: report support, and hardening.

-- ---------------------------------------------------------------------------
-- Function privileges. Postgres grants EXECUTE on new functions to PUBLIC, so
-- the earlier "revoke ... from anon" lines did not stop anon (a member of
-- PUBLIC). Close that, and make it the default for future functions.
-- ---------------------------------------------------------------------------
revoke execute on all functions in schema public from public, anon;
revoke execute on all functions in schema private from public, anon;
alter default privileges in schema public revoke execute on functions from public, anon;
alter default privileges in schema private revoke execute on functions from public, anon;

grant execute on function public.issue_invoice(jsonb, jsonb) to authenticated;
grant execute on function public.create_organization(text, text, text, text, text) to authenticated;
grant execute on function public.log_patient_access(uuid) to authenticated;
grant execute on function public.present_plan(uuid, jsonb, bigint) to authenticated;
grant execute on function public.record_plan_decision(uuid, integer, jsonb, uuid[], text, text, text, text) to authenticated;
grant execute on function public.issue_credit_note(uuid, bigint, text) to authenticated;
grant execute on function public.close_cash_up(uuid, date, bigint, text) to authenticated;
grant execute on function public.queue_message(uuid, text, text, uuid, jsonb) to authenticated;
-- RLS policies and triggers call private helpers as the signed-in user.
grant execute on all functions in schema private to authenticated, service_role;
-- Edge functions (service role) only.
grant execute on function public.enqueue_message_service(uuid, text, text, uuid, jsonb) to service_role;
grant execute on function public.decide_plan_via_link(text, integer, jsonb, uuid[], text, text, text, inet, text) to service_role;
grant execute on function public.appointment_action_via_link(text, text) to service_role;

-- Nothing in the app reads tables as anon.
revoke all on all tables in schema public from anon;
alter default privileges in schema public revoke all on tables from anon;

-- ---------------------------------------------------------------------------
-- Patient links: a new link for the same thing replaces the old one, so an
-- old WhatsApp message stops working once a newer one is sent.
-- ---------------------------------------------------------------------------
create or replace function private.revoke_older_links() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.patient_access_tokens
     set revoked_at = now()
   where entity_id = new.entity_id and purpose = new.purpose and id <> new.id and revoked_at is null;
  return null;
end $$;

create trigger patient_access_tokens_supersede after insert on public.patient_access_tokens
  for each row execute function private.revoke_older_links();

-- Tokens and codes are never readable by staff; only edge functions use them.
drop policy if exists patient_access_tokens_read on public.patient_access_tokens;

-- ---------------------------------------------------------------------------
-- Reports
-- ---------------------------------------------------------------------------
-- What is paid, credited and still due per issued invoice (RLS of the caller applies).
create view public.invoice_balances_v with (security_invoker = true) as
  select i.id, i.org_id, i.branch_id, i.patient_id, i.number, i.invoice_date, i.total_paise,
         coalesce(p.paid, 0)::bigint as paid_paise,
         coalesce(c.credited, 0)::bigint as credited_paise,
         greatest(i.total_paise - coalesce(p.paid, 0) - coalesce(c.credited, 0), 0)::bigint as outstanding_paise
    from public.invoices i
    left join lateral (
      select sum(pp.amount_paise - coalesce((select sum(r.amount_paise) from public.refunds r where r.payment_id = pp.id), 0)) as paid
        from public.payments pp where pp.invoice_id = i.id and pp.status = 'captured'
    ) p on true
    left join lateral (
      select sum(cn.amount_paise) as credited from public.credit_notes cn where cn.invoice_id = i.id
    ) c on true
   where i.status = 'issued';
grant select on public.invoice_balances_v to authenticated;

create index if not exists invoices_branch_date_idx on public.invoices (branch_id, invoice_date);
create index if not exists payments_invoice_idx on public.payments (invoice_id) where invoice_id is not null;
create index if not exists refunds_payment_idx on public.refunds (payment_id);
create index if not exists credit_notes_invoice_idx on public.credit_notes (invoice_id);
create index if not exists treatment_plans_branch_presented_idx on public.treatment_plans (branch_id, presented_at);
create index if not exists audit_log_org_table_at_idx on public.audit_log (org_id, table_name, at desc);
create index if not exists patient_access_tokens_entity_idx on public.patient_access_tokens (entity_id, purpose) where revoked_at is null;
