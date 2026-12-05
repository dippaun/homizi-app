-- Owners, PG owners and brokers finish sign-up with only the questions
-- get_registration_plan asks. KYC, OTP-verified mobile, documents and
-- accurate-matching are not required to submit. The verify step is left
-- out of the plan so it cannot block finishing.
--
-- A listing goes live only after an ID document and an ownership document
-- are uploaded (stored, no external KYC or OTP). Four trial accounts may
-- publish without those uploads:
--   qa+harish@homizi.in, qa+chandresh@homizi.in,
--   qa+deep@homizi.in, qa+vedu@homizi.in

create table if not exists public.trial_accounts (
  email   text primary key,
  user_id uuid unique,
  note    text
);

insert into public.trial_accounts (email, note) values
  ('qa+harish@homizi.in', 'trial, skip listing ID and ownership upload'),
  ('qa+chandresh@homizi.in', 'trial, skip listing ID and ownership upload'),
  ('qa+deep@homizi.in', 'trial, skip listing ID and ownership upload'),
  ('qa+vedu@homizi.in', 'trial, skip listing ID and ownership upload')
on conflict (email) do nothing;

alter table public.trial_accounts enable row level security;

revoke all on table public.trial_accounts from public, anon, authenticated;

create or replace function public.is_trial_account(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
      from public.trial_accounts t
      left join auth.users u on u.id = p_user_id
     where p_user_id is not null
       and (
         t.user_id = p_user_id
         or (u.email is not null and lower(u.email) = lower(t.email))
       )
  );
$$;

revoke all on function public.is_trial_account(uuid) from public, anon, authenticated;
grant execute on function public.is_trial_account(uuid) to authenticated;

alter table public.identity_checks
  add column if not exists id_document_path text;

create or replace function public.get_registration_plan(
  p_role public.registration_role,
  p_after_post boolean
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  s      public.registration_steps;
  f      public.registration_fields;
  steps  jsonb := '[]';
  fields jsonb;
  req    boolean;
  st     jsonb;
  done   boolean;
  nxt    jsonb;
  total  int := 0;
  ok     int := 0;
begin
  for s in
    select rs.* from public.registration_steps rs
     where p_role = any (rs.asked_for)
       and (p_after_post or rs.step_key <> 'owner_match')
       and rs.step_key <> 'verify'
     order by rs.sort_order
  loop
    fields := '[]';
    done := true;
    for f in select * from public.registration_fields
              where step_key = s.step_key and p_role = any (asked_for)
              order by sort_order, field_key loop
      continue when not public.registration_condition(f.show_if);
      req := p_role = any (f.required_for) and public.registration_condition(f.required_if);
      st  := public.registration_field_state(f.field_key);
      total := total + 1;
      if st ->> 'state' = 'answered' then ok := ok + 1; end if;
      if req and st ->> 'state' <> 'answered' then done := false; end if;
      if nxt is null and f.input_type not in ('consent','kyc','photo','phone','email')
         and (st ->> 'state' = 'prefilled' or (req and st ->> 'state' = 'empty')) then
        nxt := jsonb_build_object('step', s.step_key, 'key', f.field_key);
      end if;
      fields := fields || jsonb_build_object(
        'key', f.field_key, 'label', f.label, 'help', f.help_text,
        'input', f.input_type, 'options', f.options, 'validation', f.validation,
        'required', req, 'value', st -> 'value', 'state', st ->> 'state',
        'default', st -> 'default', 'default_source', st ->> 'default_source');
    end loop;
    continue when jsonb_array_length(fields) = 0;
    steps := steps || jsonb_build_object(
      'step', s.step_key, 'title', s.title, 'subtitle', s.subtitle,
      'shared', s.is_shared, 'complete', done, 'fields', fields);
  end loop;

  return jsonb_build_object(
    'role', p_role,
    'status', (select status from public.account_roles where user_id = auth.uid() and role = p_role),
    'next', nxt,
    'progress', jsonb_build_object('answered', ok, 'total', total),
    'steps', steps,
    'documents', '[]'::jsonb);
end;
$$;

create or replace function public.submit_role_registration(p_role public.registration_role)
returns jsonb
language plpgsql
set search_path to 'public', 'pg_temp'
as $$
declare
  uid     uuid := auth.uid();
  missing text[] := '{}';
  f       public.registration_fields;
  new_status public.role_registration_status;
begin
  if uid is null then raise exception 'not signed in'; end if;
  perform set_config('homizi.allow_role_status', 'on', true);
  if not exists (select 1 from public.account_roles where user_id = uid and role = p_role) then
    raise exception 'role not started';
  end if;

  for f in select * from public.registration_fields
            where p_role = any (asked_for) and p_role = any (required_for) loop
    if f.step_key in ('verify', 'owner_match')
       or f.field_key in (
         'kyc', 'consent_kyc', 'selfie', 'mobile_verified',
         'owner_accurate_matching', 'owner_looking_for',
         'owner_smoker_allowed', 'owner_drinker_allowed',
         'owner_late_coming_allowed'
       ) then
      continue;
    end if;
    if public.registration_condition(f.show_if)
       and public.registration_condition(f.required_if)
       and public.registration_value(f.field_key) is null then
      missing := missing || f.field_key;
    end if;
  end loop;

  if cardinality(missing) > 0 then
    return jsonb_build_object('ok', false, 'missing', to_jsonb(missing));
  end if;

  new_status := 'active';

  update public.account_roles
     set status = new_status,
         submitted_at = now(),
         activated_at = now(),
         current_step = 'done'
   where user_id = uid and role = p_role;

  return jsonb_build_object('ok', true, 'status', new_status);
end;
$$;

create or replace function public.listing_verification_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  trial boolean := false;
  has_id boolean := false;
  has_own boolean := false;
begin
  if uid is null then
    return jsonb_build_object(
      'ok', false, 'trial', false, 'has_id', false,
      'has_ownership', false, 'ready', false);
  end if;
  trial := public.is_trial_account(uid);
  has_id := exists (
    select 1 from public.identity_checks
     where user_id = uid and coalesce(id_document_path, '') <> ''
  );
  has_own := exists (
    select 1 from public.role_documents
     where user_id = uid
       and doc_type in (
         'ownership_proof',
         'lease_agreement',
         'owner_authorization_letter',
         'power_of_attorney'
       )
       and status in ('uploaded', 'under_review', 'verified')
       and coalesce(storage_path, '') <> ''
  );
  return jsonb_build_object(
    'ok', true,
    'trial', trial,
    'has_id', has_id,
    'has_ownership', has_own,
    'ready', trial or (has_id and has_own));
end;
$$;

revoke all on function public.listing_verification_state() from public, anon;
grant execute on function public.listing_verification_state() to authenticated;

create or replace function public.save_listing_verification_docs(
  p_id_path text,
  p_ownership_path text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  id_path text := nullif(btrim(coalesce(p_id_path, '')), '');
  own_path text := nullif(btrim(coalesce(p_ownership_path, '')), '');
  v_role public.registration_role;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if id_path is not null and id_path not like (uid::text || '/%') then
    raise exception 'ID document path is not yours' using errcode = '42501';
  end if;
  if own_path is not null and own_path not like (uid::text || '/%') then
    raise exception 'Ownership document path is not yours' using errcode = '42501';
  end if;

  if id_path is not null then
    insert into public.identity_checks (user_id, id_document_path)
    values (uid, id_path)
    on conflict (user_id) do update
      set id_document_path = excluded.id_document_path,
          updated_at = now();
  end if;

  if own_path is not null then
    select role into v_role
      from public.account_roles
     where user_id = uid
       and role in ('owner', 'pg_owner', 'broker')
     order by case role when 'owner' then 1 when 'pg_owner' then 2 else 3 end
     limit 1;
    if v_role is null then
      v_role := 'owner';
      perform public.start_role_registration(v_role);
    end if;

    if exists (
      select 1 from public.role_documents
       where user_id = uid and doc_type = 'ownership_proof'
    ) then
      update public.role_documents
         set storage_path = own_path,
             status = 'uploaded',
             updated_at = now()
       where user_id = uid
         and doc_type = 'ownership_proof'
         and updated_at = (
           select max(updated_at) from public.role_documents
            where user_id = uid and doc_type = 'ownership_proof'
         );
    else
      insert into public.role_documents (
        user_id, role, doc_type, storage_path, status
      ) values (
        uid, v_role, 'ownership_proof', own_path, 'uploaded'
      );
    end if;
  end if;

  return public.listing_verification_state();
end;
$$;

revoke all on function public.save_listing_verification_docs(text, text) from public, anon;
grant execute on function public.save_listing_verification_docs(text, text) to authenticated;

create or replace function public.listing_publish_issue(
  p_title text,
  p_locality text,
  p_city text,
  p_rent_inr integer,
  p_property_id uuid
)
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_usable integer;
  v_primary public.photo_type;
  v_out_of_order integer;
  v_host uuid;
begin
  if char_length(btrim(coalesce(p_title, ''))) < 3
     or char_length(btrim(coalesce(p_locality, ''))) < 1
     or char_length(btrim(coalesce(p_city, ''))) < 1
     or coalesce(p_rent_inr, 0) <= 0 then
    return 'incomplete';
  end if;

  select count(*)::integer into v_usable
  from public.property_photos
  where property_id = p_property_id
    and moderation_status <> 'rejected';
  if coalesce(v_usable, 0) < 3 then
    return 'photos';
  end if;

  select photo_type into v_primary
  from public.property_photos
  where property_id = p_property_id
    and sort_order = 0
    and moderation_status <> 'rejected';
  if v_primary is null
     or v_primary not in ('living', 'bedroom', 'kitchen', 'bathroom') then
    return 'photo_order';
  end if;

  select count(*)::integer into v_out_of_order
  from public.property_photos earlier
  join public.property_photos later
    on later.property_id = earlier.property_id
   and later.sort_order > earlier.sort_order
  where earlier.property_id = p_property_id
    and earlier.moderation_status <> 'rejected'
    and later.moderation_status <> 'rejected'
    and earlier.photo_type in ('exterior', 'other')
    and later.photo_type in ('living', 'bedroom', 'kitchen', 'bathroom');
  if coalesce(v_out_of_order, 0) > 0 then
    return 'photo_order';
  end if;

  select host_user_id into v_host
    from public.properties
   where id = p_property_id;
  if v_host is not null and not public.is_trial_account(v_host) then
    if not exists (
      select 1 from public.identity_checks
       where user_id = v_host and coalesce(id_document_path, '') <> ''
    ) then
      return 'id_document';
    end if;
    if not exists (
      select 1 from public.role_documents
       where user_id = v_host
         and doc_type in (
           'ownership_proof',
           'lease_agreement',
           'owner_authorization_letter',
           'power_of_attorney'
         )
         and status in ('uploaded', 'under_review', 'verified')
         and coalesce(storage_path, '') <> ''
    ) then
      return 'ownership_document';
    end if;
  end if;

  return null;
end;
$$;
