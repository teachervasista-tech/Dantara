-- The booking confirmation offered "2 to reschedule", but nothing acts on a
-- reply of 2: the patient would wait for an answer that never comes. It now asks
-- them to call. The new wording needs WhatsApp approval, as appt_confirm_v2.

-- New clinics. Both functions are as before except for the confirmation.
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
    (p_org, 'appointment_confirmation', 'appt_confirm_v2', 'en',
      'Hi {{name}}, your appointment at {{clinic}} is booked for {{datetime}}. Reply 1 to confirm, or call {{phone}} to change it.'),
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

create or replace function private.telugu_template(p_key text, out wa text, out sms text)
language sql immutable set search_path = '' as $$
  select t.wa, t.sms from (values
    ('appointment_confirmation',
      'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్ {{datetime}}కి బుక్ అయింది. కన్ఫర్మ్ చేయడానికి 1 అని రిప్లై ఇవ్వండి. సమయం మార్చడానికి {{phone}}కు కాల్ చేయండి.',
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

-- Existing clinics that kept the default wording. A clinic's own wording stays.
update public.message_templates
   set wa_template_name = 'appt_confirm_v2',
       body_preview = 'Hi {{name}}, your appointment at {{clinic}} is booked for {{datetime}}. Reply 1 to confirm, or call {{phone}} to change it.'
 where key = 'appointment_confirmation' and language = 'en' and wa_template_name = 'appt_confirm_v1'
   and body_preview = 'Hi {{name}}, your appointment at {{clinic}} is booked for {{datetime}}. Reply 1 to confirm, 2 to reschedule.';

update public.message_templates
   set wa_template_name = 'appt_confirm_v2',
       body_preview = 'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్ {{datetime}}కి బుక్ అయింది. కన్ఫర్మ్ చేయడానికి 1 అని రిప్లై ఇవ్వండి. సమయం మార్చడానికి {{phone}}కు కాల్ చేయండి.'
 where key = 'appointment_confirmation' and language = 'te' and wa_template_name = 'appt_confirm_v1'
   and body_preview = 'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్ {{datetime}}కి బుక్ అయింది. కన్ఫర్మ్ చేయడానికి 1, సమయం మార్చడానికి 2 అని రిప్లై ఇవ్వండి.';
