-- Patient documents page (/p/<token> with purpose 'documents'): after-care
-- instructions per procedure, shown to patients after a completed visit along
-- with their prescriptions and bills. The patient-link edge function reads
-- these with the service role once the one-time code is verified.

alter table public.procedures
  add column aftercare text check (aftercare is null or length(aftercare) <= 4000);

comment on column public.procedures.aftercare is
  'Plain-text care instructions shown to the patient after this procedure. One instruction per line.';

-- General advice for the default catalogue. Clinics edit it in Settings; the
-- dentist's own advice to the patient always comes first.
create or replace function private.default_aftercare(p_code text) returns text
language sql immutable set search_path = '' as $$
  select case upper(p_code)
    when 'EXT' then e'Keep biting on the gauze for 30–45 minutes, then remove it gently.\nDo not spit, rinse or use a straw for 24 hours.\nEat soft, cool food today and chew on the other side.\nFrom tomorrow, rinse gently with warm salt water after meals.\nDo not smoke for at least 48 hours.\nSome oozing is normal. Call the clinic if bleeding is heavy, or if pain or swelling gets worse after 3 days.'
    when 'SEXT' then e'Keep biting on the gauze for 45 minutes, then remove it gently.\nHold an ice pack on the cheek for 10 minutes at a time today.\nDo not spit, rinse or use a straw for 24 hours.\nEat soft, cool food and chew on the other side.\nFrom tomorrow, rinse gently with warm salt water after meals.\nDo not smoke for at least 48 hours.\nTake medicines exactly as prescribed.\nCall the clinic if bleeding is heavy, if you have fever, or if swelling gets worse after 3 days.'
    when 'RCT' then e'Do not eat until the numbness wears off.\nAvoid chewing hard food on this tooth until the crown or final filling is done.\nMild soreness for a few days is normal.\nTake medicines exactly as prescribed.\nCall the clinic if the temporary filling falls out, or if you have swelling or severe pain.'
    when 'PULP' then e'Do not let your child eat until the numbness wears off, and watch that they do not bite their lip or cheek.\nSoft food for the rest of the day.\nMild soreness is normal.\nCall the clinic if there is swelling or fever.'
    when 'GIC' then e'Do not eat until the numbness wears off.\nAvoid hard and sticky food on this tooth for 24 hours.\nSome sensitivity to cold is normal for a few days.\nCall the clinic if the bite feels high after the numbness wears off.'
    when 'CMP' then e'You can eat once the numbness wears off.\nSome sensitivity to cold is normal for a few days.\nCall the clinic if the bite feels high after the numbness wears off.'
    when 'PFS' then e'You can eat and drink normally.\nAvoid chewing ice or very hard food on sealed teeth.\nWe will check the sealants at your next visit.'
    when 'SCL' then e'Gums may feel tender or bleed a little for a day or two.\nTeeth may feel sensitive to cold for a few days.\nBrush twice a day with a soft brush and clean between your teeth daily.'
    when 'CRP' then e'Gums may feel sore for a few days.\nRinse gently with warm salt water after meals.\nBrush gently twice a day with a soft brush and clean between your teeth daily.\nCall the clinic if swelling or bleeding gets worse.'
    when 'FLU' then e'Do not eat, drink or rinse for 30 minutes.\nBrush as usual from tonight.'
    when 'PFM' then e'If you have a temporary crown, avoid sticky and hard food on it and slide floss out sideways.\nOnce the final crown is fitted, wait 1 hour before eating.\nCall the clinic if the crown feels high or comes loose.'
    when 'ZRC' then e'If you have a temporary crown, avoid sticky and hard food on it and slide floss out sideways.\nOnce the final crown is fitted, wait 1 hour before eating.\nCall the clinic if the crown feels high or comes loose.'
    when 'IMP' then e'Hold an ice pack on the cheek for 10 minutes at a time today.\nEat soft food and chew on the other side.\nDo not smoke: it can stop the implant from healing.\nRinse gently with warm salt water from tomorrow.\nTake medicines exactly as prescribed.\nCall the clinic if bleeding is heavy, if you have fever, or if swelling gets worse after 3 days.'
    when 'CD' then e'Sore spots are common in the first weeks. Do not adjust the denture yourself; come in and we will ease it.\nStart with soft food cut into small pieces.\nTake the denture out at night, clean it with a brush and keep it in water.'
    when 'ORTH' then e'Teeth may ache for 2–3 days after an adjustment.\nAvoid hard and sticky food.\nBrush carefully around the braces after every meal.\nCall the clinic if a wire is poking or a bracket comes loose.'
    when 'WHT' then e'For 48 hours avoid tea, coffee, cola, red sauces and tobacco.\nSome sensitivity is normal for a day or two.'
    when 'VEN' then e'Avoid biting hard objects such as nails, pens or ice.\nCall the clinic if a veneer feels rough or loose.'
    else null
  end
$$;

create or replace function private.procedures_default_aftercare() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.aftercare is null then
    new.aftercare := private.default_aftercare(new.code);
  end if;
  return new;
end $$;

create trigger procedures_default_aftercare
  before insert on public.procedures
  for each row execute function private.procedures_default_aftercare();

update public.procedures set aftercare = private.default_aftercare(code) where aftercare is null;
