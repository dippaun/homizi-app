-- =====================================================================
-- HOMIZI · Central registration, migration 2 of 4: copy existing data
-- Approved by Deep, 29 Nov 2026 (question card t194s1702).
--
-- The sync below reads legal-name columns on profiles. A fresh replay
-- reaches this file before 20261203120200_apply_profile_verification.sql,
-- which is the migration that adds them. Add the same columns here so the
-- backfill can run. The later file uses "if not exists" and then adds the
-- check constraints.
alter table public.profiles
  add column if not exists first_name text,
  add column if not exists last_name text,
  add column if not exists nickname text,
  add column if not exists age smallint,
  add column if not exists gender text,
  add column if not exists company_name text,
  add column if not exists mobile_verified boolean not null default false,
  add column if not exists email_verified boolean not null default false,
  add column if not exists identity_verified boolean not null default false,
  add column if not exists selfie_verified boolean not null default false,
  add column if not exists show_photo_to_verified boolean not null default false,
  add column if not exists selfie_path text;

-- One idempotent function, private.regen_sync_user(uid), derives every
-- new row (account_identity, account_contacts, identity_checks,
-- account_roles, role_tenant, role_tenant_lifestyle, role_owner,
-- role_broker, account_offices, match_preferences, account_consents)
-- from the legacy tables. Migration 3 calls the same function from
-- triggers, so old and new stay in step while both are in use.
--
-- Rules
--   * Nothing in the legacy tables is changed or deleted.
--   * Legacy values that break the new CHECK constraints are mapped
--     (e.g. 'never' -> 'no', 'night' -> 'night_owl') or left null.
--   * Upserts keep an existing non-null value in the new tables when the
--     legacy value is null, so answers given in the new wizard survive.
--   * Existing members with a display name get their roles as 'active'
--     (they already use the app); empty shells start 'in_progress'.
--     KYC status only ever moves up.
-- =====================================================================

create or replace function private.regen_norm(v text)
returns text language sql immutable set search_path = pg_catalog, pg_temp as $$
  select nullif(lower(regexp_replace(btrim(coalesce(v, '')), '[[:space:]-]+', '_', 'g')), '')
$$;

create or replace function private.regen_pick(v text, allowed text[])
returns text language sql immutable set search_path = pg_catalog, pg_temp as $$
  select case when v = any (allowed) then v end
$$;

-- keep order, drop duplicates and anything not allowed
create or replace function private.regen_pick_arr(v text[], allowed text[])
returns text[] language sql immutable set search_path = pg_catalog, pg_temp as $$
  select coalesce(array(
    select x from (select x, min(o) o from unnest(v) with ordinality u(x, o)
                    where x = any (allowed) group by x) s order by o), '{}')
$$;

create or replace function private.regen_first_n(v text[], n int)
returns text[] language sql immutable set search_path = pg_catalog, pg_temp as $$
  select coalesce(array(
    select x from (select btrim(x) x, min(o) o from unnest(v) with ordinality u(x, o)
                    where nullif(btrim(x), '') is not null group by btrim(x)) s
     order by o limit n), '{}')
$$;

create or replace function private.regen_name(v text, min_len int)
returns text language sql immutable set search_path = pg_catalog, pg_temp as $$
  select case when char_length(btrim(left(btrim(coalesce(v, '')), 40))) >= min_len
              then btrim(left(btrim(v), 40)) end
$$;

create or replace function private.regen_yesno(v text)
returns text language sql immutable set search_path = pg_catalog, pg_temp as $$
  select case private.regen_norm(v)
    when 'yes' then 'yes' when 'regularly' then 'yes' when 'often' then 'yes'
    when 'no' then 'no' when 'never' then 'no'
    when 'occasional' then 'occasional' when 'occasionally' then 'occasional'
    when 'sometimes' then 'occasional' when 'socially' then 'occasional'
    when 'undisclosed' then 'undisclosed' when 'prefer_not_to_say' then 'undisclosed'
  end
$$;

create or replace function private.regen_food(v text)
returns text language sql immutable set search_path = pg_catalog, pg_temp as $$
  select case private.regen_norm(v)
    when 'veg' then 'veg' when 'vegetarian' then 'veg'
    when 'eggetarian' then 'eggetarian'
    when 'non_veg' then 'non_veg' when 'nonveg' then 'non_veg' when 'non_vegetarian' then 'non_veg'
    when 'vegan' then 'vegan'
    when 'undisclosed' then 'undisclosed' when 'prefer_not_to_say' then 'undisclosed'
  end
$$;

create or replace function private.regen_factor(v text)
returns text language sql immutable set search_path = pg_catalog, pg_temp as $$
  select case
    when v in ('budget','location','commute','move_in','property_type','furnishing','lifestyle',
               'food','smoking','drinking','pets','flatmate_gender','occupation','verified','response_time') then v
    when v in ('gender','gender_age') then 'flatmate_gender'
    when v in ('vegetarian') then 'food'
    when v in ('working_professional','tenant_profile') then 'occupation'
  end
$$;

create or replace function private.regen_kyc_rank(v public.kyc_status)
returns int language sql immutable set search_path = pg_catalog, pg_temp as $$
  select case v when 'verified' then 3 when 'pending' then 2 when 'failed' then 1 else 0 end
$$;

-- ---------------------------------------------------------------------
-- The one sync function
-- ---------------------------------------------------------------------
create or replace function private.regen_sync_user(p_user uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  pr public.profiles;
  pc public.private_contacts;
  tp public.tenant_preferences;
  rp public.roommate_profiles;
  rl public.roommate_lifestyle;
  pd public.profile_details;
  hp public.host_profiles;
  ho public.host_onboarding;
  bp public.broker_profiles;
  iv public.identity_verifications;
  v_roles   public.registration_role[] := '{}';
  v_primary public.registration_role;
  v_mobile  text;
  v_email   text;
  v_status  public.kyc_status;
  v_bmin    int;
  v_bmax    int;
  v_looking text[];
  v_occ     text;
  v_side    text;
  v_ranked  text[];
  v_must    text[];
  o         record;
begin
  if p_user is null or not exists (select 1 from public.users where id = p_user) then
    return;
  end if;
  perform set_config('homizi.regen_sync', 'on', true);

  select * into pr from public.profiles               where user_id = p_user;
  select * into pc from public.private_contacts       where user_id = p_user;
  select * into tp from public.tenant_preferences     where user_id = p_user;
  select * into rp from public.roommate_profiles      where user_id = p_user;
  select * into rl from public.roommate_lifestyle     where user_id = p_user;
  select * into pd from public.profile_details        where user_id = p_user;
  select * into hp from public.host_profiles          where user_id = p_user;
  select * into ho from public.host_onboarding        where user_id = p_user;
  select * into bp from public.broker_profiles        where user_id = p_user;
  select * into iv from public.identity_verifications where user_id = p_user;

  -- ── account_identity ─────────────────────────────────────────────
  insert into public.account_identity as a
    (user_id, first_name, surname, public_name, date_of_birth, gender, current_city, languages, avatar_path)
  values (
    p_user,
    private.regen_name(coalesce(pr.first_name, split_part(ho.legal_full_name, ' ', 1)), 1),
    private.regen_name(coalesce(pr.last_name, pd.surname,
        nullif(btrim(substr(ho.legal_full_name, strpos(ho.legal_full_name, ' ') + 1)), '')), 1),
    coalesce(private.regen_name(pr.display_name, 2), private.regen_name(pr.nickname, 2),
             private.regen_name(ho.public_nickname, 2), private.regen_name(pr.first_name, 2)),
    case when pc.date_of_birth <= (current_date - interval '18 years') then pc.date_of_birth end,
    case private.regen_norm(pr.gender)
      when 'man' then 'man' when 'male' then 'man'
      when 'woman' then 'woman' when 'female' then 'woman'
      when 'non_binary' then 'non_binary' when 'nonbinary' then 'non_binary'
      when 'undisclosed' then 'undisclosed' when 'prefer_not_to_say' then 'undisclosed'
    end,
    nullif(btrim(coalesce(pd.city, tp.city, rp.city)), ''),
    private.regen_first_n(array(
      select lower(x) from unnest(coalesce(pd.languages, '{}') || coalesce(rp.languages, '{}')
                                  || coalesce(tp.languages, '{}')) x
       where lower(x) <> 'other'), 8),
    pr.avatar_path)
  on conflict (user_id) do update set
    first_name    = coalesce(excluded.first_name,    a.first_name),
    surname       = coalesce(excluded.surname,       a.surname),
    public_name   = coalesce(excluded.public_name,   a.public_name),
    date_of_birth = coalesce(excluded.date_of_birth, a.date_of_birth),
    gender        = coalesce(excluded.gender,        a.gender),
    current_city  = coalesce(excluded.current_city,  a.current_city),
    languages     = case when cardinality(excluded.languages) > 0 then excluded.languages else a.languages end,
    avatar_path   = coalesce(excluded.avatar_path,   a.avatar_path);

  -- ── account_contacts ─────────────────────────────────────────────
  v_mobile := case when pc.phone ~ '^\+91[6-9][0-9]{9}$'
                    and not exists (select 1 from public.account_contacts x
                                     where x.mobile = pc.phone and x.user_id <> p_user)
                   then pc.phone end;
  v_email := case when pc.email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then pc.email end;
  insert into public.account_contacts as c (user_id, mobile, mobile_verified_at, email, email_verified_at)
  values (
    p_user, v_mobile,
    case when v_mobile is not null then
      coalesce(pr.phone_confirmed_at, case when pr.mobile_verified then coalesce(pr.updated_at, now()) end) end,
    v_email,
    case when v_email is not null then
      coalesce(pr.email_confirmed_at, case when pr.email_verified then coalesce(pr.updated_at, now()) end) end)
  on conflict (user_id) do update set
    mobile             = coalesce(excluded.mobile, c.mobile),
    mobile_verified_at = case when excluded.mobile is not null and excluded.mobile is distinct from c.mobile
                              then excluded.mobile_verified_at
                              else coalesce(c.mobile_verified_at, excluded.mobile_verified_at) end,
    email              = coalesce(excluded.email, c.email),
    email_verified_at  = case when excluded.email is not null and excluded.email is distinct from c.email
                              then excluded.email_verified_at
                              else coalesce(c.email_verified_at, excluded.email_verified_at) end;

  -- ── identity_checks (status only moves up) ───────────────────────
  v_status := case
    when iv.aadhaar_status = 'verified' or iv.verification_status = 'verified'
         or pr.verification_status::text = 'mock_verified' then 'verified'
    when iv.verification_status in ('pending','in_progress','started','submitted')
         or pr.verification_status::text = 'mock_pending' then 'pending'
    when iv.verification_status = 'failed' or iv.aadhaar_status = 'failed' then 'failed'
    else 'not_started' end::public.kyc_status;
  insert into public.identity_checks as k
    (user_id, method, status, provider, provider_ref, id_last4, selfie_path, liveness_passed, verified_at)
  values (
    p_user,
    case iv.document_kind when 'aadhaar_offline' then 'aadhaar_otp' when 'aadhaar_otp' then 'aadhaar_otp'
                          when 'digilocker' then 'digilocker' when 'pan' then 'pan' end::public.kyc_method,
    v_status,
    iv.provider,
    iv.provider_reference,
    case when upper(iv.masked_last4) ~ '^[0-9A-Z]{4}$' then upper(iv.masked_last4) end,
    pr.selfie_path,
    case when iv.face_status = 'verified' then true end,
    case when v_status = 'verified'
         then coalesce(iv.aadhaar_verified_at, iv.face_verified_at, iv.updated_at, pr.updated_at, now()) end)
  on conflict (user_id) do update set
    method          = coalesce(excluded.method, k.method),
    status          = case when private.regen_kyc_rank(excluded.status) >= private.regen_kyc_rank(k.status)
                           then excluded.status else k.status end,
    provider        = coalesce(excluded.provider, k.provider),
    provider_ref    = coalesce(excluded.provider_ref, k.provider_ref),
    id_last4        = coalesce(excluded.id_last4, k.id_last4),
    selfie_path     = coalesce(excluded.selfie_path, k.selfie_path),
    liveness_passed = coalesce(excluded.liveness_passed, k.liveness_passed),
    verified_at     = case when private.regen_kyc_rank(excluded.status) >= private.regen_kyc_rank(k.status)
                           then coalesce(excluded.verified_at, k.verified_at) else k.verified_at end;

  -- ── account_roles ────────────────────────────────────────────────
  if pr.primary_role in ('host','owner') or hp.host_category::text = 'owner' or ho.user_id is not null
     or coalesce(pd.roles, '{}') && array['owner','host'] then
    v_roles := v_roles || 'owner'::public.registration_role;
  end if;
  if pr.primary_role = 'broker' or hp.host_category::text = 'broker' or bp.user_id is not null
     or coalesce(pd.roles, '{}') && array['broker'] then
    v_roles := v_roles || 'broker'::public.registration_role;
  end if;
  if coalesce(pd.roles, '{}') && array['pg_owner','pg'] then
    v_roles := v_roles || 'pg_owner'::public.registration_role;
  end if;
  if pr.primary_role is null or pr.primary_role in ('tenant','roommate','seeker')
     or coalesce(pd.roles, '{}') && array['tenant','sharer','roommate']
     or rp.user_id is not null
     or cardinality(v_roles) = 0 then
    v_roles := 'tenant'::public.registration_role || v_roles;
  end if;
  v_primary := case
    when pr.primary_role in ('host','owner') and 'owner' = any (v_roles) then 'owner'
    when pr.primary_role = 'broker' and 'broker' = any (v_roles) then 'broker'
    when 'tenant' = any (v_roles) then 'tenant'
    else v_roles[1] end::public.registration_role;

  -- A legacy account counts as registered once it has a display name;
  -- an empty shell (fresh sign-up) starts in_progress like the wizard.
  insert into public.account_roles (user_id, role, status, activated_at, current_step)
  select p_user, r,
         case when private.regen_name(pr.display_name, 2) is not null then 'active' else 'in_progress' end::public.role_registration_status,
         case when private.regen_name(pr.display_name, 2) is not null then now() end,
         case when private.regen_name(pr.display_name, 2) is not null then 'done' end
    from unnest(v_roles) r
  on conflict (user_id, role) do nothing;
  if private.regen_name(pr.display_name, 2) is not null then
    update public.account_roles
       set status = 'active', activated_at = now(), current_step = 'done'
     where user_id = p_user and role = any (v_roles) and status = 'in_progress';
  end if;
  if not exists (select 1 from public.account_roles where user_id = p_user and is_active_role) then
    update public.account_roles set is_active_role = true where user_id = p_user and role = v_primary;
  end if;

  -- ── role_tenant + lifestyle ──────────────────────────────────────
  if 'tenant' = any (v_roles) or exists (select 1 from public.account_roles
                                          where user_id = p_user and role = 'tenant') then
    v_looking := private.regen_pick_arr(
      array(select case lower(x)
                     when 'apartment' then 'entire_home' when 'villa' then 'entire_home'
                     when 'studio' then 'entire_home' when 'independent_house' then 'entire_home'
                     when 'house' then 'entire_home' when 'entire_home' then 'entire_home'
                     when 'private_room' then 'private_room' when 'shared_room' then 'shared_room'
                     when 'pg' then 'pg' when 'flatmate' then 'flatmate' end
              from unnest(coalesce(tp.property_types::text[], '{}') || coalesce(tp.room_type, '{}')
                          || coalesce(pd.looking_for, '{}')) x)
      || case when tp.seeker_kind = 'roommate' or rp.open_to_flatmates or rp.seeking_role = 'roommate'
                   or rp.discoverable
              then array['flatmate'] else '{}'::text[] end,
      array['entire_home','private_room','shared_room','pg','flatmate']);

    v_bmax := coalesce(tp.budget_max_inr, rp.budget_max_inr, pd.budget_max_inr);
    if v_bmax is not null and v_bmax not between 1000 and 1000000 then v_bmax := null; end if;
    v_bmin := coalesce(tp.budget_min_inr, rp.budget_min_inr, pd.budget_min_inr);
    if v_bmin is not null and (v_bmin < 0 or (v_bmax is not null and v_bmin > v_bmax)) then v_bmin := null; end if;

    v_occ := case
      when 'student' = any (coalesce(tp.profession, '{}')) then 'student'
      when 'working' = any (coalesce(tp.profession, '{}')) then 'working_professional'
      when pr.occupation ~* '(student|intern)' then 'student'
      when pr.occupation ~* '^(founder|business|freelancer|owner|broker)' then 'self_employed'
      when nullif(btrim(pr.occupation), '') is not null then 'working_professional'
    end;

    insert into public.role_tenant as t
      (user_id, looking_for, search_city, preferred_localities, furnishing_preference,
       budget_min_inr, budget_max_inr, move_in_date, stay_duration, occupation_type,
       organisation_name, occupants_count, pets, about_me, discoverable_as_flatmate,
       has_place_to_share, agreement_permits_sharing)
    values (
      p_user, v_looking,
      nullif(btrim(coalesce(tp.city, rp.city, pd.city)), ''),
      private.regen_first_n(coalesce(nullif(tp.localities, '{}'), nullif(rp.localities, '{}'), pd.localities), 10),
      private.regen_pick_arr(coalesce(tp.furnishing, '{}'), array['unfurnished','semi_furnished','furnished']),
      v_bmin, v_bmax,
      coalesce(tp.move_in_date, rp.move_in_date),
      case when tp.lease_months is null then null
           when tp.lease_months < 6 then 'under_6_months'
           when tp.lease_months < 12 then '6_to_11_months'
           when tp.lease_months <= 24 then '1_to_2_years'
           else 'over_2_years' end,
      v_occ,
      nullif(btrim(coalesce(pr.company_name, pd.company_name)), ''),
      case when tp.occupancy between 1 and 20 then tp.occupancy end,
      coalesce(
        case tp.pets[1] when 'have_pets' then 'other' when 'no_pets' then 'none' end,
        case rp.pets[1] when 'has' then 'other' when 'none' then 'none' end),
      left(nullif(btrim(coalesce(tp.about_me, pd.about, pr.public_bio)), ''), 500),
      coalesce(rp.discoverable, tp.discoverable),
      case when coalesce(pd.roles, '{}') && array['sharer'] then true end,
      ho.agreement_permits_share)
    on conflict (user_id) do update set
      looking_for              = case when cardinality(excluded.looking_for) > 0 then excluded.looking_for else t.looking_for end,
      search_city              = coalesce(excluded.search_city, t.search_city),
      preferred_localities     = case when cardinality(excluded.preferred_localities) > 0 then excluded.preferred_localities else t.preferred_localities end,
      furnishing_preference    = case when cardinality(excluded.furnishing_preference) > 0 then excluded.furnishing_preference else t.furnishing_preference end,
      budget_min_inr           = case when excluded.budget_max_inr is not null or excluded.budget_min_inr is not null
                                      then excluded.budget_min_inr else t.budget_min_inr end,
      budget_max_inr           = coalesce(excluded.budget_max_inr, t.budget_max_inr),
      move_in_date             = coalesce(excluded.move_in_date, t.move_in_date),
      stay_duration            = coalesce(excluded.stay_duration, t.stay_duration),
      occupation_type          = coalesce(excluded.occupation_type, t.occupation_type),
      organisation_name        = coalesce(excluded.organisation_name, t.organisation_name),
      occupants_count          = coalesce(excluded.occupants_count, t.occupants_count),
      pets                     = coalesce(excluded.pets, t.pets),
      about_me                 = coalesce(excluded.about_me, t.about_me),
      discoverable_as_flatmate = coalesce(excluded.discoverable_as_flatmate, t.discoverable_as_flatmate),
      has_place_to_share       = coalesce(excluded.has_place_to_share, t.has_place_to_share),
      agreement_permits_sharing= coalesce(excluded.agreement_permits_sharing, t.agreement_permits_sharing);

    insert into public.role_tenant_lifestyle as l
      (user_id, food, food_dealbreaker, smoking, smoking_dealbreaker, drinking, pets_dealbreaker,
       sleep_schedule, cleanliness, guests, social_style, work_from_home, cooking, hobbies, flatmate_gender_pref)
    values (
      p_user,
      coalesce(private.regen_food(rp.food[1]), private.regen_food(rl.food::text),
               private.regen_food(tp.food_habit[1]), private.regen_food(pd.food)),
      coalesce(rp.food_dealbreaker, false),
      coalesce(private.regen_yesno(rp.smoking[1]), private.regen_yesno(rl.smoking::text),
               private.regen_yesno(tp.smoking[1]), private.regen_yesno(pd.smoking)),
      coalesce(rp.smoking_dealbreaker, false),
      coalesce(private.regen_yesno(rl.drinking::text), private.regen_yesno(tp.drinking[1]),
               private.regen_yesno(pd.drinking)),
      coalesce(rp.pets_dealbreaker, false),
      case coalesce(rp.sleep[1], tp.sleep_schedule[1])
        when 'early' then 'early_riser' when 'early_riser' then 'early_riser'
        when 'night' then 'night_owl' when 'night_owl' then 'night_owl' when 'flexible' then 'flexible' end,
      case when coalesce(rp.cleanliness, tp.cleanliness) between 1 and 5 then coalesce(rp.cleanliness, tp.cleanliness) end,
      case coalesce(rp.guests[1], rl.guests::text, tp.guests_policy[1])
        when 'often' then 'frequently' when 'frequently' then 'frequently'
        when 'sometimes' then 'occasionally' when 'occasional' then 'occasionally' when 'occasionally' then 'occasionally'
        when 'rare' then 'rarely' when 'rarely' then 'rarely' when 'no_guests' then 'rarely' end,
      case coalesce(rp.social[1], tp.social_style[1])
        when 'quiet' then 'introvert' when 'introvert' then 'introvert'
        when 'balanced' then 'ambivert' when 'ambivert' then 'ambivert'
        when 'social' then 'extrovert' when 'extrovert' then 'extrovert' end,
      coalesce(case rp.wfh when 'home' then 'always' when 'hybrid' then 'hybrid' when 'office' then 'never' end,
               case tp.work_from_home when true then 'always' when false then 'never' end),
      coalesce(
        case coalesce(rp.cooking[1], tp.cooking[1])
          when 'often' then 'cook_myself' when 'sometimes' then 'shared' when 'rarely' then 'prefer_not' end,
        case private.regen_norm(coalesce(rl.cooking::text, pd.cooking))
          when 'cook_myself' then 'cook_myself' when 'shared_cooking' then 'shared' when 'shared' then 'shared'
          when 'prefer_to_hire_a_cook' then 'prefer_not' when 'prefer_not' then 'prefer_not' end),
      private.regen_first_n(coalesce(nullif(rp.hobbies, '{}'), tp.hobbies), 10),
      private.regen_pick(lower(coalesce(rp.gender_preference, tp.gender_preference)), array['any','women','men','same']))
    on conflict (user_id) do update set
      food                 = coalesce(excluded.food, l.food),
      food_dealbreaker     = excluded.food_dealbreaker or (rp.user_id is null and l.food_dealbreaker),
      smoking              = coalesce(excluded.smoking, l.smoking),
      smoking_dealbreaker  = excluded.smoking_dealbreaker or (rp.user_id is null and l.smoking_dealbreaker),
      drinking             = coalesce(excluded.drinking, l.drinking),
      pets_dealbreaker     = excluded.pets_dealbreaker or (rp.user_id is null and l.pets_dealbreaker),
      sleep_schedule       = coalesce(excluded.sleep_schedule, l.sleep_schedule),
      cleanliness          = coalesce(excluded.cleanliness, l.cleanliness),
      guests               = coalesce(excluded.guests, l.guests),
      social_style         = coalesce(excluded.social_style, l.social_style),
      work_from_home       = coalesce(excluded.work_from_home, l.work_from_home),
      cooking              = coalesce(excluded.cooking, l.cooking),
      hobbies              = case when cardinality(excluded.hobbies) > 0 then excluded.hobbies else l.hobbies end,
      flatmate_gender_pref = coalesce(excluded.flatmate_gender_pref, l.flatmate_gender_pref);
  end if;

  -- ── role_owner ───────────────────────────────────────────────────
  if 'owner' = any (v_roles) then
    insert into public.role_owner as w
      (user_id, owner_type, company_name, company_registration_no, preferred_tenant_types, response_time, bio)
    values (
      p_user,
      case when nullif(btrim(coalesce(hp.company_name, ho.company_name)), '') is not null
           then 'company' else 'individual' end,
      left(nullif(btrim(coalesce(hp.company_name, ho.company_name)), ''), 120),
      case when ho.registration_no ~ '^[A-Za-z0-9/-]{5,25}$' then ho.registration_no end,
      private.regen_pick_arr(coalesce(ho.preferred_tenant_types, '{}'),
        array['any','families','working_professionals','students','couples','bachelor_men','bachelor_women']),
      private.regen_pick(ho.response_time, array['within_2_hours','within_24_hours','within_2_days']),
      left(nullif(btrim(ho.bio), ''), 280))
    on conflict (user_id) do update set
      owner_type              = coalesce(w.owner_type, excluded.owner_type),
      company_name            = coalesce(excluded.company_name, w.company_name),
      company_registration_no = coalesce(excluded.company_registration_no, w.company_registration_no),
      preferred_tenant_types  = case when cardinality(excluded.preferred_tenant_types) > 0
                                     then excluded.preferred_tenant_types else w.preferred_tenant_types end,
      response_time           = coalesce(excluded.response_time, w.response_time),
      bio                     = coalesce(excluded.bio, w.bio);
  end if;

  -- ── role_broker ──────────────────────────────────────────────────
  if 'broker' = any (v_roles) then
    insert into public.role_broker as b
      (user_id, broker_type, agency_name, years_experience, operating_cities, operating_localities,
       rera_registered, rera_number)
    values (
      p_user,
      case when nullif(btrim(bp.agency_name), '') is not null then 'agency' else 'individual' end,
      left(nullif(btrim(bp.agency_name), ''), 120),
      case when bp.years_experience between 0 and 60 then bp.years_experience end,
      private.regen_first_n(coalesce(bp.cities, '{}'), 12),
      private.regen_first_n(coalesce(bp.localities, '{}'), 24),
      case when bp.rera_number ~ '^[A-Za-z0-9/-]{5,40}$' then true end,
      case when bp.rera_number ~ '^[A-Za-z0-9/-]{5,40}$' then bp.rera_number end)
    on conflict (user_id) do update set
      broker_type          = coalesce(b.broker_type, excluded.broker_type),
      agency_name          = coalesce(excluded.agency_name, b.agency_name),
      years_experience     = coalesce(excluded.years_experience, b.years_experience),
      operating_cities     = case when cardinality(excluded.operating_cities) > 0 then excluded.operating_cities else b.operating_cities end,
      operating_localities = case when cardinality(excluded.operating_localities) > 0 then excluded.operating_localities else b.operating_localities end,
      rera_registered      = coalesce(excluded.rera_registered, b.rera_registered),
      rera_number          = coalesce(excluded.rera_number, b.rera_number);
  end if;

  -- ── account_offices (same id as office_locations) ────────────────
  for o in select * from public.office_locations where user_id = p_user order by is_primary desc, created_at loop
    continue when char_length(btrim(coalesce(o.label, ''))) < 2;
    insert into public.account_offices as f
      (id, user_id, label, area, place_id, latitude, longitude, transport_mode, max_commute_minutes, is_primary)
    values (
      o.id, p_user,
      case when o.label ~* '(universit|college|school|institute)' then 'College' else 'Office' end,
      btrim(left(btrim(o.label), 120)),
      o.place_id,
      case when o.latitude between -90 and 90 then o.latitude end,
      case when o.longitude between -180 and 180 then o.longitude end,
      case private.regen_norm(o.transport_mode)
        when 'car' then 'car' when 'two_wheeler' then 'two_wheeler' when 'bike' then 'two_wheeler'
        when 'scooter' then 'two_wheeler' when 'public_transport' then 'public_transport'
        when 'bus' then 'public_transport' when 'metro' then 'public_transport'
        when 'train' then 'public_transport' when 'transit' then 'public_transport'
        when 'walk' then 'walk' when 'walking' then 'walk' else 'two_wheeler' end,
      case when coalesce(o.max_commute_minutes, 30) <= 15 then 15
           when coalesce(o.max_commute_minutes, 30) <= 30 then 30
           when o.max_commute_minutes <= 45 then 45 else 60 end,
      coalesce(o.is_primary, false)
        and not exists (select 1 from public.account_offices x
                         where x.user_id = p_user and x.is_primary and x.id <> o.id))
    on conflict (id) do update set
      label = excluded.label, area = excluded.area, place_id = excluded.place_id,
      latitude = excluded.latitude, longitude = excluded.longitude,
      transport_mode = excluded.transport_mode, max_commute_minutes = excluded.max_commute_minutes,
      is_primary = excluded.is_primary or (f.is_primary and not exists (
        select 1 from public.account_offices x where x.user_id = p_user and x.is_primary and x.id <> f.id));
  end loop;

  -- ── match_preferences (factor order only) ────────────────────────
  foreach v_side in array array['tenant','host'] loop
    select private.regen_first_n(array(select private.regen_factor(x) from unnest(pp.ranked) x), 10),
           private.regen_first_n(array(select private.regen_factor(x) from unnest(pp.must_have) x), 15)
      into v_ranked, v_must
      from public.priority_preferences pp
     where pp.user_id = p_user and pp.side = v_side;
    if not found then
      select private.regen_first_n(array_agg(private.regen_factor(r.factor_key) order by r.rank), 10)
        into v_ranked
        from public.priority_rank r where r.user_id = p_user and r.side = v_side;
      v_must := '{}';
    end if;
    v_ranked := array_remove(coalesce(v_ranked, '{}'), null);
    v_must   := array_remove(coalesce(v_must, '{}'), null);
    if cardinality(v_ranked) > 0 or cardinality(v_must) > 0 then
      insert into public.match_preferences as m (user_id, side, ranked, must_have, flexible)
      values (p_user, v_side, v_ranked, v_must, '{}')
      on conflict (user_id, side) do update set
        ranked = excluded.ranked, must_have = excluded.must_have,
        flexible = array(select x from unnest(m.flexible) x where not x = any (excluded.must_have));
    end if;
  end loop;

  -- ── account_consents ─────────────────────────────────────────────
  insert into public.account_consents as cs (user_id, consent, policy_version, accepted_at, withdrawn_at)
  select p_user, cr.policy_type::text::public.consent_kind, coalesce(cr.policy_version, 'legacy'),
         cr.accepted_at, cr.revoked_at
    from public.consent_records cr
   where cr.user_id = p_user
     and cr.policy_type::text in ('terms','privacy','contact_sharing','kyc_processing','whatsapp_updates')
  on conflict (user_id, consent, policy_version) do update set withdrawn_at = excluded.withdrawn_at;

  perform set_config('homizi.regen_sync', 'off', true);
exception when others then
  perform set_config('homizi.regen_sync', 'off', true);
  raise;
end;
$$;

revoke execute on function
  private.regen_sync_user(uuid), private.regen_norm(text), private.regen_pick(text, text[]),
  private.regen_pick_arr(text[], text[]), private.regen_first_n(text[], int), private.regen_name(text, int),
  private.regen_yesno(text), private.regen_food(text), private.regen_factor(text),
  private.regen_kyc_rank(public.kyc_status)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- Run it for every existing account
-- ---------------------------------------------------------------------
do $$
declare u uuid;
begin
  for u in select id from public.users order by created_at loop
    perform private.regen_sync_user(u);
  end loop;
end $$;
