-- Table permissions for the apps and the server functions.
--
-- Supabase used to give both roles access to every new table. New projects no
-- longer do, so the permissions are stated here. They are the same for old and
-- new installations: existing ones lose the rights that no part of Dantara uses.
--
-- A later migration that adds a table must grant access to it as well.

-- Signed-in staff. Row-level security still decides which rows.
revoke all on all tables in schema public from authenticated;
grant select, insert, update on all tables in schema public to authenticated;
grant delete on public.plan_items to authenticated;

-- Written only by the database itself, through functions, or by the server.
revoke insert, update on
  public.audit_log, public.cash_up_sessions, public.credit_notes, public.credit_note_series,
  public.invoice_series, public.invoices, public.invoice_lines, public.message_log,
  public.opt_outs, public.patient_access_tokens
  from authenticated;

-- Server functions, which hold the secret key.
grant select, insert, update, delete on all tables in schema public to service_role;

-- The payments trigger calls private.is_service(). Without this, Razorpay's
-- "paid" and "expired" events failed and the bill stayed due.
grant usage on schema private to service_role;
