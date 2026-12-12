-- Each clinic's own WhatsApp, SMS (MSG91) and Razorpay accounts. Until now one
-- set of keys in the server settings served every clinic, so a second clinic's
-- patients would have been messaged from the first clinic's number, and paid
-- into its bank account.
--
-- The keys themselves are kept encrypted in Supabase Vault. The table holds only
-- what is safe to show an owner (the WhatsApp number's id, the Razorpay key id,
-- template names). Each account's keys are one Vault secret, named after the
-- clinic and the account. Staff can never read a key back: an owner
-- types it in, and only the server functions read it.

create table public.clinic_accounts (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  provider text not null check (provider in ('whatsapp', 'sms', 'razorpay')),
  settings jsonb not null default '{}' check (jsonb_typeof(settings) = 'object'),
  keys_changed_at timestamptz not null default now(),
  updated_by uuid,
  updated_at timestamptz not null default now(),
  unique (org_id, provider),
  constraint clinic_accounts_updated_by_fkey foreign key (org_id, updated_by)
    references public.staff_members (org_id, id)
);
alter table public.clinic_accounts enable row level security;

-- Owners and managers see which accounts are set up. Only owners change them.
create policy clinic_accounts_read on public.clinic_accounts for select to authenticated
  using (org_id in (select private.my_org_ids_as(array['owner', 'manager'])));
revoke all on public.clinic_accounts from public, anon, authenticated;
grant select on public.clinic_accounts to authenticated;
grant all on public.clinic_accounts to service_role;

create trigger clinic_accounts_audit after insert or update or delete on public.clinic_accounts
  for each row execute function private.audit_row();

create function private.account_secret_name(p_org uuid, p_provider text) returns text
language sql immutable set search_path = '' as $$
  select 'clinic_account_' || p_org || '_' || p_provider
$$;

create function private.account_text(p jsonb, p_key text) returns text
language sql immutable set search_path = '' as $$
  select nullif(trim(coalesce(p ->> p_key, '')), '')
$$;

-- Owner only. Settings are replaced. A key left empty keeps the one saved
-- before; the first save needs them all. Returns the settings now saved.
create function public.save_clinic_account(p_branch uuid, p_provider text, p_settings jsonb, p_keys jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_org uuid;
  v_row public.clinic_accounts;
  v_old jsonb := '{}';
  v_keys jsonb;
  v_settings jsonb;
  v_needed text[];
  v_key text;
  v_langs text[];
  v_secret uuid;
begin
  select org_id into v_org from public.branches where id = p_branch;
  if v_org is null or not private.has_role(v_org, array['owner']) then
    raise exception 'Only an owner can change the clinic''s accounts.' using errcode = '42501';
  end if;
  if p_provider is null or p_provider not in ('whatsapp', 'sms', 'razorpay') then
    raise exception 'Unknown account.' using errcode = '22023';
  end if;
  p_settings := coalesce(p_settings, '{}');
  p_keys := coalesce(p_keys, '{}');

  select * into v_row from public.clinic_accounts where org_id = v_org and provider = p_provider for update;
  select id, coalesce(decrypted_secret, '{}')::jsonb into v_secret, v_old
    from vault.decrypted_secrets where name = private.account_secret_name(v_org, p_provider);
  v_old := coalesce(v_old, '{}');

  if p_provider = 'whatsapp' then
    v_needed := array['token', 'app_secret'];
    if coalesce(private.account_text(p_settings, 'phone_number_id'), '') !~ '^[0-9]{6,25}$' then
      raise exception 'Enter the phone number ID from Meta: digits only.' using errcode = '22000';
    end if;
    if coalesce(private.account_text(p_settings, 'otp_template'), 'dantara_otp') !~ '^[a-z0-9_]{1,100}$' then
      raise exception 'A template name has only small letters, digits and _.' using errcode = '22000';
    end if;
    -- A code template in a language Meta has not approved would lock patients
    -- out, so English, which is always approved first, is always listed.
    select coalesce(array_agg(distinct l order by l), '{}') into v_langs
      from jsonb_array_elements_text(case when jsonb_typeof(p_settings -> 'otp_languages') = 'array'
                                          then p_settings -> 'otp_languages' else '[]' end) l;
    if not v_langs <@ array['en', 'hi', 'te'] then
      raise exception 'Unknown language for codes.' using errcode = '22000';
    end if;
    v_settings := jsonb_build_object(
      'phone_number_id', private.account_text(p_settings, 'phone_number_id'),
      'otp_template', coalesce(private.account_text(p_settings, 'otp_template'), 'dantara_otp'),
      'otp_languages', to_jsonb(array(select distinct x from unnest(v_langs || array['en']) x order by 1)),
      -- Meta asks for this when the webhook is added. It only proves the
      -- address is ours, so it is made here and shown to the owner.
      'verify_token', coalesce(v_row.settings ->> 'verify_token', encode(extensions.gen_random_bytes(16), 'hex')));
  elsif p_provider = 'sms' then
    v_needed := array['auth_key'];
    if coalesce(private.account_text(p_settings, 'otp_template_id'), 'x') !~ '^[A-Za-z0-9]{1,40}$' then
      raise exception 'The MSG91 template ID has only letters and digits.' using errcode = '22000';
    end if;
    v_settings := jsonb_strip_nulls(jsonb_build_object('otp_template_id', private.account_text(p_settings, 'otp_template_id')));
  else
    v_needed := array['key_secret', 'webhook_secret'];
    if coalesce(private.account_text(p_settings, 'key_id'), '') !~ '^rzp_(test|live)_[A-Za-z0-9]{6,40}$' then
      raise exception 'Enter the Razorpay key ID: it starts with rzp_live_ or rzp_test_.' using errcode = '22000';
    end if;
    -- A key secret belongs to one key id, so a new id needs its secret.
    if v_row.settings ->> 'key_id' is distinct from private.account_text(p_settings, 'key_id')
       and private.account_text(p_keys, 'key_secret') is null then
      raise exception 'A new key ID needs its key secret too.' using errcode = '22000';
    end if;
    v_settings := jsonb_build_object('key_id', private.account_text(p_settings, 'key_id'));
  end if;

  v_keys := '{}';
  foreach v_key in array v_needed loop
    if private.account_text(p_keys, v_key) is not null then
      if length(p_keys ->> v_key) > 500 or trim(p_keys ->> v_key) ~ '\s' or length(trim(p_keys ->> v_key)) < 8 then
        raise exception 'That key does not look right. Copy it again, without spaces.' using errcode = '22000';
      end if;
      v_keys := v_keys || jsonb_build_object(v_key, trim(p_keys ->> v_key));
    elsif private.account_text(v_old, v_key) is not null then
      v_keys := v_keys || jsonb_build_object(v_key, v_old ->> v_key);
    else
      raise exception 'Enter every key the first time.' using errcode = '22000';
    end if;
  end loop;

  if v_secret is null then
    perform vault.create_secret(v_keys::text, private.account_secret_name(v_org, p_provider),
                                'Dantara: ' || p_provider || ' keys of one clinic');
  elsif v_keys is distinct from v_old then
    perform vault.update_secret(v_secret, v_keys::text);
  end if;
  if v_row.id is null then
    insert into public.clinic_accounts (org_id, provider, settings, updated_by)
    values (v_org, p_provider, v_settings, private.my_staff_id(v_org));
  else
    update public.clinic_accounts
       set settings = v_settings,
           keys_changed_at = case when v_keys is distinct from v_old then now() else keys_changed_at end,
           updated_by = private.my_staff_id(v_org), updated_at = now()
     where id = v_row.id;
  end if;
  return v_settings;
end $$;
revoke execute on function public.save_clinic_account(uuid, text, jsonb, jsonb) from public, anon;
grant execute on function public.save_clinic_account(uuid, text, jsonb, jsonb) to authenticated;

-- Owner only. The keys are deleted from Vault as well.
create function public.remove_clinic_account(p_branch uuid, p_provider text)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_org uuid;
begin
  select org_id into v_org from public.branches where id = p_branch;
  if v_org is null or not private.has_role(v_org, array['owner']) then
    raise exception 'Only an owner can change the clinic''s accounts.' using errcode = '42501';
  end if;
  delete from public.clinic_accounts where org_id = v_org and provider = p_provider;
  delete from vault.secrets where name = private.account_secret_name(v_org, p_provider);
end $$;
revoke execute on function public.remove_clinic_account(uuid, text) from public, anon;
grant execute on function public.remove_clinic_account(uuid, text) to authenticated;

-- For the server functions only: the settings and keys of one clinic's account,
-- {"settings": {...}, "keys": {...}}, or null when it has none.
create function public.clinic_account_keys(p_org uuid, p_provider text)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('settings', a.settings, 'keys', coalesce(s.decrypted_secret, '{}')::jsonb)
    from public.clinic_accounts a
    join vault.decrypted_secrets s on s.name = private.account_secret_name(a.org_id, a.provider)
   where a.org_id = p_org and a.provider = p_provider
$$;
revoke execute on function public.clinic_account_keys(uuid, text) from public, anon, authenticated;
grant execute on function public.clinic_account_keys(uuid, text) to service_role;
