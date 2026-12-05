-- =====================================================================
-- HOMIZI · Reciprocal likes, requirement match, roommate cards
-- Migration: 20261212140000_reciprocal_matches.sql
-- Needs:     20261212130000_spec_role_flow.sql
--
-- NOT APPLIED. Deep applies this. Additive only: functions are replaced,
-- nothing is dropped.
--
-- A like on a published home and a like on that person's published
-- requirement are one match. 20261211100000 counted only user-to-user
-- likes, and create_interest looked up a requirement id as if it were
-- a role_tenant user id, so the pair never got a match row.
-- requirement_listing_match stays security invoker so row security still
-- hides a brief the caller cannot read. It reads listing_requirements
-- again, which is the table the caller can see, instead of role_tenant.
-- =====================================================================

begin;

create or replace function public._has_like_toward_user(p_actor uuid, p_owner uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $fn$
  select exists (
    select 1
    from public.interests i
    where i.actor_user_id = p_actor
      and i.action = 'like'
      and (
        (i.target_type = 'user' and i.target_id = p_owner)
        or (
          i.target_type = 'property'
          and exists (
            select 1
            from public.properties p
            where p.id = i.target_id
              and p.host_user_id = p_owner
              and p.status = 'published'
          )
        )
        or (
          i.target_type = 'listing_requirement'
          and exists (
            select 1
            from public.listing_requirements r
            where r.id = i.target_id
              and r.user_id = p_owner
              and r.status = 'published'
          )
        )
      )
  );
$fn$;

create or replace function public.create_interest(
  p_target_type public.interest_target_type,
  p_target_id uuid,
  p_action public.interest_action
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
  v_visible boolean := false;
  v_found boolean := false;
  v_existing uuid;
  v_id uuid;
  v_match jsonb := null;
  v_recent bigint;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  if p_target_type = 'property' then
    select host_user_id, status = 'published', true
      into v_owner, v_visible, v_found
    from public.properties
    where id = p_target_id;
  elsif p_target_type = 'listing_requirement' then
    select r.user_id, r.status = 'published', true
      into v_owner, v_visible, v_found
    from public.listing_requirements r
    where r.id = p_target_id;
    if not coalesce(v_found, false) then
      select rt.user_id, true, true
        into v_owner, v_visible, v_found
      from public.role_tenant rt
      join public.account_roles ar
        on ar.user_id = rt.user_id and ar.role = 'tenant' and ar.status = 'active'
      where rt.user_id = p_target_id;
    end if;
  elsif p_target_type = 'user' then
    select p_target_id, exists (
      select 1 from public.properties p
      where p.host_user_id = p_target_id and p.status = 'published'
      union all
      select 1
      from public.role_tenant rt
      join public.account_roles ar
        on ar.user_id = rt.user_id and ar.role = 'tenant' and ar.status = 'active'
      where rt.user_id = p_target_id
      union all
      select 1
      from public.roommate_card c
      where c.user_id = p_target_id
      union all
      select 1
      from public.roommate_profiles rp
      where rp.user_id = p_target_id
        and rp.discoverable is true
        and rp.open_to_flatmates is true
      union all
      select 1
      from public.listing_requirements r
      where r.user_id = p_target_id
        and r.status = 'published'
    ), exists (select 1 from public.users u where u.id = p_target_id)
      into v_owner, v_visible, v_found;
  end if;

  if not coalesce(v_found, false) then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_owner = v_uid then
    return jsonb_build_object('ok', false, 'error', 'self');
  end if;
  if not v_visible then
    return jsonb_build_object('ok', false, 'error', 'not_visible');
  end if;
  if exists (
    select 1 from public.blocks
    where (blocker_id = v_uid and blocked_user_id = v_owner)
       or (blocker_id = v_owner and blocked_user_id = v_uid)
  ) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;

  select count(*) into v_recent
  from public.interests
  where actor_user_id = v_uid
    and created_at > now() - interval '1 hour';
  if v_recent >= 200 then
    return jsonb_build_object('ok', false, 'error', 'rate_limited');
  end if;

  select id into v_existing
  from public.interests
  where actor_user_id = v_uid
    and target_type = p_target_type
    and target_id = p_target_id
    and action = p_action;

  if v_existing is not null then
    update public.interests set updated_at = now() where id = v_existing;
    if p_action = 'like' then
      v_match := public._try_mutual_match(v_uid, v_owner);
    end if;
    return jsonb_build_object(
      'ok', true,
      'interest_id', v_existing,
      'idempotent', true,
      'match', v_match
    );
  end if;

  if p_action in ('like', 'pass') then
    delete from public.interests
    where actor_user_id = v_uid
      and target_type = p_target_type
      and target_id = p_target_id
      and action in ('like', 'pass');
  end if;

  insert into public.interests (actor_user_id, target_type, target_id, action)
  values (v_uid, p_target_type, p_target_id, p_action)
  returning id into v_id;

  if p_action = 'like' then
    v_match := public._try_mutual_match(v_uid, v_owner);
  end if;

  return jsonb_build_object(
    'ok', true,
    'interest_id', v_id,
    'idempotent', false,
    'match', v_match
  );
end;
$fn$;

revoke all on function public.create_interest(public.interest_target_type, uuid, public.interest_action) from public, anon;
grant execute on function public.create_interest(public.interest_target_type, uuid, public.interest_action) to authenticated;

-- Score a listing against a requirement the caller is allowed to read.
-- Security invoker keeps row security: a hidden or draft brief is not
-- found, and the score is 0. An empty room or furnishing list matches all.
create or replace function public.requirement_listing_match(
  listing_id uuid,
  requirement_id uuid
) returns integer
language plpgsql
stable
security invoker
set search_path = public
as $fn$
declare
  l record;
  r record;
  score integer := 0;
  pt text;
  room text;
  rooms text[];
  furns text[];
  type_ok boolean := false;
  wanted text[];
  hits integer;
  total integer;
begin
  select
    city,
    locality,
    rent_inr,
    property_type::text as property_type,
    furnishing::text as furnishing,
    available_from
  into l
  from public.properties
  where id = listing_id;
  if not found then
    return 0;
  end if;

  select
    city,
    localities,
    budget_min_inr,
    budget_max_inr,
    room_type,
    property_types,
    furnishing,
    amenities,
    move_in_date
  into r
  from public.listing_requirements
  where id = requirement_id;
  if not found then
    return 0;
  end if;

  if lower(btrim(l.city)) = lower(btrim(r.city)) then
    score := score + 25;
  end if;
  if exists (
    select 1
    from unnest(coalesce(r.localities, '{}'::text[])) as loc
    where lower(btrim(loc)) = lower(btrim(l.locality))
  ) then
    score := score + 20;
  end if;
  if l.rent_inr >= r.budget_min_inr and l.rent_inr <= r.budget_max_inr then
    score := score + 20;
  elsif l.rent_inr >= round(r.budget_min_inr::numeric * 0.8)
    and l.rent_inr <= round(r.budget_max_inr::numeric * 1.2) then
    score := score + 10;
  end if;

  pt := l.property_type;
  rooms := coalesce(r.room_type, '{}'::text[]);
  if coalesce(cardinality(rooms), 0) = 0
     or exists (
       select 1
       from unnest(rooms) as item
       where lower(btrim(item)) in ('any', 'no_preference')
     )
  then
    type_ok := true;
  else
    foreach room in array rooms loop
      if room = 'private_room' then
        type_ok := pt in ('private_room', 'apartment', 'independent_house', 'villa');
      elsif room = 'shared' then
        type_ok := pt in ('shared_room', 'pg');
      elsif room = '1rk' then
        type_ok := pt in ('studio', 'apartment');
      elsif room = '1bhk' then
        type_ok := pt in ('apartment', 'independent_house', 'villa', 'studio');
      elsif room in ('2bhk', '3bhk', '4bhk') then
        type_ok := pt in ('apartment', 'independent_house', 'villa');
      else
        type_ok := pt = any (select item::text from unnest(r.property_types) as item);
      end if;
      exit when type_ok;
    end loop;
  end if;
  if type_ok then
    score := score + 15;
  end if;

  furns := coalesce(r.furnishing, '{}'::text[]);
  if coalesce(cardinality(furns), 0) = 0
     or exists (
       select 1
       from unnest(furns) as item
       where lower(btrim(item)) in ('any', 'no_preference')
          or lower(btrim(item)) = lower(btrim(coalesce(l.furnishing, '')))
     )
  then
    score := score + 10;
  end if;

  wanted := coalesce(r.amenities, '{}'::text[]);
  total := cardinality(wanted);
  if total = 0 then
    score := score + 5;
  else
    select count(*)::integer into hits
    from unnest(wanted) as item
    where exists (
      select 1
      from public.property_features as feature
      where feature.property_id = listing_id
        and feature.feature_key = 'amenity:' || item
    );
    score := score + round((hits::numeric / total) * 5)::integer;
  end if;

  if r.move_in_date is null
    or l.available_from is null
    or l.available_from <= r.move_in_date + 30 then
    score := score + 5;
  end if;

  if score < 0 then
    return 0;
  end if;
  if score > 100 then
    return 100;
  end if;
  return score;
end;
$fn$;

comment on function public.requirement_listing_match(uuid, uuid) is
  '0-100 fit of one listing against one requirement the caller can read. An empty room or furnishing list matches all. Does not read gender, religion, caste, age, phone, or email.';

revoke all on function public.requirement_listing_match(uuid, uuid) from public, anon;
grant execute on function public.requirement_listing_match(uuid, uuid) to authenticated;

-- A profile that was saved on roommate_profiles still scores and still
-- lists, until that person answers the new registration questions.
create or replace function private.roommate_card_row(p_uid uuid)
returns public.roommate_profiles
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  old public.roommate_profiles;
  c   public.roommate_profiles;
  t   public.role_tenant;
  l   public.role_tenant_lifestyle;
  ai  public.account_identity;
  v   text;
begin
  select * into old from public.roommate_profiles where user_id = p_uid;
  select * into t from public.role_tenant where user_id = p_uid;
  if t.user_id is null or t.discoverable_as_flatmate is null then
    return old;
  end if;
  select * into l from public.role_tenant_lifestyle where user_id = p_uid;
  select * into ai from public.account_identity where user_id = p_uid;

  c.user_id           := p_uid;
  c.discoverable      := coalesce(t.discoverable_as_flatmate, old.discoverable, false);
  c.open_to_flatmates := coalesce(t.open_to_flatmates, old.open_to_flatmates, t.discoverable_as_flatmate, false);
  c.seeking_role      := coalesce(t.roommate_seeking_role, old.seeking_role, 'roommate');
  c.city              := coalesce(nullif(btrim(t.search_city), ''), old.city, '');
  c.localities        := coalesce(nullif(t.preferred_localities, '{}'), old.localities, '{}');
  if t.budget_min_inr is not null or t.budget_max_inr is not null then
    c.budget_min_inr := t.budget_min_inr;
    c.budget_max_inr := t.budget_max_inr;
  else
    c.budget_min_inr := old.budget_min_inr;
    c.budget_max_inr := old.budget_max_inr;
  end if;
  c.move_in_date      := coalesce(t.move_in_date, old.move_in_date);
  c.gender            := coalesce(private.legacy_lifestyle_code('gender', ai.gender), old.gender);
  c.gender_preference := coalesce(l.flatmate_gender_pref, old.gender_preference);
  c.occupancy         := coalesce(l.flatmate_occupancy, old.occupancy);

  v := private.legacy_lifestyle_code('food', l.food);
  c.food := case when v is not null then array[v] else old.food end;
  c.food_dealbreaker := coalesce(l.food_dealbreaker, old.food_dealbreaker);
  v := private.legacy_lifestyle_code('smoking', l.smoking);
  c.smoking := case when v is not null then array[v] else old.smoking end;
  c.smoking_dealbreaker := coalesce(l.smoking_dealbreaker, old.smoking_dealbreaker);
  v := case when l.pets_welcome then 'ok'
            when t.pets in ('dog','cat','other') then 'has'
            when t.pets = 'none' then 'none' end;
  c.pets := case when v is not null then array[v] else old.pets end;
  c.pets_dealbreaker := coalesce(l.pets_dealbreaker, old.pets_dealbreaker);
  v := private.legacy_lifestyle_code('sleep', l.sleep_schedule);
  c.sleep := case when v is not null then array[v] else old.sleep end;
  c.cleanliness := coalesce(l.cleanliness, old.cleanliness);
  v := private.legacy_lifestyle_code('social', l.social_style);
  c.social := case when v is not null then array[v] else old.social end;
  c.wfh := coalesce(private.legacy_lifestyle_code('wfh', l.work_from_home), old.wfh);
  v := private.legacy_lifestyle_code('cooking', l.cooking);
  c.cooking := case when v is not null then array[v] else old.cooking end;
  v := private.legacy_lifestyle_code('guests', l.guests);
  c.guests := case when v is not null then array[v] else old.guests end;
  c.languages := coalesce(
    nullif(array(select private.legacy_lifestyle_code('language', x)
                 from unnest(ai.languages) with ordinality as u(x, n) order by n), '{}'),
    old.languages, '{}');
  c.hobbies  := coalesce(nullif(l.hobbies, '{}'), old.hobbies, '{}');
  c.thoughts := coalesce(l.flatmate_note, old.thoughts, '');
  c.age := coalesce(
    case when ai.date_of_birth is not null
         then extract(year from age(current_date, ai.date_of_birth))::int end,
    old.age);
  c.updated_at := coalesce(old.updated_at, t.updated_at);
  c.brief := old.brief;
  return c;
end;
$fn$;

revoke all on function private.roommate_card_row(uuid) from public, anon, authenticated;

create or replace function public.list_roommate_seekers(
  p_locality text default null,
  p_budget_min integer default null,
  p_budget_max integer default null,
  p_gender text default null,
  p_move_in_window text default null,
  p_today date default null
)
returns jsonb
language sql
stable
security definer
set search_path = public
as $fn$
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
    'score', (public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer,
    'seeking_role', (
      select nullif(btrim(rt.roommate_seeking_role), '')
        from public.role_tenant rt
       where rt.user_id = c.user_id
    ),
    'verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = c.user_id
        and ic.status = 'verified'
    ),
    'aadhaar_verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = c.user_id
        and ic.status = 'verified'
        and ic.method in ('aadhaar_otp', 'digilocker')
    ),
    'face_verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = c.user_id
        and ic.liveness_passed is true
    ),
    'likes_you', exists (
      select 1
      from public.interests i
      where i.actor_user_id = c.user_id
        and i.target_type = 'user'
        and i.target_id = auth.uid()
        and i.action = 'like'
    )
  ) order by (public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer desc nulls last), '[]'::jsonb)
  from (
    select card.user_id, card.public_name, card.age, card.occupation_type,
           card.avatar_path, card.city, card.localities, card.budget_min_inr,
           card.budget_max_inr, card.move_in_date, card.gender, card.about
    from public.roommate_card card
    union all
    select rp.user_id, pr.display_name, rp.age, pr.occupation, pr.avatar_path,
           rp.city, rp.localities, rp.budget_min_inr, rp.budget_max_inr,
           rp.move_in_date, rp.gender, pr.public_bio
    from public.roommate_profiles rp
    left join public.profiles pr on pr.user_id = rp.user_id
    where rp.discoverable is true
      and rp.open_to_flatmates is true
      and not exists (
        select 1 from public.roommate_card existing
        where existing.user_id = rp.user_id
      )
  ) c
  cross join lateral (
    select nullif(btrim(coalesce(
      nullif(btrim((select rt.search_city from public.role_tenant rt where rt.user_id = auth.uid())), ''),
      nullif(btrim((select ai.current_city from public.account_identity ai where ai.user_id = auth.uid())), ''),
      nullif(btrim((select pd.city from public.profile_details pd where pd.user_id = auth.uid())), ''),
      nullif(btrim((select tp.city from public.tenant_preferences tp where tp.user_id = auth.uid())), ''),
      nullif(btrim((select rp.city from public.roommate_profiles rp where rp.user_id = auth.uid())), '')
    )), '') as city
  ) viewer
  where auth.uid() is not null
    and viewer.city is not null
    and c.user_id <> auth.uid()
    and btrim(coalesce(c.city, '')) <> ''
    and (
      lower(btrim(c.city)) = lower(viewer.city)
      or lower(split_part(btrim(c.city), ',', 1)) = lower(viewer.city)
      or lower(btrim(c.city)) = lower(split_part(viewer.city, ',', 1))
    )
    and (
      p_gender is null
      or btrim(p_gender) = ''
      or lower(btrim(p_gender)) = 'any'
      or lower(btrim(coalesce(c.gender, ''))) = lower(btrim(p_gender))
    )
    and not exists (
      select 1
      from public.blocks b
      where (b.blocker_id = auth.uid() and b.blocked_user_id = c.user_id)
         or (b.blocker_id = c.user_id and b.blocked_user_id = auth.uid())
    )
    and not exists (
      select 1
      from public.users u
      where u.id = c.user_id
        and u.status is not null
        and u.status <> 'active'
    )
    and not exists (
      select 1
      from public.roommate_profiles rp
      where rp.user_id = c.user_id
        and (
          rp.discoverable is not true
          or rp.open_to_flatmates is not true
        )
    );
$fn$;

revoke all on function public.list_roommate_seekers(text, integer, integer, text, text, date) from public, anon;
grant execute on function public.list_roommate_seekers(text, integer, integer, text, text, date) to authenticated;

create or replace function public.viewer_is_verified(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $fn$
  select exists (
    select 1
    from public.profiles p
    where p.user_id = p_user
      and p.verification_status = 'mock_verified'
  )
  or exists (
    select 1
    from public.identity_checks ic
    where ic.user_id = p_user
      and ic.status = 'verified'
  )
  or exists (
    select 1
    from public.identity_verifications iv
    where iv.user_id = p_user
      and (
        iv.verification_status = 'verified'
        or iv.aadhaar_status = 'verified'
        or iv.face_status = 'verified'
      )
  );
$fn$;

revoke all on function public.viewer_is_verified(uuid) from public, anon, authenticated;

create or replace function public.record_kyc_consent(p_document_kind text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_row public.identity_verifications;
  v_method public.kyc_method;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_document_kind is null
     or p_document_kind not in ('digilocker', 'aadhaar_offline', 'pan') then
    return jsonb_build_object('ok', false, 'error', 'kind');
  end if;
  v_method := case p_document_kind
    when 'digilocker' then 'digilocker'::public.kyc_method
    when 'pan' then 'pan'::public.kyc_method
    else 'aadhaar_otp'::public.kyc_method end;
  insert into public.account_consents (user_id, consent, policy_version)
  values (v_uid, 'kyc_processing', '2026-10-17-dpdp')
  on conflict (user_id, consent, policy_version) do nothing;
  insert into public.identity_checks (user_id, method, status)
  values (v_uid, v_method, 'pending')
  on conflict (user_id) do update
  set method = excluded.method,
      status = case
        when public.identity_checks.status = 'verified' then public.identity_checks.status
        else 'pending'
      end,
      updated_at = now();
  insert into public.identity_verifications (
    user_id, verification_status, provider, document_kind, consented_at, consent_version
  ) values (
    v_uid, 'consent_given', 'digio', p_document_kind, now(), '2026-10-17-dpdp'
  )
  on conflict (user_id) do update
  set
    document_kind = excluded.document_kind,
    consented_at = now(),
    consent_version = excluded.consent_version,
    verification_status = case
      when public.identity_verifications.verification_status in (
        'pending', 'verified', 'rejected'
      ) then public.identity_verifications.verification_status
      else 'consent_given'
    end
  returning * into v_row;
  return jsonb_build_object(
    'ok', true,
    'verification', public.identity_public_json(v_row)
  );
end;
$fn$;

create or replace function public.delete_my_verification()
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  delete from public.identity_verifications where user_id = v_uid;
  delete from public.identity_checks where user_id = v_uid;
  return jsonb_build_object('ok', true);
end;
$fn$;

-- Phone and email live on private_contacts for accounts that have not
-- copied them onto account_contacts yet. Consent still decides the scope.
create or replace function public.get_contact_visibility(p_match_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_match public.matches;
  v_other uuid;
  v_consent public.contact_consents;
  v_mobile text;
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
  select coalesce(nullif(btrim(ac.mobile), ''), nullif(btrim(pc.phone), '')),
         coalesce(nullif(btrim(ac.email), ''), nullif(btrim(pc.email), ''))
    into v_mobile, v_email
  from public.users u
  left join public.account_contacts ac on ac.user_id = u.id
  left join public.private_contacts pc on pc.user_id = u.id
  where u.id = v_other;
  return jsonb_strip_nulls(jsonb_build_object(
    'visible', true,
    'reason', 'granted',
    'phone', case when v_consent.scope in ('phone', 'phone_and_email') then v_mobile else null end,
    'email', case when v_consent.scope in ('email', 'phone_and_email') then v_email else null end
  ));
end;
$fn$;

revoke all on function public.get_contact_visibility(uuid) from public, anon;
grant execute on function public.get_contact_visibility(uuid) to authenticated;

-- Opted-in published briefs against the caller's own listings.
-- Security invoker: a draft or a hidden brief stays invisible.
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
as $fn$
  select distinct on (r.id)
    r.id,
    p.id,
    coalesce(ai.public_name, pr.display_name),
    r.city,
    r.localities,
    r.budget_min_inr,
    r.budget_max_inr,
    array_to_string(coalesce(r.room_type, '{}'::text[]), ', '),
    r.seeker_kind,
    r.about_me,
    array_to_string(coalesce(r.profession, '{}'::text[]), ', '),
    scored.match_percent
  from public.properties as p
  join public.listing_requirements as r
    on r.status = 'published'
   and r.discoverable
   and r.user_id <> auth.uid()
  left join public.profiles as pr
    on pr.user_id = r.user_id
  left join public.account_identity as ai
    on ai.user_id = r.user_id
  cross join lateral (
    select public.requirement_listing_match(p.id, r.id) as match_percent
  ) as scored
  where p.host_user_id = auth.uid()
    and p.status in ('published', 'draft')
  order by r.id, scored.match_percent desc, p.id;
$fn$;

revoke all on function public.seekers_for_my_listings() from public, anon;
grant execute on function public.seekers_for_my_listings() to authenticated;

revoke all on function public.record_kyc_consent(text) from public, anon;
revoke all on function public.delete_my_verification() from public, anon;
grant execute on function public.record_kyc_consent(text) to authenticated, service_role;
grant execute on function public.delete_my_verification() to authenticated, service_role;

commit;
