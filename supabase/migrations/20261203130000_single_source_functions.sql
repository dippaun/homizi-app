-- Single source, step 3. Not applied by the app change that adds this file.
--
-- Repoints the profile readers at the central tables and drops the
-- zz_regen_sync triggers that copy old rows back over newer central rows.
-- list_roommate_seekers and seekers_for_my_listings are based on the repo
-- signatures (the live database differs). Return columns stay the ones the
-- app reads. Scores come from the answered-only compatibility function.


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
    'score', (public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer
  ) order by (public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer desc nulls last), '[]'::jsonb)
  from public.roommate_card c
  where auth.uid() is not null
    and c.user_id <> auth.uid()
    and (p_gender is null or c.gender = p_gender)
    and lower(btrim(coalesce(c.city, ''))) = lower(btrim(coalesce(
      (select rt.search_city from public.role_tenant rt where rt.user_id = auth.uid()),
      (select ai.current_city from public.account_identity ai where ai.user_id = auth.uid()),
      ''
    )))
    and btrim(coalesce(c.city, '')) <> '';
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
    public.requirement_listing_match(p.id, rt.user_id)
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

-- _roommate_compatibility_detail keeps the answered-only rules from 20261203093937.
-- Its only profile read was private.roommate_card_row, which now uses role_tenant,
-- role_tenant_lifestyle and account_identity. Blank answers stay blank.
create or replace function private.roommate_card_row(p_uid uuid)
returns public.roommate_profiles
language plpgsql stable security definer set search_path = '' as $f$
declare
  c   public.roommate_profiles;
  t   public.role_tenant;
  l   public.role_tenant_lifestyle;
  ai  public.account_identity;
  v   text;
begin
  select * into t from public.role_tenant where user_id = p_uid;
  if t.user_id is null then
    return c;
  end if;
  select * into l from public.role_tenant_lifestyle where user_id = p_uid;
  select * into ai from public.account_identity where user_id = p_uid;

  c.user_id           := p_uid;
  c.discoverable      := coalesce(t.discoverable_as_flatmate, false);
  c.open_to_flatmates := coalesce(t.discoverable_as_flatmate, false);
  c.seeking_role      := coalesce(t.roommate_seeking_role, 'roommate');
  c.city              := coalesce(nullif(btrim(t.search_city), ''), '');
  c.localities        := coalesce(nullif(t.preferred_localities, '{}'), '{}');
  c.budget_min_inr := t.budget_min_inr;
  c.budget_max_inr := t.budget_max_inr;
  c.move_in_date      := t.move_in_date;
  c.gender            := private.legacy_lifestyle_code('gender', ai.gender);
  c.gender_preference := l.flatmate_gender_pref;
  c.occupancy         := l.flatmate_occupancy;

  v := private.legacy_lifestyle_code('food', l.food);
  c.food := case when v is not null then array[v] else null end;
  c.food_dealbreaker := coalesce(l.food_dealbreaker, false);
  v := private.legacy_lifestyle_code('smoking', l.smoking);
  c.smoking := case when v is not null then array[v] else null end;
  c.smoking_dealbreaker := coalesce(l.smoking_dealbreaker, false);
  v := case when l.pets_welcome then 'ok'
            when t.pets in ('dog','cat','other') then 'has'
            when t.pets = 'none' then 'none' end;
  c.pets := case when v is not null then array[v] else null end;
  c.pets_dealbreaker := coalesce(l.pets_dealbreaker, false);
  v := private.legacy_lifestyle_code('sleep', l.sleep_schedule);
  c.sleep := case when v is not null then array[v] else null end;
  c.cleanliness := l.cleanliness;
  v := private.legacy_lifestyle_code('social', l.social_style);
  c.social := case when v is not null then array[v] else null end;
  c.wfh := private.legacy_lifestyle_code('wfh', l.work_from_home);
  v := private.legacy_lifestyle_code('cooking', l.cooking);
  c.cooking := case when v is not null then array[v] else null end;
  v := private.legacy_lifestyle_code('guests', l.guests);
  c.guests := case when v is not null then array[v] else null end;
  c.languages := coalesce(
    nullif(array(select private.legacy_lifestyle_code('language', x)
                 from unnest(ai.languages) with ordinality as u(x, n) order by n), '{}'),
    '{}', '{}');
  c.hobbies  := coalesce(nullif(l.hobbies, '{}'), '{}');
  c.thoughts := coalesce(l.flatmate_note, '', '');
  c.age := coalesce(
    case when ai.date_of_birth is not null
         then extract(year from age(current_date, ai.date_of_birth))::int end,
    null);
  c.updated_at := t.updated_at;
  return c;
end;
$f$;

create or replace function public.create_interest(
  p_target_type public.interest_target_type,
  p_target_id uuid,
  p_action public.interest_action
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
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
    select rt.user_id, true, true
      into v_owner, v_visible, v_found
    from public.role_tenant rt
    join public.account_roles ar
      on ar.user_id = rt.user_id and ar.role = 'tenant' and ar.status = 'active'
    where rt.user_id = p_target_id;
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
$$;
create or replace function public.requirement_listing_match(
  listing_id uuid,
  requirement_id uuid
) returns integer
language plpgsql
stable
security invoker
set search_path = public
as $$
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
    rt.search_city,
    rt.preferred_localities,
    rt.budget_min_inr,
    rt.budget_max_inr,
    rt.looking_for || rt.bhk_preference,
    rt.looking_for,
    rt.furnishing_preference,
    '{}'::text[],
    rt.move_in_date
  into r
  from public.role_tenant rt
  where rt.user_id = requirement_id
     or (
       rt.user_id = auth.uid()
       and not exists (
         select 1 from public.role_tenant known where known.user_id = requirement_id
       )
     );
  if not found then
    return 0;
  end if;

  if btrim(coalesce(l.city, '')) <> ''
     and btrim(coalesce(r.city, '')) <> ''
     and lower(btrim(l.city)) = lower(btrim(r.city)) then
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
$$;
create or replace function public.profile_activity()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_saved_count integer;
  v_request_count integer;
  v_visit_count integer;
  v_match_count integer;
  v_viewed_available boolean := false;
  v_viewed_count integer := 0;
  v_saved jsonb := '[]'::jsonb;
  v_viewed jsonb := '[]'::jsonb;
  v_requests jsonb := '[]'::jsonb;
  v_visits jsonb := '[]'::jsonb;
  v_matches jsonb := '[]'::jsonb;
  v_user_col text;
begin
  if v_uid is null then
    raise exception 'Sign in before opening your profile.';
  end if;

  select count(*)::int into v_saved_count
  from public.interests
  where actor_user_id = v_uid
    and action = 'save';

  select coalesce(jsonb_agg(jsonb_build_object(
    'title', s.title,
    'locality', s.locality,
    'city', s.city
  )), '[]'::jsonb)
  into v_saved
  from (
    select p.title, p.locality, p.city
    from public.interests i
    join public.properties p on p.id = i.target_id
    where i.actor_user_id = v_uid
      and i.action = 'save'
      and i.target_type = 'property'
    order by i.updated_at desc
    limit 8
  ) s;

  select count(*)::int into v_request_count
  from public.role_tenant
  where user_id = v_uid;

  select coalesce(jsonb_agg(jsonb_build_object(
    'city', r.city,
    'budget_min_inr', r.budget_min_inr,
    'budget_max_inr', r.budget_max_inr
  )), '[]'::jsonb)
  into v_requests
  from (
    select search_city as city, budget_min_inr, budget_max_inr
    from public.role_tenant
    where user_id = v_uid
    order by updated_at desc
    limit 8
  ) r;

  select count(*)::int into v_visit_count
  from public.visit_requests vr
  join public.matches m on m.id = vr.match_id
  where v_uid in (m.participant_a, m.participant_b);

  select coalesce(jsonb_agg(jsonb_build_object(
    'status', v.status,
    'on', v.on_day
  )), '[]'::jsonb)
  into v_visits
  from (
    select vr.status::text as status, vr.created_at::date as on_day
    from public.visit_requests vr
    join public.matches m on m.id = vr.match_id
    where v_uid in (m.participant_a, m.participant_b)
    order by vr.created_at desc
    limit 8
  ) v;

  select count(*)::int into v_match_count
  from public.matches
  where status = 'active'
    and v_uid in (participant_a, participant_b);

  select coalesce(jsonb_agg(jsonb_build_object('name', x.name)), '[]'::jsonb)
  into v_matches
  from (
    select coalesce(nullif(btrim(ai.public_name), ''), 'Match') as name
    from public.matches m
    left join public.account_identity ai
      on ai.user_id = case
        when m.participant_a = v_uid then m.participant_b
        else m.participant_a
      end
    where m.status = 'active'
      and v_uid in (m.participant_a, m.participant_b)
    order by m.created_at desc
    limit 8
  ) x;

  if to_regclass('public.listing_views') is not null then
    select c.column_name into v_user_col
    from information_schema.columns c
    where c.table_schema = 'public'
      and c.table_name = 'listing_views'
      and c.column_name in ('user_id', 'viewer_user_id', 'viewer_id')
    order by case c.column_name
      when 'user_id' then 1
      when 'viewer_user_id' then 2
      else 3
    end
    limit 1;

    if v_user_col is not null
       and exists (
         select 1
         from information_schema.columns
         where table_schema = 'public'
           and table_name = 'listing_views'
           and column_name = 'property_id'
       ) then
      begin
        execute format(
          'select count(*)::int from public.listing_views where %I = $1',
          v_user_col
        ) into v_viewed_count using v_uid;

        execute format(
          'select coalesce(jsonb_agg(jsonb_build_object('
          || '''title'', x.title, ''locality'', x.locality, ''city'', x.city'
          || ')), ''[]''::jsonb) from ('
          || 'select p.title, p.locality, p.city '
          || 'from public.listing_views lv '
          || 'join public.properties p on p.id = lv.property_id '
          || 'where lv.%I = $1 limit 8) x',
          v_user_col
        ) into v_viewed using v_uid;
        v_viewed_available := true;
      exception
        when others then
          v_viewed_available := false;
          v_viewed_count := 0;
          v_viewed := '[]'::jsonb;
      end;
    end if;
  end if;

  return jsonb_build_object(
    'saved_count', v_saved_count,
    'viewed_available', v_viewed_available,
    'viewed_count', case when v_viewed_available then v_viewed_count else null end,
    'request_count', v_request_count,
    'visit_count', v_visit_count,
    'match_count', v_match_count,
    'saved', v_saved,
    'viewed', v_viewed,
    'requests', v_requests,
    'visits', v_visits,
    'matches', v_matches
  );
end;
$$;
create or replace function public.delete_own_account()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_storage_removed boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  if to_regclass('storage.objects') is not null then
    begin
      -- storage.protect_delete blocks SQL deletes unless this setting is on.
      perform set_config('storage.allow_delete_query', 'true', true);
      delete from storage.objects
      where bucket_id = 'listing-photos'
        and split_part(name, '/', 1) = v_uid::text;
      v_storage_removed := true;
    exception
      when insufficient_privilege or undefined_table then
        v_storage_removed := false;
    end;
  end if;

  delete from public.reports
  where reporter_id = v_uid
     or target_id = v_uid
     or target_id in (
       select id from public.properties where host_user_id = v_uid
     )
     or target_id = v_uid
     or target_id in (
       select m.id
       from public.messages m
       join public.conversations c on c.id = m.conversation_id
       join public.matches mt on mt.id = c.match_id
       where mt.participant_a = v_uid or mt.participant_b = v_uid
     );

  delete from public.notifications
  where user_id <> v_uid
    and payload_minimal ->> 'match_id' in (
      select id::text
      from public.matches
      where participant_a = v_uid or participant_b = v_uid
    );

  delete from public.interests
  where (
    target_type = 'user' and target_id = v_uid
  ) or (
    target_type = 'property'
    and target_id in (select id from public.properties where host_user_id = v_uid)
  ) or (
    target_type = 'listing_requirement'
    and target_id = v_uid
  );

  delete from public.matches
  where participant_a = v_uid or participant_b = v_uid;

  delete from public.properties
  where host_user_id = v_uid;

  delete from auth.users
  where id = v_uid;

  return jsonb_build_object('ok', true, 'storage_removed', v_storage_removed);
end;
$$;
create or replace function public.staging_create_test_user(p_email text)
returns uuid
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_uid uuid;
  v_existing uuid;
  v_instance uuid;
  v_password text;
  v_today integer;
  cols text[] := array['id'];
  vals text[];
  colname text;
  token_cols text[] := array[
    'confirmation_token',
    'recovery_token',
    'email_change',
    'email_change_token',
    'email_change_token_new',
    'email_change_token_current',
    'reauthentication_token',
    'phone_change',
    'phone_change_token'
  ];
  id_cols text[];
  id_vals text[];
begin
  if v_email !~ '^qa\+[a-z0-9-]{1,32}@homizi\.in$'
     and v_email !~ '^test[1-9][0-9]{0,3}@homizi\.in$' then
    raise exception 'That email is not a staging test mailbox.'
      using errcode = '22023';
  end if;

  if not exists (
    select 1
    from public.staging_flags
    where key = 'test_accounts_enabled'
      and enabled is true
  ) then
    raise exception 'Staging test accounts are off.'
      using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(841019, hashtext(v_email));

  select id
  into v_existing
  from auth.users
  where lower(email) = v_email
  limit 1;

  if v_existing is not null then
    return v_existing;
  end if;

  select value
  into v_password
  from private.staging_secrets
  where key = 'test_password';

  if v_password is null or btrim(v_password) = '' then
    raise exception 'The staging test password has not been set.'
      using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(841019, 50);

  select count(*)::integer
  into v_today
  from auth.users
  where (
      email ~ '^qa\+[a-z0-9-]{1,32}@homizi\.in$'
      or email ~ '^test[1-9][0-9]{0,3}@homizi\.in$'
    )
    and created_at >= (date_trunc('day', (now() at time zone 'utc')) at time zone 'utc');

  if v_today >= 50 then
    raise exception 'The daily staging test account limit was reached.'
      using errcode = '54000';
  end if;

  if to_regclass('auth.users') is null
     or to_regclass('auth.identities') is null then
    raise exception 'Auth tables are not available.'
      using errcode = '55000';
  end if;

  v_uid := gen_random_uuid();
  vals := array[quote_literal(v_uid) || '::uuid'];

  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'instance_id'
  ) then
    select instance_id
    into v_instance
    from auth.users
    where instance_id is not null
    limit 1;
    if v_instance is null then
      v_instance := '00000000-0000-0000-0000-000000000000';
    end if;
    cols := array_append(cols, 'instance_id');
    vals := array_append(vals, quote_literal(v_instance) || '::uuid');
  end if;

  cols := array_append(cols, 'email');
  vals := array_append(vals, quote_literal(v_email));

  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'aud'
  ) then
    cols := array_append(cols, 'aud');
    vals := array_append(vals, quote_literal('authenticated'));
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'role'
  ) then
    cols := array_append(cols, 'role');
    vals := array_append(vals, quote_literal('authenticated'));
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'encrypted_password'
  ) then
    cols := array_append(cols, 'encrypted_password');
    vals := array_append(
      vals,
      'extensions.crypt(' || quote_literal(v_password) || ', extensions.gen_salt(''bf''))'
    );
  else
    raise exception 'auth.users.encrypted_password is missing.'
      using errcode = '55000';
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'raw_app_meta_data'
  ) then
    cols := array_append(cols, 'raw_app_meta_data');
    vals := array_append(
      vals,
      quote_literal('{"provider":"email","providers":["email"]}') || '::jsonb'
    );
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'raw_user_meta_data'
  ) then
    cols := array_append(cols, 'raw_user_meta_data');
    vals := array_append(vals, quote_literal('{}') || '::jsonb');
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'email_confirmed_at'
  ) then
    raise exception 'auth.users.email_confirmed_at is missing.'
      using errcode = '55000';
  end if;

  foreach colname in array array['email_confirmed_at', 'created_at', 'updated_at']
  loop
    if exists (
      select 1 from information_schema.columns
      where table_schema = 'auth' and table_name = 'users'
        and column_name = colname and is_generated = 'NEVER'
    ) then
      cols := array_append(cols, colname);
      vals := array_append(vals, 'now()');
    end if;
  end loop;

  foreach colname in array token_cols
  loop
    if exists (
      select 1 from information_schema.columns
      where table_schema = 'auth' and table_name = 'users'
        and column_name = colname and is_generated = 'NEVER'
    ) then
      cols := array_append(cols, colname);
      vals := array_append(vals, quote_literal(''));
    end if;
  end loop;

  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users'
      and column_name = 'email_change_confirm_status' and is_generated = 'NEVER'
  ) then
    cols := array_append(cols, 'email_change_confirm_status');
    vals := array_append(vals, '0');
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'is_sso_user'
  ) then
    cols := array_append(cols, 'is_sso_user');
    vals := array_append(vals, 'false');
  end if;
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'users' and column_name = 'is_anonymous'
  ) then
    cols := array_append(cols, 'is_anonymous');
    vals := array_append(vals, 'false');
  end if;

  execute format(
    'insert into auth.users (%s) values (%s)',
    array_to_string(cols, ', '),
    array_to_string(vals, ', ')
  );

  id_cols := array['user_id', 'identity_data', 'provider', 'provider_id'];
  id_vals := array[
    quote_literal(v_uid) || '::uuid',
    quote_literal(jsonb_build_object(
      'sub', v_uid::text,
      'email', v_email,
      'email_verified', true
    )::text) || '::jsonb',
    quote_literal('email'),
    quote_literal(v_uid::text)
  ];

  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'identities'
      and column_name = 'id'
      and is_nullable = 'NO'
      and is_generated = 'NEVER'
      and column_default is null
  ) then
    id_cols := array_prepend('id', id_cols);
    id_vals := array_prepend('gen_random_uuid()', id_vals);
  end if;

  foreach colname in array array['created_at', 'updated_at', 'last_sign_in_at']
  loop
    if exists (
      select 1 from information_schema.columns
      where table_schema = 'auth' and table_name = 'identities'
        and column_name = colname and is_generated = 'NEVER'
    ) then
      id_cols := array_append(id_cols, colname);
      id_vals := array_append(id_vals, 'now()');
    end if;
  end loop;

  if exists (
    select 1 from information_schema.columns
    where table_schema = 'auth' and table_name = 'identities'
      and column_name = 'email'
      and is_generated = 'NEVER'
      and is_nullable = 'NO'
  ) then
    id_cols := array_append(id_cols, 'email');
    id_vals := array_append(id_vals, quote_literal(v_email));
  end if;

  execute format(
    'insert into auth.identities (%s) values (%s)',
    array_to_string(id_cols, ', '),
    array_to_string(id_vals, ', ')
  );

  if to_regclass('public.users') is not null then
    update public.users
    set primary_role = 'unset'
    where id = v_uid;
  end if;
  insert into public.account_identity (user_id)
  values (v_uid)
  on conflict (user_id) do nothing;
  insert into public.account_contacts (user_id, email)
  values (v_uid, v_email)
  on conflict (user_id) do nothing;

  return v_uid;
end;
$$;

create or replace function public.delete_my_verification()
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  delete from public.identity_checks where user_id = v_uid;
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.record_kyc_consent(p_document_kind text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_method public.kyc_method;
  v_row public.identity_checks;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_document_kind is null or p_document_kind not in ('digilocker', 'aadhaar_offline', 'pan') then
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
      status = case when public.identity_checks.status in ('pending','verified')
                    then public.identity_checks.status else 'pending' end,
      updated_at = now()
  returning * into v_row;
  return jsonb_build_object('ok', true, 'verification', jsonb_build_object(
    'verification_status', case v_row.status when 'verified' then 'verified' when 'pending' then 'pending' when 'failed' then 'rejected' else 'consent_given' end,
    'document_kind', p_document_kind,
    'aadhaar_status', case when v_row.status = 'verified' then 'verified' else 'not_started' end,
    'face_status', case when v_row.liveness_passed then 'verified' when v_row.status = 'pending' then 'in_progress' else 'not_started' end,
    'provider_reference', v_row.provider_ref,
    'masked_last4', v_row.id_last4,
    'started_at', v_row.updated_at
  ));
end;
$$;

create or replace function public.request_mock_verification()
returns public.verification_status
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'unauthenticated';
  end if;
  insert into public.identity_checks (user_id, status)
  values (v_uid, 'pending')
  on conflict (user_id) do update
  set status = case when public.identity_checks.status = 'verified' then public.identity_checks.status else 'pending' end,
      updated_at = now();
  return 'mock_pending';
end;
$$;

create or replace function public.list_property_interests(p_property_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_host uuid;
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  select host_user_id into v_host from public.properties where id = p_property_id;
  if v_host is null or v_host <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'not_owner');
  end if;
  select coalesce(jsonb_agg(to_jsonb(t)), '[]'::jsonb) into v_rows
  from (
    select distinct on (i.actor_user_id)
      i.actor_user_id as user_id,
      mp.public_name as display_name,
      mp.occupation_type as occupation,
      mp.about as public_bio,
      mp.avatar_path,
      mp.age::text as age_range,
      rt.budget_min_inr,
      rt.budget_max_inr,
      rt.move_in_date,
      array_remove(array[l.food, l.smoking, l.drinking, l.sleep_schedule, l.guests, l.cooking], null) as lifestyle
    from public.interests i
    join public.member_profile mp on mp.user_id = i.actor_user_id
    left join public.role_tenant rt on rt.user_id = i.actor_user_id
    left join public.role_tenant_lifestyle l on l.user_id = i.actor_user_id
    where i.target_type = 'property' and i.target_id = p_property_id and i.action = 'like' and i.actor_user_id <> v_uid
    order by i.actor_user_id, i.updated_at desc
  ) t;
  return jsonb_build_object('ok', true, 'tenants', v_rows);
end;
$$;

-- Triggers drop last, after every reader above uses the central tables.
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
