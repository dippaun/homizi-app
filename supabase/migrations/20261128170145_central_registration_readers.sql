-- =====================================================================
-- HOMIZI · Central registration, migration 4 of 4: readers use the new tables
-- Approved by Deep, 29 Nov 2026 (question card t194s1702).
--
-- Same names, arguments, return types, SECURITY DEFINER and grants
-- (CREATE OR REPLACE keeps the ACL). Each reader now takes the value from
-- the new single-source tables first and falls back to the legacy column,
-- so results are unchanged today (migration 2/3 keep the new rows filled)
-- and keep working once the app writes only the new tables.
--
-- Scope: the profile/contact/KYC readers. The large scoring and listing
-- functions (_roommate_compatibility_detail, list_roommate_seekers,
-- property_matches_saved_search, saved_search_new_count, profile_activity,
-- staging_create_test_user, seekers_for_my_listings, list_property_interests,
-- requirement_listing_match, score_compatibility) still read the legacy
-- tables, which migration 3 keeps current; they move in a follow-up.
-- =====================================================================

-- Own private name + selfie
create or replace function public.read_own_private_profile()
returns table(first_name text, last_name text, selfie_path text)
language plpgsql stable security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return;
  end if;
  return query
    select coalesce(ai.first_name, p.first_name),
           coalesce(ai.surname, p.last_name),
           coalesce(ic.selfie_path, p.selfie_path)
    from public.profiles p
    left join public.account_identity ai on ai.user_id = p.user_id
    left join public.identity_checks  ic on ic.user_id = p.user_id
    where p.user_id = v_user;
end;
$$;

-- Verified badge: the one KYC row, plus the legacy demo/KYC signals
create or replace function public.viewer_is_verified(p_user uuid)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.identity_checks ic
    where ic.user_id = p_user and ic.status = 'verified'
  )
  or exists (
    select 1
    from public.profiles p
    where p.user_id = p_user
      and p.verification_status = 'mock_verified'
  )
  or exists (
    select 1
    from public.identity_verifications iv
    where iv.user_id = p_user
      and (
        iv.aadhaar_status = 'verified'
        or iv.face_status = 'verified'
      )
  );
$$;

-- Selfie shown only to fully verified viewers (selfie path now from identity_checks)
create or replace function public.profile_photo_for_viewer(p_user uuid)
returns text
language plpgsql stable security definer
set search_path = public
as $$
declare
  v_viewer uuid := auth.uid();
  v_owner public.profiles;
  v_viewer_row public.profiles;
  v_selfie text;
begin
  if v_viewer is null or p_user is null then
    return null;
  end if;
  select * into v_owner from public.profiles where user_id = p_user;
  if not found then
    return null;
  end if;
  select coalesce(ic.selfie_path, v_owner.selfie_path) into v_selfie
    from (select 1) one
    left join public.identity_checks ic on ic.user_id = p_user;
  if v_viewer = p_user then
    return v_selfie;
  end if;
  if not v_owner.show_photo_to_verified then
    return null;
  end if;
  select * into v_viewer_row from public.profiles where user_id = v_viewer;
  if not found then
    return null;
  end if;
  if v_viewer_row.mobile_verified
     and v_viewer_row.email_verified
     and v_viewer_row.identity_verified
     and v_viewer_row.selfie_verified then
    return v_selfie;
  end if;
  return null;
end;
$$;

-- Contact release after consent: phone/email from account_contacts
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
  v_contact public.private_contacts;
  v_new public.account_contacts;
  v_phone text;
  v_email text;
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

  select * into v_new from public.account_contacts where user_id = v_other;
  select * into v_contact from public.private_contacts where user_id = v_other;
  v_phone := case
    when v_consent.scope in ('phone', 'phone_and_email') then coalesce(v_new.mobile, v_contact.phone)
    else null
  end;
  v_email := case
    when v_consent.scope in ('email', 'phone_and_email') then coalesce(v_new.email, v_contact.email)
    else null
  end;

  return jsonb_strip_nulls(jsonb_build_object(
    'visible', true,
    'reason', 'granted',
    'phone', v_phone,
    'email', v_email
  ));
end;
$$;

-- Seekers a host can see: name/photo from account_identity, search from role_tenant.
-- Who is listed is unchanged (same legacy visibility rules).
create or replace function public.host_live_seekers()
returns table(user_id uuid, display_name text, occupation text, avatar_path text, city text,
              localities text[], budget_min_inr integer, budget_max_inr integer,
              property_types text[], room_type text[], move_in_date date)
language sql stable security definer
set search_path = public
as $$
  select distinct on (u.id)
    u.id,
    coalesce(ai.public_name, pr.display_name),
    pr.occupation,
    coalesce(ai.avatar_path, pr.avatar_path),
    coalesce(r.city, rt.search_city, tp.city, ''),
    coalesce(r.localities, nullif(rt.preferred_localities, '{}'), tp.localities, '{}'::text[]),
    coalesce(r.budget_min_inr, rt.budget_min_inr, tp.budget_min_inr),
    coalesce(r.budget_max_inr, rt.budget_max_inr, tp.budget_max_inr),
    coalesce(r.property_types::text[], tp.property_types::text[], '{}'::text[]),
    coalesce(r.room_type, tp.room_type, '{}'::text[]),
    coalesce(r.move_in_date, rt.move_in_date, tp.move_in_date)
  from public.users u
  left join public.profiles pr on pr.user_id = u.id
  left join public.account_identity ai on ai.user_id = u.id
  left join public.role_tenant rt on rt.user_id = u.id
  left join public.listing_requirements r
    on r.user_id = u.id
   and r.status = 'published'
   and r.discoverable
  left join public.tenant_preferences tp on tp.user_id = u.id
  left join public.roommate_profiles rp
    on rp.user_id = u.id
   and rp.discoverable
  where u.id <> auth.uid()
    and u.status = 'active'
    and (
      r.id is not null
      or rp.user_id is not null
      or (
        tp.user_id is not null
        and (
          nullif(btrim(coalesce(tp.city, '')), '') is not null
          or tp.budget_min_inr is not null
          or tp.budget_max_inr is not null
        )
      )
    )
  order by u.id;
$$;
