-- The SMS confirmation and reminder carried a link to the patient website, so
-- they could not be sent without one. They now ask the patient to call, in
-- English and Telugu. (SMS cannot take a reply of 1 here, so they do not offer it.)

-- New clinics. As before except for those two messages.
create or replace function private.default_sms_body(p_key text) returns text
language sql immutable set search_path = '' as $$
  select case p_key
    when 'appointment_confirmation' then 'Hi {{name}}, your appointment at {{clinic}} is on {{datetime}}. To change or cancel, call {{phone}}.'
    when 'appointment_reminder' then 'Reminder: {{name}}, your dental appointment at {{clinic}} is on {{datetime}}. To change or cancel, call {{phone}}.'
    when 'plan_share' then 'Hi {{name}}, your treatment plan from {{clinic}} is ready: {{link}}'
    when 'post_op' then 'Care instructions after your {{procedure}} at {{clinic}}: {{link}} Call {{phone}} if you have concerns.'
    when 'payment_link' then 'Hi {{name}}, pay {{amount}} to {{clinic}} securely: {{link}}'
    when 'receipt' then 'Thank you {{name}}. {{clinic}} received {{amount}}. Receipt: {{link}}'
    when 'review_request' then 'Hi {{name}}, how was your visit to {{clinic}}? Tell us: {{link}}'
    when 'recall' then 'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Call {{phone}} to book a visit.'
  end
$$;

create or replace function private.telugu_template(p_key text, out wa text, out sms text)
language sql immutable set search_path = '' as $$
  select t.wa, t.sms from (values
    ('appointment_confirmation',
      'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్ {{datetime}}కి బుక్ అయింది. కన్ఫర్మ్ చేయడానికి 1 అని రిప్లై ఇవ్వండి. సమయం మార్చడానికి {{phone}}కు కాల్ చేయండి.',
      'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్: {{datetime}}. సమయం మార్చడానికి లేదా రద్దు చేయడానికి {{phone}}కు కాల్ చేయండి.'),
    ('appointment_reminder',
      'గుర్తు చేస్తున్నాము: {{name}}, {{clinic}}లో మీ డెంటల్ అపాయింట్‌మెంట్ {{datetime}}కి ఉంది. కన్ఫర్మ్ చేయడానికి 1 అని రిప్లై ఇవ్వండి.',
      'గుర్తు చేస్తున్నాము: {{name}}, {{clinic}}లో మీ డెంటల్ అపాయింట్‌మెంట్: {{datetime}}. సమయం మార్చడానికి లేదా రద్దు చేయడానికి {{phone}}కు కాల్ చేయండి.'),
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

-- Existing clinics that kept the default wording. A clinic's own wording stays,
-- and so does one with an SMS template id: it must match what is registered on DLT.
update public.message_templates
   set sms_body = 'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్: {{datetime}}. సమయం మార్చడానికి లేదా రద్దు చేయడానికి {{phone}}కు కాల్ చేయండి.'
 where key = 'appointment_confirmation' and language = 'te' and sms_template_id is null
   and sms_body = 'నమస్తే {{name}}, {{clinic}}లో మీ అపాయింట్‌మెంట్: {{datetime}}. కన్ఫర్మ్ చేయడానికి లేదా మార్చడానికి: {{link}}';

update public.message_templates
   set sms_body = 'గుర్తు చేస్తున్నాము: {{name}}, {{clinic}}లో మీ డెంటల్ అపాయింట్‌మెంట్: {{datetime}}. సమయం మార్చడానికి లేదా రద్దు చేయడానికి {{phone}}కు కాల్ చేయండి.'
 where key = 'appointment_reminder' and language = 'te' and sms_template_id is null
   and sms_body = 'గుర్తు చేస్తున్నాము: {{name}}, {{clinic}}లో మీ డెంటల్ అపాయింట్‌మెంట్: {{datetime}}. కన్ఫర్మ్ చేయడానికి లేదా మార్చడానికి: {{link}}';

update public.message_templates
   set sms_body = 'Hi {{name}}, your appointment at {{clinic}} is on {{datetime}}. To change or cancel, call {{phone}}.'
 where key = 'appointment_confirmation' and language = 'en' and sms_template_id is null
   and sms_body = 'Hi {{name}}, your appointment at {{clinic}} is on {{datetime}}. Confirm or change: {{link}}';

update public.message_templates
   set sms_body = 'Reminder: {{name}}, your dental appointment at {{clinic}} is on {{datetime}}. To change or cancel, call {{phone}}.'
 where key = 'appointment_reminder' and language = 'en' and sms_template_id is null
   and sms_body = 'Reminder: {{name}}, your dental appointment at {{clinic}} is on {{datetime}}. Confirm or change: {{link}}';
