-- Fix two regressions from 20261203130000_single_source_functions:
--
-- 1. requirement_listing_match selected role_tenant columns into record r
--    without aliases, then read the old names (r.city, r.localities,
--    r.room_type, r.property_types, r.furnishing, r.amenities). That raised
--    42703 and broke seekers_for_my_listings.
--    Signature and return type are unchanged. Scoring is answered-only:
--    a blank answer is left out of both earned and max, never defaulted to
--    full points. Explicit 'any' / 'no_preference' still counts as an
--    answer. Percent = round(earned / max * 100), or 0 if no shared
--    answered factors (same rule as the roommate score).
--
-- 2. list_roommate_seekers dropped JSON keys the app still reads:
--    seeking_role, verified, aadhaar_verified, face_verified, likes_you.
--    Those keys are restored from central tables the way the pre-30000
--    live body did: role_tenant.roommate_seeking_role, identity_checks,
--    and interests. seeking_role is null when roommate_seeking_role is
--    unanswered; it is never defaulted to 'roommate'. Signature and
--    city/gender filters stay the same.

-- ---------------------------------------------------------------------------
-- requirement_listing_match
-- ---------------------------------------------------------------------------
create or replace function public.requirement_listing_match(
  listing_id uuid,
  requirement_id uuid
)
returns integer
language plpgsql
stable
set search_path = public
as $$
declare
  l record;
  r record;
  earned integer := 0;
  max_pts integer := 0;
  pt text;
  room text;
  rooms text[];
  furns text[];
  type_ok boolean := false;
  wanted text[];
  hits integer;
  total integer;
  has_city boolean;
  has_budget boolean;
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
    rt.search_city as city,
    rt.preferred_localities as localities,
    rt.budget_min_inr,
    rt.budget_max_inr,
    rt.looking_for || rt.bhk_preference as room_type,
    rt.looking_for as property_types,
    rt.furnishing_preference as furnishing,
    '{}'::text[] as amenities,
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

  -- City (25): both sides must have a city.
  has_city := btrim(coalesce(l.city, '')) <> ''
          and btrim(coalesce(r.city, '')) <> '';
  if has_city then
    max_pts := max_pts + 25;
    if lower(btrim(l.city)) = lower(btrim(r.city)) then
      earned := earned + 25;
    end if;
  end if;

  -- Locality (20): only when the seeker named at least one locality.
  if exists (
    select 1
    from unnest(coalesce(r.localities, '{}'::text[])) as loc
    where btrim(coalesce(loc, '')) <> ''
  ) then
    max_pts := max_pts + 20;
    if exists (
      select 1
      from unnest(r.localities) as loc
      where btrim(coalesce(loc, '')) <> ''
        and lower(btrim(loc)) = lower(btrim(coalesce(l.locality, '')))
    ) then
      earned := earned + 20;
    end if;
  end if;

  -- Budget (20): only when the listing has rent and the seeker set a bound.
  has_budget := l.rent_inr is not null
            and (r.budget_min_inr is not null or r.budget_max_inr is not null);
  if has_budget then
    max_pts := max_pts + 20;
    if r.budget_min_inr is not null
       and r.budget_max_inr is not null then
      if l.rent_inr >= r.budget_min_inr and l.rent_inr <= r.budget_max_inr then
        earned := earned + 20;
      elsif l.rent_inr >= round(r.budget_min_inr::numeric * 0.8)
        and l.rent_inr <= round(r.budget_max_inr::numeric * 1.2) then
        earned := earned + 10;
      end if;
    elsif r.budget_min_inr is not null then
      if l.rent_inr >= r.budget_min_inr then
        earned := earned + 20;
      elsif l.rent_inr >= round(r.budget_min_inr::numeric * 0.8) then
        earned := earned + 10;
      end if;
    else
      if l.rent_inr <= r.budget_max_inr then
        earned := earned + 20;
      elsif l.rent_inr <= round(r.budget_max_inr::numeric * 1.2) then
        earned := earned + 10;
      end if;
    end if;
  end if;

  -- Room / type (15): skip when the seeker left room_type blank.
  -- Explicit 'any' / 'no_preference' is an answer and scores full points.
  rooms := coalesce(r.room_type, '{}'::text[]);
  if exists (
    select 1 from unnest(rooms) as item where btrim(coalesce(item, '')) <> ''
  ) then
    max_pts := max_pts + 15;
    pt := l.property_type;
    if exists (
      select 1
      from unnest(rooms) as item
      where lower(btrim(item)) in ('any', 'no_preference')
    ) then
      type_ok := true;
    else
      foreach room in array rooms loop
        if btrim(coalesce(room, '')) = '' then
          continue;
        elsif room = 'private_room' then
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
          type_ok := pt = any (select item::text from unnest(coalesce(r.property_types, '{}'::text[])) as item);
        end if;
        exit when type_ok;
      end loop;
    end if;
    if type_ok then
      earned := earned + 15;
    end if;
  end if;

  -- Furnishing (10): skip when the seeker left it blank.
  furns := coalesce(r.furnishing, '{}'::text[]);
  if exists (
    select 1 from unnest(furns) as item where btrim(coalesce(item, '')) <> ''
  ) then
    max_pts := max_pts + 10;
    if exists (
      select 1
      from unnest(furns) as item
      where lower(btrim(item)) in ('any', 'no_preference')
         or lower(btrim(item)) = lower(btrim(coalesce(l.furnishing, '')))
    ) then
      earned := earned + 10;
    end if;
  end if;

  -- Amenities (5): skip when the seeker has no amenities (role_tenant
  -- currently has none, so this factor stays out until a real source exists).
  wanted := coalesce(r.amenities, '{}'::text[]);
  total := cardinality(wanted);
  if total > 0 then
    max_pts := max_pts + 5;
    select count(*)::integer into hits
    from unnest(wanted) as item
    where exists (
      select 1
      from public.property_features as feature
      where feature.property_id = listing_id
        and feature.feature_key = 'amenity:' || item
    );
    earned := earned + round((hits::numeric / total) * 5)::integer;
  end if;

  -- Move-in (5): only when both dates are set.
  if r.move_in_date is not null and l.available_from is not null then
    max_pts := max_pts + 5;
    if l.available_from <= r.move_in_date + 30 then
      earned := earned + 5;
    end if;
  end if;

  if max_pts = 0 then
    return 0;
  end if;
  return least(100, greatest(0, round(earned * 100.0 / max_pts)::integer));
end;
$$;

-- ---------------------------------------------------------------------------
-- list_roommate_seekers — restore keys the app still reads
-- ---------------------------------------------------------------------------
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

revoke all on function public.requirement_listing_match(uuid, uuid) from public, anon;
grant execute on function public.requirement_listing_match(uuid, uuid) to authenticated;

revoke all on function public.list_roommate_seekers(text, integer, integer, text, text, date) from public, anon;
grant execute on function public.list_roommate_seekers(text, integer, integer, text, text, date) to authenticated;
