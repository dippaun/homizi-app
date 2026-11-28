-- central_registration_sync_fix
-- Fixes found by the one-user E2E test (29 Nov 2026). Approved by Deep.
--  a. private.regen_sync_user is additive for role_tenant.looking_for and
--     role_tenant_lifestyle.work_from_home: an existing saved value is kept;
--     the sync only fills them when empty. 'flatmate' is kept whenever
--     discoverable_as_flatmate is true or a legacy roommate opt-in says so.
--  b. The sync never activates a role; new roles start in_progress and only
--     submit_role_registration activates them. Already-active roles untouched.
--  c. tenant_preferences column defaults are not copied in as answers
--     (lease_months 11, occupancy 1, cleanliness 3, work_from_home false).
--  d. Guard trigger: a signed-in member (or anon) cannot set or change
--     account_contacts.mobile_verified_at / email_verified_at. Definer
--     functions (OTP / auth sync, regen sync) and service_role still can.
--     A member write is not rejected; the old value is kept, so the current
--     app's contact mirror keeps working. Changing the number/email as a
--     member clears its verified_at.
-- No table is dropped, no data is rewritten.

create or replace function private.regen_sync_user(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
      else case private.regen_norm(rp.gender)
        when 'man' then 'man' when 'woman' then 'woman' when 'nonbinary' then 'non_binary'
        when 'non_binary' then 'non_binary' when 'undisclosed' then 'undisclosed' end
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

  -- Fix: the sync never activates a role. A role it creates starts
  -- in_progress; only submit_role_registration moves it to active.
  -- Roles that are already active (backfilled legacy accounts) are untouched.
  insert into public.account_roles (user_id, role, status, activated_at, current_step)
  select p_user, r, 'in_progress'::public.role_registration_status, null, null
    from unnest(v_roles) r
  on conflict (user_id, role) do nothing;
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

    if rp.user_id is not null and (rp.budget_min_inr is not null or rp.budget_max_inr is not null) then
      v_bmax := rp.budget_max_inr;
      v_bmin := rp.budget_min_inr;
    else
      v_bmax := coalesce(tp.budget_max_inr, pd.budget_max_inr);
      v_bmin := coalesce(tp.budget_min_inr, pd.budget_min_inr);
    end if;
    if v_bmax is not null and v_bmax not between 1000 and 1000000 then v_bmax := null; end if;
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
       has_place_to_share, agreement_permits_sharing,
       open_to_flatmates, roommate_seeking_role, visible_to_hosts)
    values (
      p_user, v_looking,
      nullif(btrim(coalesce(rp.city, tp.city, pd.city)), ''),
      private.regen_first_n(coalesce(nullif(rp.localities, '{}'), nullif(tp.localities, '{}'), pd.localities), 10),
      private.regen_pick_arr(coalesce(tp.furnishing, '{}'), array['unfurnished','semi_furnished','furnished']),
      v_bmin, v_bmax,
      coalesce(rp.move_in_date, tp.move_in_date),
      case when tp.lease_months is null or tp.lease_months = 11 then null  -- 11 = column default, not an answer
           when tp.lease_months < 6 then 'under_6_months'
           when tp.lease_months < 12 then '6_to_11_months'
           when tp.lease_months <= 24 then '1_to_2_years'
           else 'over_2_years' end,
      v_occ,
      nullif(btrim(coalesce(pr.company_name, pd.company_name)), ''),
      case when tp.occupancy between 2 and 20 then tp.occupancy end,  -- 1 = column default, not an answer
      coalesce(
        case tp.pets[1] when 'have_pets' then 'other' when 'no_pets' then 'none' end,
        case rp.pets[1] when 'has' then 'other' when 'none' then 'none' end),
      left(nullif(btrim(coalesce(tp.about_me, pd.about, pr.public_bio)), ''), 500),
      rp.discoverable,
      case when coalesce(pd.roles, '{}') && array['sharer'] then true end,
      ho.agreement_permits_share,
      rp.open_to_flatmates,
      private.regen_pick(rp.seeking_role, array['roommate','tenant']),
      tp.discoverable)
    on conflict (user_id) do update set
      looking_for              = private.regen_pick_arr(
                                   case when cardinality(t.looking_for) > 0 then t.looking_for else excluded.looking_for end
                                   || case when 'flatmate' = any (excluded.looking_for)
                                             or coalesce(t.discoverable_as_flatmate, false)
                                           then array['flatmate'] else '{}'::text[] end,
                                   array['entire_home','private_room','shared_room','pg','flatmate']),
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
      agreement_permits_sharing= coalesce(excluded.agreement_permits_sharing, t.agreement_permits_sharing),
      open_to_flatmates        = coalesce(excluded.open_to_flatmates, t.open_to_flatmates),
      roommate_seeking_role    = coalesce(excluded.roommate_seeking_role, t.roommate_seeking_role),
      visible_to_hosts         = coalesce(excluded.visible_to_hosts, t.visible_to_hosts);

    insert into public.role_tenant_lifestyle as l
      (user_id, food, food_dealbreaker, smoking, smoking_dealbreaker, drinking, pets_dealbreaker,
       sleep_schedule, cleanliness, guests, social_style, work_from_home, cooking, hobbies, flatmate_gender_pref,
       pets_welcome, flatmate_occupancy, flatmate_note)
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
      case when coalesce(rp.cleanliness, nullif(tp.cleanliness, 3)) between 1 and 5
           then coalesce(rp.cleanliness, nullif(tp.cleanliness, 3)) end,  -- 3 = column default
      case coalesce(rp.guests[1], rl.guests::text, tp.guests_policy[1])
        when 'often' then 'frequently' when 'frequently' then 'frequently'
        when 'sometimes' then 'occasionally' when 'occasional' then 'occasionally' when 'occasionally' then 'occasionally'
        when 'rare' then 'rarely' when 'rarely' then 'rarely' when 'no_guests' then 'rarely' end,
      case coalesce(rp.social[1], tp.social_style[1])
        when 'quiet' then 'introvert' when 'introvert' then 'introvert'
        when 'balanced' then 'ambivert' when 'ambivert' then 'ambivert'
        when 'social' then 'extrovert' when 'extrovert' then 'extrovert' end,
      coalesce(case rp.wfh when 'home' then 'always' when 'hybrid' then 'hybrid' when 'office' then 'never' end,
               case when tp.work_from_home then 'always' end),  -- false = column default, not 'never'
      coalesce(
        case coalesce(rp.cooking[1], tp.cooking[1])
          when 'often' then 'cook_myself' when 'sometimes' then 'shared' when 'rarely' then 'prefer_not' end,
        case private.regen_norm(coalesce(rl.cooking::text, pd.cooking))
          when 'cook_myself' then 'cook_myself' when 'shared_cooking' then 'shared' when 'shared' then 'shared'
          when 'prefer_to_hire_a_cook' then 'prefer_not' when 'prefer_not' then 'prefer_not' end),
      private.regen_first_n(coalesce(nullif(rp.hobbies, '{}'), tp.hobbies), 10),
      private.regen_pick(lower(coalesce(rp.gender_preference, tp.gender_preference)), array['any','women','men','same']),
      case when rp.user_id is not null then coalesce(rp.pets[1] = 'ok', false)
           when tp.pets[1] = 'pets_ok' then true end,
      nullif(btrim(rp.occupancy), ''),
      nullif(btrim(rp.thoughts), ''))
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
      work_from_home       = coalesce(l.work_from_home, excluded.work_from_home),
      cooking              = coalesce(excluded.cooking, l.cooking),
      hobbies              = case when cardinality(excluded.hobbies) > 0 then excluded.hobbies else l.hobbies end,
      flatmate_gender_pref = coalesce(excluded.flatmate_gender_pref, l.flatmate_gender_pref),
      pets_welcome         = coalesce(excluded.pets_welcome, l.pets_welcome),
      flatmate_occupancy   = coalesce(excluded.flatmate_occupancy, l.flatmate_occupancy),
      flatmate_note        = coalesce(excluded.flatmate_note, l.flatmate_note);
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
$function$;


-- ── d. guard verified_at on account_contacts ─────────────────────────
create or replace function private.guard_contact_verification()
returns trigger
language plpgsql
set search_path = ''
as $g$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;   -- definer functions (OTP/auth sync, regen sync) and service_role
  end if;
  if tg_op = 'INSERT' then
    new.mobile_verified_at := null;
    new.email_verified_at  := null;
  else
    new.mobile_verified_at := case when new.mobile is distinct from old.mobile then null
                                   else old.mobile_verified_at end;
    new.email_verified_at  := case when new.email is distinct from old.email then null
                                   else old.email_verified_at end;
  end if;
  return new;
end
$g$;
revoke all on function private.guard_contact_verification() from public, anon, authenticated;

drop trigger if exists account_contacts_guard_verification on public.account_contacts;
create trigger account_contacts_guard_verification
  before insert or update on public.account_contacts
  for each row execute function private.guard_contact_verification();
