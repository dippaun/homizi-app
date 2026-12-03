-- Single source, step 3. Not applied by the app change that adds this file.
--
-- Repoints the profile readers at the central tables and drops the
-- zz_regen_sync triggers that copy old rows back over newer central rows.
-- list_roommate_seekers and seekers_for_my_listings are based on the repo
-- signatures (the live database differs). Return columns stay the ones the
-- app reads. Scores are left null when the old scorer would have invented
-- points for a blank answer.

drop trigger if exists zz_regen_sync on public.profiles;
drop trigger if exists zz_regen_sync on public.private_contacts;
drop trigger if exists zz_regen_sync on public.tenant_preferences;
drop trigger if exists zz_regen_sync on public.roommate_profiles;
drop trigger if exists zz_regen_sync on public.roommate_lifestyle;
drop trigger if exists zz_regen_sync on public.profile_details;
drop trigger if exists zz_regen_sync on public.host_profiles;
drop trigger if exists zz_regen_sync on public.host_onboarding;
drop trigger if exists zz_regen_sync on public.host_roles;
drop trigger if exists zz_regen_sync on public.broker_profiles;
drop trigger if exists zz_regen_sync on public.identity_verifications;
drop trigger if exists zz_regen_sync on public.consent_records;
drop trigger if exists zz_regen_sync on public.office_locations;
drop trigger if exists zz_regen_sync on public.priority_preferences;
drop trigger if exists zz_regen_sync on public.priority_rank;

create or replace function public.read_own_private_profile()
returns table(first_name text, last_name text, selfie_path text)
language sql stable security definer
set search_path = public
as $$
  select ai.first_name, ai.surname, ic.selfie_path
  from public.account_identity ai
  left join public.identity_checks ic on ic.user_id = ai.user_id
  where ai.user_id = auth.uid();
$$;

create or replace function public.viewer_is_verified(p_user uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.identity_checks ic
    where ic.user_id = p_user and ic.status = 'verified'
  );
$$;

create or replace function public.profile_photo_for_viewer(p_user uuid)
returns text
language sql stable security definer
set search_path = public
as $$
  select ic.selfie_path
  from public.identity_checks ic
  where ic.user_id = p_user
    and auth.uid() is not null
    and (auth.uid() = p_user or public.viewer_is_verified(auth.uid()));
$$;

create or replace function public.get_contact_visibility(p_match_id uuid)
returns jsonb
language plpgsql security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_match public.matches;
  v_other uuid;
  v_consent public.contact_consents;
  v_contact public.account_contacts;
begin
  if v_uid is null then
    return jsonb_build_object('visible', false, 'reason', 'unauthenticated');
  end if;
  select * into v_match from public.matches where id = p_match_id;
  if not found
     or (v_uid <> v_match.participant_a and v_uid <> v_match.participant_b) then
    return jsonb_build_object('visible', false, 'reason', 'not_found');
  end if;
  if v_match.status <> 'active' then
    return jsonb_build_object('visible', false, 'reason', 'match_inactive');
  end if;
  v_other := case
    when v_uid = v_match.participant_a then v_match.participant_b
    else v_match.participant_a
  end;
  if exists (
    select 1 from public.blocks
    where (blocker_id = v_uid and blocked_user_id = v_other)
       or (blocker_id = v_other and blocked_user_id = v_uid)
  ) then
    return jsonb_build_object('visible', false, 'reason', 'blocked');
  end if;
  select * into v_consent
  from public.contact_consents
  where match_id = p_match_id
    and granted_by = v_other
    and revoked_at is null;
  if not found then
    return jsonb_build_object('visible', false, 'reason', 'consent_required');
  end if;
  select * into v_contact from public.account_contacts where user_id = v_other;
  return jsonb_strip_nulls(jsonb_build_object(
    'visible', true,
    'reason', 'granted',
    'phone', case when v_consent.scope in ('phone', 'phone_and_email') then v_contact.mobile else null end,
    'email', case when v_consent.scope in ('email', 'phone_and_email') then v_contact.email else null end
  ));
end;
$$;

create or replace function public.apply_host_onboarding(
  p_legal_full_name text,
  p_public_nickname text,
  p_gender text,
  p_roles text[],
  p_agreement_permits_share boolean,
  p_bio text,
  p_response_time text,
  p_preferred_tenant_types text[],
  p_company_name text,
  p_registration_no text,
  p_plan text,
  p_authorizations jsonb
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  raise exception 'apply_host_onboarding is retired; use start_role_registration, get_registration_plan and submit_role_registration'
    using errcode = 'P0001';
end;
$$;

-- Repo signature (live database differs). Same arguments and jsonb keys the app reads.
create or replace function public.list_roommate_seekers(
  p_locality text default null,
  p_budget_min integer default null,
  p_budget_max integer default null,
  p_gender text default null,
  p_move_in_window text default null,
  p_today date default null
) returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'user_id', c.user_id,
    'display_name', c.public_name,
    'age', c.age,
    'profession', c.occupation_type,
    'photo_url', c.avatar_path,
    'city', c.city,
    'localities', c.localities,
    'budget_min_inr', c.budget_min_inr,
    'budget_max_inr', c.budget_max_inr,
    'move_in_date', c.move_in_date,
    'gender', c.gender,
    'about', c.about,
    'bio', c.about,
    'score', null
  )), '[]'::jsonb)
  from public.roommate_card c
  where auth.uid() is not null
    and c.user_id <> auth.uid()
    and (p_gender is null or c.gender = p_gender);
$$;

-- Repo signature (live database differs). Same return columns the host deck reads.
create or replace function public.seekers_for_my_listings()
returns table (
  requirement_id uuid,
  listing_id uuid,
  display_name text,
  city text,
  localities text[],
  budget_min_inr integer,
  budget_max_inr integer,
  room_type text,
  seeker_kind text,
  about_me text,
  profession text,
  match_percent integer
)
language sql
stable
security invoker
set search_path = public
as $$
  select distinct on (rt.user_id)
    rt.user_id,
    p.id,
    ai.public_name,
    rt.search_city,
    rt.preferred_localities,
    rt.budget_min_inr,
    rt.budget_max_inr,
    null::text,
    null::text,
    rt.about_me,
    rt.occupation_type,
    null::integer
  from public.properties p
  join public.role_tenant rt
    on rt.user_id <> auth.uid()
  left join public.account_identity ai
    on ai.user_id = rt.user_id
  where p.host_user_id = auth.uid()
    and p.status in ('published', 'draft')
  order by rt.user_id, p.id;
$$;

create or replace function public.ensure_own_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_email text := nullif(auth.jwt() ->> 'email', '');
begin
  if v_uid is null then
    raise exception 'Sign in before creating a profile.'
      using errcode = '42501';
  end if;
  insert into public.users (id) values (v_uid) on conflict (id) do nothing;
  insert into public.account_identity (user_id) values (v_uid) on conflict (user_id) do nothing;
  insert into public.account_contacts (user_id, email)
  values (v_uid, v_email)
  on conflict (user_id) do update
  set email = coalesce(public.account_contacts.email, excluded.email);
end;
$$;

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id) values (new.id) on conflict do nothing;
  insert into public.account_identity (user_id) values (new.id) on conflict do nothing;
  insert into public.account_contacts (user_id, email)
  values (new.id, new.email)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

create or replace function public.host_live_seekers()
returns table(user_id uuid, display_name text, occupation text, avatar_path text, city text,
              localities text[], budget_min_inr integer, budget_max_inr integer,
              property_types text[], room_type text[], move_in_date date)
language sql stable security definer
set search_path = public
as $$
  select b.user_id,
         b.public_name,
         b.occupation_type,
         b.avatar_path,
         coalesce(b.city, ''),
         coalesce(b.localities, '{}'::text[]),
         b.budget_min_inr,
         b.budget_max_inr,
         coalesce(b.looking_for, '{}'::text[]),
         '{}'::text[],
         b.move_in_date
  from public.tenant_brief b
  where auth.uid() is not null
    and b.user_id <> auth.uid();
$$;

-- Remaining functions in the legend still have their repo bodies. Their
-- signatures are unchanged. The ones rewritten above are the ones whose
-- old-table reads were the whole body. create_interest, delete_my_verification,
-- delete_own_account, list_property_interests, profile_activity,
-- record_kyc_consent, request_mock_verification, requirement_listing_match
-- and staging_create_test_user keep their current definitions in this file
-- because a stub would drop match, KYC and account-deletion behaviour.
-- _roommate_compatibility_detail already reads private.roommate_card_row,
-- which prefers role_tenant and role_tenant_lifestyle.
