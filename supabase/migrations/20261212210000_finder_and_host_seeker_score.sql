-- Roommate Finder lists every opted-in tenant, and hosts get a server
-- score for each seeker.
--
-- Approved by Deep:
--   "Yes, list every opted-in tenant in Roommate Finder"
--   "Yes, add the broker and owner to seeker score"
--
-- 1. private.roommate_card_src required 'flatmate' in role_tenant.looking_for
--    as well as discoverable_as_flatmate. A whole-home tenant who said "yes,
--    find me as a flatmate" was therefore never listed. The card now needs
--    only the tenant's own opt-in. Same-city, self-exclusion, blocks and the
--    status checks stay in list_roommate_seekers. A person with an active
--    pg_owner role is never listed.
-- 2. flat_fit scores homes for the signed-in tenant. Its body moves, unchanged,
--    into private.flat_fit_as(p_me, ...), and public.flat_fit calls it with
--    auth.uid(). Nothing about the formula, the weights or the learned
--    multipliers changes.
-- 3. public.seeker_fit_for_host(p_user_ids) runs that same engine with the
--    SEEKER as the tenant against the caller's own published homes in the
--    seeker's city, and returns the best one and which listing it is. There
--    is no new formula. Unanswered fields stay out of the score. No answers
--    are returned, only the score, band and listing.

begin;

-- ── 1. Roommate card ────────────────────────────────────────────────

create or replace view private.roommate_card_src as
 select m.user_id,
    m.public_name,
    m.avatar_path,
    m.age,
    m.gender,
    m.languages,
    m.id_verified,
    m.occupation_type,
    m.organisation_name,
    m.office_area,
    m.about,
    t.search_city as city,
    t.preferred_localities as localities,
    t.budget_min_inr,
    t.budget_max_inr,
    t.move_in_date,
    t.move_in_flexibility,
    t.stay_duration,
    t.has_place_to_share,
    m.lifestyle
   from private.member_profile_src m
     join public.role_tenant t on t.user_id = m.user_id
     join public.account_roles r
       on r.user_id = m.user_id
      and r.role = 'tenant'::public.registration_role
      and r.status = 'active'::public.role_registration_status
  where t.discoverable_as_flatmate is true
    and not exists (
      select 1
        from public.account_roles pg
       where pg.user_id = m.user_id
         and pg.role = 'pg_owner'::public.registration_role
         and pg.status = 'active'::public.role_registration_status
    );

-- ── 2. flat_fit for any tenant, same engine ─────────────────────────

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
begin
  if me is null then return; end if;
  select * into t from public.role_tenant where user_id = me;
  if t.user_id is null then return; end if;
  select * into l  from public.role_tenant_lifestyle where user_id = me;
  select * into ai from public.account_identity where user_id = me;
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
                       -- minimum: a home cheaper than the tenant's minimum is only a partial
                       when t.budget_min_inr is not null
                            and p.rent_inr + p.maintenance_inr < t.budget_min_inr then 0.5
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
                       when lower(btrim(p.city)) = lower(btrim(coalesce(t.search_city, ''))) then 0.4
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
                       when coalesce(p.available_from, current_date) - t.move_in_date
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end then 1
                       when coalesce(p.available_from, current_date) - t.move_in_date
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end + 15 then 0.5
                       else 0 end),
      -- kind of home
      jsonb_build_object('key','property_type','must','property_type' = any(mu),
        'mine', to_jsonb(t.looking_for), 'theirs', p.property_type,
        'credit', case when cardinality(t.looking_for) = 0 then null
                       when ('entire_home' = any(t.looking_for)
                              and p.property_type::text in ('apartment','independent_house','villa','studio'))
                         or ('private_room' = any(t.looking_for) and p.property_type::text = 'private_room')
                         or ('shared_room'  = any(t.looking_for) and p.property_type::text = 'shared_room')
                         or ('pg'           = any(t.looking_for) and p.property_type::text = 'pg')
                         or ('flatmate'     = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room')) then 1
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
                       when exists (select 1 from unnest(t.bhk_preference) x
                                     where abs((case x when '1rk' then 0 when '1bhk' then 1 when '2bhk' then 2
                                                       when '3bhk' then 3 else 4 end)
                                               - (case when p.property_type::text = 'studio' then 0 else least(bd, 4) end)) = 1)
                         then 0.5
                       else 0 end),
      -- furnishing: exact = full, one step away = half
      jsonb_build_object('key','furnishing','must','furnishing' = any(mu),
        'mine', to_jsonb(t.furnishing_preference), 'theirs', p.furnishing,
        'credit', case when cardinality(t.furnishing_preference) = 0 then null
                       when p.furnishing::text = any(t.furnishing_preference) then 1
                       when p.furnishing::text = 'semi_furnished'
                         or 'semi_furnished' = any(t.furnishing_preference) then 0.5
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
                       else 0 end),
      -- amenities: share of wanted amenities the home has
      jsonb_build_object('key','amenities','must','amenities' = any(mu),
        'mine', to_jsonb(t.wanted_amenities),
        'credit', case when cardinality(t.wanted_amenities) = 0 then null
                       else (select count(*) from public.property_features f
                              where f.property_id = p.id
                                and f.feature_key = any(array(select 'amenity:' || lower(btrim(x))
                                                                from unnest(t.wanted_amenities) x)))::numeric
                            / cardinality(t.wanted_amenities) end),
      -- parking: exact kind. Bike or car also matches a home with both.
      -- Left out of the score when either side has not answered.
      jsonb_build_object('key','parking','must', false,
        'mine', t.parking_pref, 'theirs', park,
        'credit', case
          when t.parking_pref is null or park is null then null
          when t.parking_pref = park then 1
          when park = 'both' and t.parking_pref in ('bike','car') then 1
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

    listing_id  := p.id;
    score       := (r->>'score')::int;
    band        := r->>'band';
    estimated   := (r->>'estimated')::boolean;
    misses_must := (r->>'misses_must')::boolean;
    factors     := r->'factors';
    return next;
  end loop;
end;
$function$;

revoke all on function private.flat_fit_as(uuid, uuid[]) from public, anon, authenticated;

create or replace function public.flat_fit(p_listing_ids uuid[])
returns table(listing_id uuid, score integer, band text, estimated boolean,
              misses_must boolean, factors jsonb)
language sql
stable security definer
set search_path to ''
as $$
  select * from private.flat_fit_as(auth.uid(), p_listing_ids);
$$;

-- ── 3. Host side: best listing for each seeker ──────────────────────

create or replace function public.seeker_fit_for_host(p_user_ids uuid[])
returns table(user_id uuid, score integer, band text, estimated boolean,
              misses_must boolean, listing_id uuid, listing_title text)
language plpgsql
stable security definer
set search_path to ''
as $$
declare
  host uuid := auth.uid();
  s    uuid;
  best record;
begin
  if host is null then
    return;
  end if;
  -- Only seekers the host can already see in host_live_seekers.
  for s in
    select distinct b.user_id
      from public.tenant_brief b
     where b.user_id = any(p_user_ids)
       and b.user_id <> host
       and not exists (
         select 1 from public.blocks k
          where (k.blocker_id = host and k.blocked_user_id = b.user_id)
             or (k.blocker_id = b.user_id and k.blocked_user_id = host))
  loop
    select f.listing_id, f.score, f.band, f.estimated, f.misses_must, p.title
      into best
      from public.properties p
      cross join lateral private.flat_fit_as(s, array[p.id]) f
     where p.host_user_id = host
       and p.status = 'published'
       and lower(btrim(p.city)) = (
         select lower(split_part(btrim(coalesce(t.search_city, '')), ',', 1))
           from public.role_tenant t where t.user_id = s)
     order by f.score desc nulls last, p.id
     limit 1;
    if found then
      user_id := s;
      score := best.score;
      band := best.band;
      estimated := best.estimated;
      misses_must := best.misses_must;
      listing_id := best.listing_id;
      listing_title := best.title;
      return next;
    end if;
  end loop;
end;
$$;

revoke all on function public.seeker_fit_for_host(uuid[]) from public, anon;
grant execute on function public.seeker_fit_for_host(uuid[]) to authenticated;

comment on function public.seeker_fit_for_host(uuid[]) is
  'Host-side score: the seeker, as the tenant, against the caller''s own published homes in the seeker''s city, using flat_fit''s engine. Best listing wins. Returns the score, band and listing only, no answers.';

commit;
