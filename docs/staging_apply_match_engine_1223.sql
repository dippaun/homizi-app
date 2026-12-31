-- STAGING: paste into the Supabase SQL editor. Idempotent (create or replace only),
-- same text as supabase/migrations/20261223130000_match_accuracy_engine.sql.
-- Needs private.city_key and private.ist_today (already on staging since 14-19 Dec).
-- Match accuracy (engine): home fit (flat_fit) and deck order (deck_rank).
-- The match % is the product's USP, so it must be exact, explainable and
-- the same number on every screen. Model: docs/matching_engine.md.
--
-- Fixes (each has a pgTAP check in supabase/tests/S70_match_accuracy_engine.sql):
-- 1. Too little data: a home compared on fewer than three answered factors
--    (and no must-have clash) returns no % (band 'unknown', "Not enough
--    answers") instead of a confident 100% from one factor; public.flat_fit
--    no longer turns a missing score into 0% 'low'.
-- 2. Move-in: a tenant's move-in date (or a home's available-from date)
--    already in the past now means "today" (India time), so a tenant who
--    set a date months ago is not marked late for every home.
-- 3. Location: "same city" credit (0.4) reads the city the same way the
--    city gate does (search city, else account city; "Pune, Maharashtra" =
--    "Pune"), so a home the gate keeps is never 0 for location.
-- 4. Room type: a shared-room seeker fits a shared bedroom in any room post
--    and a flatmate seeker fits every room post (room_in_2/3/4bhk were 0).
-- 5. Gender: a women-only home and a tenant who never said their gender is
--    unknown (gap), not a clash that caps the score at 49.
-- 6. Amenities: "Power backup" and "power_backup" are the same amenity.
-- 7. deck_rank orders homes by the SAME % the card shows. Two-way fit,
--    learned weights and host activity only break ties; before, a 75% home
--    could sit above an 80% one.
-- Unchanged: weights, must-have rule (credit under 0.5 caps at 49), other
-- city = 0%, rounding, the flatmate and seeker branches of deck_rank.

begin;

CREATE OR REPLACE FUNCTION private.flat_fit_as(p_me uuid, p_listing_ids uuid[])
 RETURNS TABLE(listing_id uuid, score integer, band text, estimated boolean, misses_must boolean, factors jsonb)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := p_me;
  t  public.role_tenant;
  l  public.role_tenant_lifestyle;
  ai public.account_identity;
  o  public.account_offices;
  rk text[];
  mu text[];
  p  record;
  bd int;
  r  jsonb;
  fx jsonb;
  park text;
  -- the tenant's own day, not the server's (UTC) day
  today date := private.ist_today();
  my_city text;
  answered int;
begin
  if me is null then return; end if;
  select * into t from public.role_tenant where user_id = me;
  if t.user_id is null then return; end if;
  select * into l  from public.role_tenant_lifestyle where user_id = me;
  select * into ai from public.account_identity where user_id = me;
  -- the same city rule public.flat_fit gates on: search city, else account city
  my_city := coalesce(private.city_key(t.search_city), private.city_key(ai.current_city), '');
  select * into o  from public.account_offices where user_id = me
    order by is_primary desc, updated_at desc limit 1;
  select coalesce(m.ranked, '{}'), coalesce(m.must_have, '{}') into rk, mu
    from public.match_preferences m where m.user_id = me and m.side = 'tenant';
  rk := coalesce(rk, array['budget','location','commute','move_in','property_type',
                           'furnishing','bhk','food','pets']);
  mu := coalesce(mu, '{}');

  for p in
    select pr.* from public.properties pr
     where pr.id = any(p_listing_ids)
       and (pr.status = 'published' or pr.host_user_id = me)
  loop
    select nullif(regexp_replace(f.value, '\D', '', 'g'), '')::int into bd
      from public.property_features f
     where f.property_id = p.id and f.feature_key = 'bedrooms';

    park := null;
    select nullif(btrim(f.value), '') into park
      from public.property_features f
     where f.property_id = p.id and f.feature_key = 'wizard:parking'
     limit 1;

    fx := jsonb_build_array(
      -- budget: rent + maintenance against the tenant's minimum and maximum
      jsonb_build_object('key','budget','must','budget' = any(mu),
        'mine', jsonb_build_array(t.budget_min_inr, t.budget_max_inr),
        'theirs', p.rent_inr + p.maintenance_inr,
        'credit', case when t.budget_max_inr is null then null
                       -- cheaper than asked is good news: no penalty for being under budget
                       when p.rent_inr + p.maintenance_inr <= t.budget_max_inr then 1
                       when p.rent_inr + p.maintenance_inr <= t.budget_max_inr * 1.10 then 0.5
                       when p.rent_inr + p.maintenance_inr <= t.budget_max_inr * 1.20 then 0.2
                       else 0 end),
      -- location: preferred area > same city > other city
      jsonb_build_object('key','location','must','location' = any(mu),
        'mine', to_jsonb(t.preferred_localities), 'theirs', p.locality,
        'credit', case when cardinality(t.preferred_localities) = 0 then null
                       when lower(btrim(p.locality)) = any(
                              array(select lower(btrim(x)) from unnest(t.preferred_localities) x)) then 1
                       -- same city, written the same way the city gate reads it
                       when my_city <> ''
                        and private.city_key(p.city) = my_city then 0.4
                       else 0 end),
      -- commute: straight-line estimate from the primary office
      jsonb_build_object('key','commute','must','commute' = any(mu),
        'mine', o.max_commute_minutes,
        'theirs', case when o.latitude is not null and p.approx_latitude is not null then
                    private.commute_minutes(private.km(o.latitude, o.longitude,
                      p.approx_latitude::float8, p.approx_longitude::float8), o.transport_mode) end,
        'credit', case when o.latitude is null or p.approx_latitude is null then null
                       when private.commute_minutes(private.km(o.latitude, o.longitude,
                              p.approx_latitude::float8, p.approx_longitude::float8), o.transport_mode)
                            <= o.max_commute_minutes then 1
                       when private.commute_minutes(private.km(o.latitude, o.longitude,
                              p.approx_latitude::float8, p.approx_longitude::float8), o.transport_mode)
                            <= o.max_commute_minutes + 15 then 0.5
                       else 0 end),
      -- move-in: available on time, with the tenant's flexibility
      jsonb_build_object('key','move_in','must','move_in' = any(mu),
        'mine', t.move_in_date, 'theirs', p.available_from,
        'credit', case when t.move_in_date is null then null
                       -- the home never answered its available-from date: leave it out
                       when p.available_from is null then null
                       -- a date already past means "now" on either side
                       when greatest(p.available_from, today) - greatest(t.move_in_date, today)
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end then 1
                       -- a date already past means "now" on either side
                       when greatest(p.available_from, today) - greatest(t.move_in_date, today)
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end + 15 then 0.5
                       else 0 end),
      -- kind of home
      jsonb_build_object('key','property_type','must','property_type' = any(mu),
        'mine', to_jsonb(t.looking_for), 'theirs', case
          when 'private_room' = any(t.looking_for)
           and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
          then case p.bedroom_privacy when 'private' then to_jsonb('Private bedroom'::text)
                                      when 'shared' then to_jsonb('Shared bedroom'::text)
                                      else to_jsonb('Not answered'::text) end
          else to_jsonb(p.property_type) end,
        'credit', case when cardinality(t.looking_for) = 0 then null
                       when ('entire_home' = any(t.looking_for)
                              and p.property_type::text in ('apartment','independent_house','villa','studio'))
                         or ('private_room' = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
                              and p.bedroom_privacy = 'private')
                         -- a shared bedroom in any room post, not only a "shared_room" post
                         or ('shared_room'  = any(t.looking_for)
                              and (p.property_type::text = 'shared_room'
                                   or (p.property_type::text in ('private_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
                                       and p.bedroom_privacy = 'shared')))
                         or ('pg'           = any(t.looking_for) and p.property_type::text = 'pg')
                         -- a flatmate seeker fits every room in a shared flat
                         or ('flatmate'     = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')) then 1
                       -- a room post that never answered "Private bedroom or
                       -- shared bedroom?" is a gap for a room seeker
                       when ('private_room' = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
                              and p.bedroom_privacy is null) then null
                       when ('shared_room' = any(t.looking_for)
                              and p.property_type::text in ('room_in_2bhk','room_in_3bhk','room_in_4bhk')
                              and p.bedroom_privacy is null) then null
                       else 0 end),
      -- BHK: whole homes only
      jsonb_build_object('key','bhk','must','bhk' = any(mu),
        'mine', to_jsonb(t.bhk_preference), 'theirs', case when p.property_type::text = 'studio' then 0 else bd end,
        'credit', case when cardinality(t.bhk_preference) = 0
                         or p.property_type::text not in ('apartment','independent_house','villa','studio')
                         or (bd is null and p.property_type::text <> 'studio') then null
                       when (case when p.property_type::text = 'studio' then 0 else least(bd, 4) end)
                            = any(array(select case x when '1rk' then 0 when '1bhk' then 1 when '2bhk' then 2
                                                      when '3bhk' then 3 else 4 end
                                          from unnest(t.bhk_preference) x)) then 1
                       -- one room bigger than asked still fits everyone: most of the credit
                       when exists (select 1 from unnest(t.bhk_preference) x
                                     where (case when p.property_type::text = 'studio' then 0 else least(bd, 4) end)
                                           - (case x when '1rk' then 0 when '1bhk' then 1 when '2bhk' then 2
                                                     when '3bhk' then 3 else 4 end) = 1)
                         then 0.75
                       -- one room smaller is a squeeze
                       when exists (select 1 from unnest(t.bhk_preference) x
                                     where (case x when '1rk' then 0 when '1bhk' then 1 when '2bhk' then 2
                                                  when '3bhk' then 3 else 4 end)
                                           - (case when p.property_type::text = 'studio' then 0 else least(bd, 4) end) = 1)
                         then 0.4
                       else 0 end),
      -- furnishing: exact or more furnished than asked = full; one step
      -- less = half; an unfurnished seeker offered furniture = most
      jsonb_build_object('key','furnishing','must','furnishing' = any(mu),
        'mine', to_jsonb(t.furnishing_preference), 'theirs', p.furnishing,
        'credit', case when cardinality(t.furnishing_preference) = 0 or p.furnishing is null then null
                       when p.furnishing::text = any(t.furnishing_preference) then 1
                       when (case p.furnishing::text when 'furnished' then 2 when 'semi_furnished' then 1 else 0 end)
                            > (select max(case x when 'furnished' then 2 when 'semi_furnished' then 1 else 0 end)
                                 from unnest(t.furnishing_preference) x)
                         then case when 'unfurnished' = any(t.furnishing_preference)
                                    and cardinality(t.furnishing_preference) = 1 then 0.75 else 1 end
                       when (select max(case x when 'furnished' then 2 when 'semi_furnished' then 1 else 0 end)
                               from unnest(t.furnishing_preference) x)
                            - (case p.furnishing::text when 'furnished' then 2 when 'semi_furnished' then 1 else 0 end) = 1
                         then 0.5
                       else 0 end),
      -- food: only a non-veg eater needs "non-veg allowed"
      jsonb_build_object('key','food','must','food' = any(mu),
        'mine', l.food, 'theirs', p.non_veg_allowed,
        'credit', case when l.food is null or l.food = 'undisclosed' then null
                       when l.food = 'non_veg' then case when coalesce(p.non_veg_allowed, false) then 1 else 0 end
                       else 1 end),
      -- pets: only a pet owner needs "pets allowed"
      jsonb_build_object('key','pets','must','pets' = any(mu),
        'mine', t.pets, 'theirs', p.pets_allowed,
        'credit', case when t.pets is null then null
                       when t.pets in ('dog','cat','other') then case when coalesce(p.pets_allowed, false) then 1 else 0 end
                       else 1 end),
      -- household: the listing's own rule; always a must
      jsonb_build_object('key','household','must', true,
        'mine', t.household_type, 'theirs', to_jsonb(p.preferred_tenants),
        'credit', case when cardinality(p.preferred_tenants) = 0 or 'any' = any(p.preferred_tenants) then null
                       when t.household_type is null then null
                       when ('family' = any(p.preferred_tenants) and t.household_type in ('couple','family'))
                         or ('bachelors' = any(p.preferred_tenants) and t.household_type in ('single','friends_group'))
                         or ('female' = any(p.preferred_tenants) and ai.gender = 'woman'
                              and t.household_type in ('single','friends_group')) then 1
                       -- a women-only home and a tenant who never said their gender: unknown, not a clash
                       when 'female' = any(p.preferred_tenants)
                        and t.household_type in ('single','friends_group')
                        and coalesce(ai.gender, 'undisclosed') = 'undisclosed' then null
                       else 0 end),
      -- amenities: share of wanted amenities the home has
      jsonb_build_object('key','amenities','must','amenities' = any(mu),
        'mine', to_jsonb(t.wanted_amenities),
        'credit', case when cardinality(t.wanted_amenities) = 0 then null
                       -- the home never answered its amenities: leave it out
                       when not exists (select 1 from public.property_features af
                                         where af.property_id = p.id
                                           and af.feature_key like 'amenity:%') then null
                       else (select count(*) from public.property_features f
                              where f.property_id = p.id
                                and f.feature_key = any(array(select 'amenity:' || lower(regexp_replace(btrim(x), '[\s-]+', '_', 'g'))
                                                                from unnest(t.wanted_amenities) x)))::numeric
                            / cardinality(t.wanted_amenities) end),
      -- parking: a car spot also takes a bike. "None" needs nothing.
      -- Left out of the score when either side has not answered.
      jsonb_build_object('key','parking','must', false,
        'mine', t.parking_pref, 'theirs', park,
        'credit', case
          when t.parking_pref is null or t.parking_pref = 'none' or park is null then null
          when t.parking_pref = park then 1
          when t.parking_pref = 'bike' and park in ('car','both') then 1
          when t.parking_pref = 'car' and park = 'both' then 1
          when t.parking_pref = 'both' and park = 'car' then 0.6
          when t.parking_pref = 'both' and park = 'bike' then 0.3
          else 0 end),
      -- verified: only scored when the tenant ranked it
      jsonb_build_object('key','verified','must','verified' = any(mu),
        'theirs', p.listing_verified,
        'credit', case when not ('verified' = any(rk)) then null
                       when coalesce(p.listing_verified, false) then 1 else 0 end)
    );

    -- add weights from the tenant's own ranking
    fx := (select jsonb_agg(e || jsonb_build_object('weight', private.fit_weight(rk, e->>'key') * private.learned_multiplier(me, 'tenant', e->>'key'),
                                                       'learned', private.learned_multiplier(me, 'tenant', e->>'key')))
             from jsonb_array_elements(fx) e);
    r := private.fit_result(fx, o.id is not null and o.place_id is null);

    -- Too little to compare: fewer than three answered factors and no
    -- must-have clash gives no number ("Not enough answers"), never a
    -- confident 100% from one factor.
    answered := (select count(*) from jsonb_array_elements(r->'factors') e
                  where jsonb_typeof(e->'credit') = 'number');

    listing_id  := p.id;
    misses_must := (r->>'misses_must')::boolean;
    if answered < 3 and not coalesce(misses_must, false) then
      score     := null;
      band      := 'unknown';
      estimated := true;
    else
      score     := (r->>'score')::int;
      band      := r->>'band';
      estimated := (r->>'estimated')::boolean;
    end if;
    factors     := r->'factors';
    return next;
  end loop;
end;
$function$;

revoke all on function private.flat_fit_as(uuid, uuid[]) from public, anon, authenticated;

create or replace function public.flat_fit(p_listing_ids uuid[])
 returns table(listing_id uuid, score integer, band text, estimated boolean, misses_must boolean, factors jsonb)
 language sql
 stable security definer
 set search_path to ''
as $function$
  -- A home in another city than my search city scores 0% (HOM-92). A home
  -- with too little to compare keeps a null % and band 'unknown', which the
  -- app shows as "Not enough answers", never as 0%.
  with me as (
    select coalesce(private.city_key(t.search_city), private.city_key(ai.current_city), '') as city
      from (select auth.uid() as u) x
      left join public.role_tenant t on t.user_id = x.u
      left join public.account_identity ai on ai.user_id = x.u
  )
  select f.listing_id,
         case when other_city then 0 else f.score end,
         case when other_city then 'low' else coalesce(f.band, 'unknown') end,
         case when other_city then false else f.estimated end,
         case when other_city then false else f.misses_must end,
         f.factors
    from private.flat_fit_as(auth.uid(), p_listing_ids) f
    left join public.properties p on p.id = f.listing_id
    cross join me
    cross join lateral (select (me.city <> '' and private.city_key(p.city) is not null
                                and private.city_key(p.city) <> me.city) as other_city) oc;
$function$;

revoke all on function public.flat_fit(uuid[]) from public, anon;
grant execute on function public.flat_fit(uuid[]) to authenticated;

create or replace function public.deck_rank(p_kind text, p_ids uuid[])
returns table (id uuid, rank_key integer, visible boolean, active text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_ids uuid[] := coalesce(p_ids[1:300], '{}'::uuid[]);
begin
  if v_me is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if p_kind = 'listing' then
    -- Homes are ordered by the SAME fit % the card shows (flat_fit.score).
    -- Tie-breakers, in order, only between homes with the same %:
    --   1. two-way fit (the home's own rules vs the seeker), higher first;
    --   2. learned rank weight from the seeker's likes and passes (0.5..1.5);
    --   3. host activity: active today, then this week.
    -- "Not enough answers" (null %) comes after every scored home.
    -- rank_key = (score + 1) * 10^7 + two_way * 10^4 + weight*100 * 10 + activity
    return query
    with fit as (
      select f.listing_id, f.score, private.mutual_from(f.score, f.factors) as mutual
      from public.flat_fit(v_ids) f
    )
    select pr.id,
           ((coalesce(fit.score, -1) + 1) * 10000000
             + coalesce(fit.mutual, 0) * 10000
             + least(round(100 * private.rank_weight(v_me, pr.id)), 999)::integer * 10
             + case coalesce(private.activity_bonus(pr.host_user_id), 0)
                 when 60 then 2 when 30 then 1 else 0 end)::integer,
           (pr.host_user_id = v_me or private.listing_quality_ok(pr.id)),
           case
             when private.activity_bonus(pr.host_user_id) = 60 then 'today'
             when private.activity_bonus(pr.host_user_id) = 30 then 'week'
           end
    from public.properties pr
    left join fit on fit.listing_id = pr.id
    where pr.id = any (v_ids);
  elsif p_kind in ('flatmate', 'seeker') then
    return query
    with fit as (
      select f.user_id,
             case when f.score = 0 then 0
                  when f.misses_must then least(coalesce(least(f.my_side, f.their_side), f.my_side, f.their_side), 49)
                  else coalesce(least(f.my_side, f.their_side), f.my_side, f.their_side, f.score)
             end as mutual
      from public.flatmate_fit(v_ids) f
      where p_kind = 'flatmate'
      union all
      select s.user_id,
             coalesce(private.mutual_fit(v_me, s.user_id, 'seeker'), s.score) as mutual
      from public.seeker_fit_for_host(v_ids) s
      where p_kind = 'seeker'
    )
    select p.user_id,
           (coalesce(fit.mutual, -1) * 10 + coalesce(private.activity_bonus(p.user_id), 0))::integer,
           (coalesce(private.last_seen(p.user_id) > now() - interval '30 days', true)
             and private.person_quality_ok(p.user_id)),
           case
             when p.last_active_at > now() - interval '1 day' then 'today'
             when p.last_active_at > now() - interval '7 days' then 'week'
           end
    from public.profiles p
    left join fit on fit.user_id = p.user_id
    where p.user_id = any (v_ids);
  else
    raise exception 'Unknown deck kind.' using errcode = '22023';
  end if;
end;
$$;

revoke all on function public.deck_rank(text, uuid[]) from public, anon;
grant execute on function public.deck_rank(text, uuid[]) to authenticated;

commit;
