-- Telugu for patients. Everything added here is a draft and is switched off:
--   * procedures.translations holds each treatment's name and after-care in
--     other languages. Patients see it only once the clinic marks it checked.
--   * every message gets a Telugu version, inactive until WhatsApp approves it.
-- Until then patients get English, as before. Bills and PDFs stay in English.

-- ---------------------------------------------------------------------------
-- Treatment names and after-care
-- ---------------------------------------------------------------------------
alter table public.procedures
  add column translations jsonb not null default '{}'
    check (jsonb_typeof(translations) = 'object' and length(translations::text) <= 20000);

comment on column public.procedures.translations is
  'By language code: {"te": {"name": "...", "aftercare": "one step per line", "checked": false}}. Shown to patients only when checked is true.';

create or replace function private.default_translations(p_code text) returns jsonb
language sql immutable set search_path = '' as $$
  select case when t.name is null then '{}'::jsonb else
    jsonb_build_object('te', jsonb_build_object('name', t.name, 'aftercare', coalesce(t.aftercare, ''), 'checked', false)) end
  from (select
    case upper(p_code)
      when 'CONS' then 'కన్సల్టేషన్, దంత పరీక్ష'
      when 'IOPA' then 'పంటి ఎక్స్-రే (IOPA)'
      when 'OPG'  then 'మొత్తం దవడ ఎక్స్-రే (OPG)'
      when 'SCL'  then 'పళ్ల క్లీనింగ్, పాలిషింగ్'
      when 'FLU'  then 'ఫ్లోరైడ్ పూత'
      when 'PFS'  then 'పళ్ల గుంటలకు సీలెంట్'
      when 'GIC'  then 'GIC ఫిల్లింగ్'
      when 'CMP'  then 'పంటి రంగు ఫిల్లింగ్ (కాంపోజిట్)'
      when 'RCT'  then 'రూట్ కెనాల్ చికిత్స'
      when 'PULP' then 'పాల పంటికి రూట్ కెనాల్ (పల్పెక్టమీ)'
      when 'PFM'  then 'PFM క్రౌన్ (క్యాప్)'
      when 'ZRC'  then 'జిర్కోనియా క్రౌన్ (క్యాప్)'
      when 'EXT'  then 'పన్ను తీయడం'
      when 'SEXT' then 'సర్జరీతో పన్ను తీయడం'
      when 'IMP'  then 'డెంటల్ ఇంప్లాంట్'
      when 'CRP'  then 'చిగుళ్ల లోతైన క్లీనింగ్'
      when 'CD'   then 'పూర్తి కట్టుడు పళ్ల సెట్'
      when 'ORTH' then 'బ్రేసెస్ అడ్జస్ట్‌మెంట్ విజిట్'
      when 'WHT'  then 'పళ్లు తెల్లబరచడం (వైటెనింగ్)'
      when 'VEN'  then 'వెనీర్ (పంటి ముందు పొర)'
    end as name,
    case upper(p_code)
      when 'EXT' then e'గాజ్‌ను 30–45 నిమిషాలు గట్టిగా కొరికి పట్టుకోండి, తర్వాత నెమ్మదిగా తీసేయండి.\n24 గంటలు ఉమ్మవద్దు, నోరు పుక్కిలించవద్దు, స్ట్రాతో తాగవద్దు.\nఈరోజు మెత్తని, చల్లని ఆహారం తినండి. రెండో వైపుతో నమలండి.\nరేపటి నుంచి భోజనం తర్వాత గోరువెచ్చని ఉప్పు నీటితో నెమ్మదిగా పుక్కిలించండి.\nకనీసం 48 గంటలు పొగ తాగవద్దు.\nకొద్దిగా రక్తం ఊరడం సహజం. రక్తం ఎక్కువగా వస్తుంటే, లేదా 3 రోజుల తర్వాత నొప్పి లేదా వాపు పెరుగుతుంటే క్లినిక్‌కు కాల్ చేయండి.'
      when 'SEXT' then e'గాజ్‌ను 45 నిమిషాలు గట్టిగా కొరికి పట్టుకోండి, తర్వాత నెమ్మదిగా తీసేయండి.\nఈరోజు చెంపపై ఐస్ ప్యాక్‌ను ఒక్కోసారి 10 నిమిషాల చొప్పున పెట్టండి.\n24 గంటలు ఉమ్మవద్దు, నోరు పుక్కిలించవద్దు, స్ట్రాతో తాగవద్దు.\nమెత్తని, చల్లని ఆహారం తినండి. రెండో వైపుతో నమలండి.\nరేపటి నుంచి భోజనం తర్వాత గోరువెచ్చని ఉప్పు నీటితో నెమ్మదిగా పుక్కిలించండి.\nకనీసం 48 గంటలు పొగ తాగవద్దు.\nమందులను డాక్టర్ రాసినట్లే వేసుకోండి.\nరక్తం ఎక్కువగా వస్తుంటే, జ్వరం ఉంటే, లేదా 3 రోజుల తర్వాత వాపు పెరుగుతుంటే క్లినిక్‌కు కాల్ చేయండి.'
      when 'RCT' then e'తిమ్మిరి తగ్గే వరకు ఏమీ తినవద్దు.\nక్రౌన్ లేదా చివరి ఫిల్లింగ్ అయ్యే వరకు ఈ పంటితో గట్టి ఆహారం నమలవద్దు.\nకొన్ని రోజులు కొద్దిగా నొప్పి ఉండటం సహజం.\nమందులను డాక్టర్ రాసినట్లే వేసుకోండి.\nతాత్కాలిక ఫిల్లింగ్ ఊడిపోతే, లేదా వాపు లేదా తీవ్రమైన నొప్పి ఉంటే క్లినిక్‌కు కాల్ చేయండి.'
      when 'PULP' then e'తిమ్మిరి తగ్గే వరకు మీ పిల్లలకు ఏమీ తినిపించవద్దు. వారు పెదవిని లేదా చెంపను కొరుక్కోకుండా చూసుకోండి.\nఈరోజంతా మెత్తని ఆహారం ఇవ్వండి.\nకొద్దిగా నొప్పి ఉండటం సహజం.\nవాపు లేదా జ్వరం ఉంటే క్లినిక్‌కు కాల్ చేయండి.'
      when 'GIC' then e'తిమ్మిరి తగ్గే వరకు ఏమీ తినవద్దు.\n24 గంటలు ఈ పంటితో గట్టి, అంటుకునే ఆహారం తినవద్దు.\nకొన్ని రోజులు చల్లటివి తగిలితే కొద్దిగా జివ్వుమనడం సహజం.\nతిమ్మిరి తగ్గిన తర్వాత కొరికినప్పుడు ఫిల్లింగ్ ఎత్తుగా అనిపిస్తే క్లినిక్‌కు కాల్ చేయండి.'
      when 'CMP' then e'తిమ్మిరి తగ్గిన తర్వాత తినవచ్చు.\nకొన్ని రోజులు చల్లటివి తగిలితే కొద్దిగా జివ్వుమనడం సహజం.\nతిమ్మిరి తగ్గిన తర్వాత కొరికినప్పుడు ఫిల్లింగ్ ఎత్తుగా అనిపిస్తే క్లినిక్‌కు కాల్ చేయండి.'
      when 'PFS' then e'మీరు మామూలుగా తినవచ్చు, తాగవచ్చు.\nసీలెంట్ వేసిన పళ్లతో ఐస్ లేదా చాలా గట్టి ఆహారం నమలవద్దు.\nమీ తర్వాతి విజిట్‌లో సీలెంట్లను పరీక్షిస్తాము.'
      when 'SCL' then e'ఒకటి రెండు రోజులు చిగుళ్లు కొద్దిగా నొప్పిగా ఉండవచ్చు లేదా కొద్దిగా రక్తం రావచ్చు.\nకొన్ని రోజులు చల్లటివి తగిలితే పళ్లు జివ్వుమనవచ్చు.\nమెత్తని బ్రష్‌తో రోజుకు రెండుసార్లు బ్రష్ చేయండి. పళ్ల మధ్య రోజూ శుభ్రం చేయండి.'
      when 'CRP' then e'కొన్ని రోజులు చిగుళ్లు నొప్పిగా ఉండవచ్చు.\nభోజనం తర్వాత గోరువెచ్చని ఉప్పు నీటితో నెమ్మదిగా పుక్కిలించండి.\nమెత్తని బ్రష్‌తో రోజుకు రెండుసార్లు నెమ్మదిగా బ్రష్ చేయండి. పళ్ల మధ్య రోజూ శుభ్రం చేయండి.\nవాపు లేదా రక్తం రావడం పెరిగితే క్లినిక్‌కు కాల్ చేయండి.'
      when 'FLU' then e'30 నిమిషాలు ఏమీ తినవద్దు, తాగవద్దు, పుక్కిలించవద్దు.\nఈ రాత్రి నుంచి ఎప్పటిలాగే బ్రష్ చేయండి.'
      when 'PFM' then e'తాత్కాలిక క్రౌన్ ఉంటే, దానితో అంటుకునే, గట్టి ఆహారం తినవద్దు. ఫ్లాస్‌ను పక్క నుంచి జరిపి బయటకు తీయండి.\nచివరి క్రౌన్ పెట్టిన తర్వాత తినడానికి 1 గంట ఆగండి.\nక్రౌన్ ఎత్తుగా అనిపిస్తే లేదా వదులైతే క్లినిక్‌కు కాల్ చేయండి.'
      when 'ZRC' then e'తాత్కాలిక క్రౌన్ ఉంటే, దానితో అంటుకునే, గట్టి ఆహారం తినవద్దు. ఫ్లాస్‌ను పక్క నుంచి జరిపి బయటకు తీయండి.\nచివరి క్రౌన్ పెట్టిన తర్వాత తినడానికి 1 గంట ఆగండి.\nక్రౌన్ ఎత్తుగా అనిపిస్తే లేదా వదులైతే క్లినిక్‌కు కాల్ చేయండి.'
      when 'IMP' then e'ఈరోజు చెంపపై ఐస్ ప్యాక్‌ను ఒక్కోసారి 10 నిమిషాల చొప్పున పెట్టండి.\nమెత్తని ఆహారం తినండి. రెండో వైపుతో నమలండి.\nపొగ తాగవద్దు: దానివల్ల ఇంప్లాంట్ మానకుండా పోవచ్చు.\nరేపటి నుంచి గోరువెచ్చని ఉప్పు నీటితో నెమ్మదిగా పుక్కిలించండి.\nమందులను డాక్టర్ రాసినట్లే వేసుకోండి.\nరక్తం ఎక్కువగా వస్తుంటే, జ్వరం ఉంటే, లేదా 3 రోజుల తర్వాత వాపు పెరుగుతుంటే క్లినిక్‌కు కాల్ చేయండి.'
      when 'CD' then e'మొదటి వారాల్లో అక్కడక్కడా పుండ్లలా నొప్పి రావడం సాధారణం. కట్టుడు పళ్లను మీరే సరిచేయవద్దు; క్లినిక్‌కు రండి, మేము సరిచేస్తాము.\nమొదట చిన్న ముక్కలుగా కోసిన మెత్తని ఆహారం తినండి.\nరాత్రి కట్టుడు పళ్లను తీసి, బ్రష్‌తో శుభ్రం చేసి, నీటిలో ఉంచండి.'
      when 'ORTH' then e'అడ్జస్ట్‌మెంట్ తర్వాత 2–3 రోజులు పళ్లు నొప్పిగా ఉండవచ్చు.\nగట్టి, అంటుకునే ఆహారం తినవద్దు.\nప్రతి భోజనం తర్వాత బ్రేసెస్ చుట్టూ జాగ్రత్తగా బ్రష్ చేయండి.\nవైర్ గుచ్చుకుంటే లేదా బ్రాకెట్ ఊడితే క్లినిక్‌కు కాల్ చేయండి.'
      when 'WHT' then e'48 గంటలు టీ, కాఫీ, కోలా, ఎర్రని సాస్‌లు, పొగాకు వద్దు.\nఒకటి రెండు రోజులు కొద్దిగా జివ్వుమనడం సహజం.'
      when 'VEN' then e'గోళ్లు, పెన్నులు, ఐస్ వంటి గట్టి వస్తువులను కొరకవద్దు.\nవెనీర్ గరుకుగా లేదా వదులుగా అనిపిస్తే క్లినిక్‌కు కాల్ చేయండి.'
    end as aftercare) t
$$;

create or replace function private.procedures_default_translations() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.translations = '{}'::jsonb then
    new.translations := private.default_translations(new.code);
  end if;
  return new;
end $$;

create trigger procedures_default_translations
  before insert on public.procedures
  for each row execute function private.procedures_default_translations();

update public.procedures set translations = private.default_translations(code)
 where translations = '{}'::jsonb and private.default_translations(code) <> '{}'::jsonb;

-- ---------------------------------------------------------------------------
-- Messages
-- ---------------------------------------------------------------------------
-- WhatsApp keeps one template name with a version per language, so the Telugu
-- rows share the English names. Telugu SMS costs more: about 70 characters a
-- part instead of 160.
create or replace function private.telugu_template(p_key text, out wa text, out sms text)
language sql immutable set search_path = '' as $$
  select t.wa, t.sms from (values
    ('appointment_confirmation',
      'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్ {{datetime}}కి బుక్ అయింది. కన్ఫర్మ్ చేయడానికి 1, సమయం మార్చడానికి 2 అని రిప్లై ఇవ్వండి.',
      'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్: {{datetime}}. కన్ఫర్మ్ చేయడానికి లేదా మార్చడానికి: {{link}}'),
    ('appointment_reminder',
      'గుర్తు చేస్తున్నాము: {{name}}, {{clinic}}లో మీ డెంటల్ అపాయింట్‌మెంట్ {{datetime}}కి ఉంది. కన్ఫర్మ్ చేయడానికి 1 అని రిప్లై ఇవ్వండి.',
      'గుర్తు చేస్తున్నాము: {{name}}, {{clinic}}లో మీ డెంటల్ అపాయింట్‌మెంట్: {{datetime}}. కన్ఫర్మ్ చేయడానికి లేదా మార్చడానికి: {{link}}'),
    ('plan_share',
      'నమస్తే {{name}}, డాక్టర్ {{dentist}} మీ చికిత్స ప్లాన్‌ను పంపారు. ఆప్షన్లు, ఖర్చులు ఇక్కడ చూడండి: {{link}}',
      'నమస్తే {{name}}, {{clinic}} నుంచి మీ చికిత్స ప్లాన్ సిద్ధంగా ఉంది: {{link}}'),
    ('post_op',
      'ఈరోజు జరిగిన చికిత్స ({{procedure}}) తర్వాత తీసుకోవాల్సిన జాగ్రత్తలు: {{link}}. ఏదైనా ఆందోళన ఉంటే {{phone}}కు కాల్ చేయండి.',
      '{{clinic}}లో జరిగిన చికిత్స ({{procedure}}) తర్వాత జాగ్రత్తలు: {{link}} ఆందోళన ఉంటే {{phone}}కు కాల్ చేయండి.'),
    ('payment_link',
      'నమస్తే {{name}}, {{clinic}}కు {{amount}} చెల్లించాలి. UPI లేదా కార్డ్‌తో ఇక్కడ సురక్షితంగా చెల్లించండి: {{link}}',
      'నమస్తే {{name}}, {{clinic}}కు {{amount}} ఇక్కడ సురక్షితంగా చెల్లించండి: {{link}}'),
    ('receipt',
      'ధన్యవాదాలు {{name}}. మీరు చెల్లించిన {{amount}} మాకు అందింది. మీ రసీదు: {{link}}',
      'ధన్యవాదాలు {{name}}. {{clinic}}కు {{amount}} అందింది. రసీదు: {{link}}'),
    ('review_request',
      'నమస్తే {{name}}, {{clinic}}లో మీ విజిట్ ఎలా జరిగింది? ఇక్కడ చెప్పండి: {{link}}',
      'నమస్తే {{name}}, {{clinic}}లో మీ విజిట్ ఎలా జరిగింది? చెప్పండి: {{link}}'),
    ('recall',
      'నమస్తే {{name}}, {{clinic}}లో మీరు మళ్ళీ చూపించుకోవాల్సిన సమయం వచ్చింది ({{reason}}). విజిట్ బుక్ చేయడానికి {{phone}}కు కాల్ చేయండి.',
      'నమస్తే {{name}}, {{clinic}}లో మళ్ళీ చూపించుకోవాల్సిన సమయం వచ్చింది ({{reason}}). బుక్ చేయడానికి {{phone}}కు కాల్ చేయండి.')
  ) as t(key, wa, sms) where t.key = p_key
$$;

-- The suggested SMS wording is English: only English rows get it by default.
create or replace function private.message_templates_default_sms() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.sms_body is null and new.language = 'en' then
    new.sms_body := private.default_sms_body(new.key);
  end if;
  return new;
end $$;

-- A new clinic's messages come with their Telugu version, switched off.
create or replace function private.message_templates_add_telugu() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.message_templates (org_id, key, wa_template_name, language, body_preview, sms_body, active)
  select new.org_id, new.key, new.wa_template_name, 'te', t.wa, t.sms, false
    from private.telugu_template(new.key) t where t.wa is not null
  on conflict (org_id, key, language) do nothing;
  return null;
end $$;

create trigger message_templates_add_telugu
  after insert on public.message_templates
  for each row when (new.language = 'en') execute function private.message_templates_add_telugu();

insert into public.message_templates (org_id, key, wa_template_name, language, body_preview, sms_body, active)
select m.org_id, m.key, m.wa_template_name, 'te', t.wa, t.sms, false
  from public.message_templates m cross join lateral private.telugu_template(m.key) t
 where m.language = 'en' and t.wa is not null
on conflict (org_id, key, language) do nothing;

-- English is the fallback for every patient, so its switch is the message's
-- switch: turning it off stops the other languages too, and another language
-- cannot be on without it.
create or replace function private.message_templates_follow_english() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.language = 'en' then
    if not new.active and old.active then
      update public.message_templates set active = false
       where org_id = new.org_id and key = new.key and language <> 'en' and active;
    end if;
  elsif new.active and not exists (
    select 1 from public.message_templates
     where org_id = new.org_id and key = new.key and language = 'en' and active) then
    raise exception 'switch on the English message first' using errcode = '22000';
  end if;
  return null;
end $$;

create trigger message_templates_follow_english
  after update of active on public.message_templates
  for each row execute function private.message_templates_follow_english();

-- A failed WhatsApp message goes by SMS when the patient's language, or
-- English, has an SMS template (as before, but not because another has one).
create or replace function private.queue_sms_fallback() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.channel = 'whatsapp' and new.status = 'failed' and old.status is distinct from 'failed'
     and new.patient_id is not null
     and new.created_at > now() - interval '12 hours'
     and private.sms_allowed(new.patient_id)
     and exists (
       select 1 from public.message_templates t join public.patients p on p.id = new.patient_id
        where t.org_id = new.org_id and t.key = new.template_key and t.active
          and t.language in ('en', p.preferred_language)
          and t.sms_template_id is not null and t.sms_body is not null) then
    insert into public.message_log
      (org_id, patient_id, template_key, channel, to_phone, status, related_type, related_id, vars, fallback_for)
    values
      (new.org_id, new.patient_id, new.template_key, 'sms', new.to_phone, 'queued', new.related_type, new.related_id,
       new.vars, new.id)
    on conflict (fallback_for) where fallback_for is not null do nothing;
  end if;
  return null;
end $$;
