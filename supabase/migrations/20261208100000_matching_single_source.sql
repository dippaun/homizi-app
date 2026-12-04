-- =====================================================================
-- HOMIZI · Flat preferences + flatmate priorities: one source, one scorer
-- =====================================================================
-- Fixes:
--   1. Priority VALUES (budget, areas, habits wanted) lived only on the
--      device. Now:
--        role_tenant                  = what home I want
--        role_tenant_lifestyle        = how I live
--        role_tenant_flatmate_wants   = what flatmate I want
--        match_preferences            = which factors matter most
--      All four live in Supabase.
--   2. Six different Dart scorers gave different numbers on different
--      screens, and A saw a different % for B than B saw for A. Now
--      public.flat_fit() and public.flatmate_fit() are the ONLY scorers.
--      flatmate_fit is mutual: both people see the same number.
--   3. Answers that were dropped are now stored: food "Both", the
--      cleaning style, and wanted amenities.
-- Safe to run twice. Nothing is deleted. listing_requirements and
-- priority_preferences stay for history; nothing new reads them.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- 1. Missing answer columns
-- ---------------------------------------------------------------------
alter table public.role_tenant
  add column if not exists wanted_amenities text[] not null default '{}';

alter table public.role_tenant_lifestyle
  add column if not exists cleaning_style text;

do $$ begin
  alter table public.role_tenant_lifestyle
    add constraint rtl_cleaning_style
    check (cleaning_style is null or cleaning_style in ('myself','shared','house_help'));
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.role_tenant
    add constraint rt_wanted_amenities check (cardinality(wanted_amenities) <= 15);
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------
-- 2. What flatmate I want (values; the ranking lives in match_preferences)
--    'any' means "no preference": it is NOT scored, so it never inflates
--    or lowers anyone's %.
-- ---------------------------------------------------------------------
create table if not exists public.role_tenant_flatmate_wants (
  user_id          uuid primary key references public.role_tenant (user_id) on delete cascade,
  gender           text not null default 'any',
  age_min          smallint,
  age_max          smallint,
  food             text not null default 'any',
  smoking          text not null default 'any',
  drinking         text not null default 'any',
  pets             text not null default 'any',
  sleep            text not null default 'any',
  guests           text not null default 'any',
  cleanliness_min  smallint,
  work_style       text not null default 'any',
  cooking          text not null default 'any',
  updated_at       timestamptz not null default now(),
  constraint fw_gender   check (gender   in ('any','women','men','same')),
  constraint fw_age      check ((age_min is null or age_min between 18 and 80)
                          and (age_max is null or age_max between 18 and 80)
                          and (age_min is null or age_max is null or age_min <= age_max)),
  constraint fw_food     check (food     in ('any','veg_only','eggetarian_ok')),
  constraint fw_smoking  check (smoking  in ('any','outside_only','never')),
  constraint fw_drinking check (drinking in ('any','occasional_ok','never')),
  constraint fw_pets     check (pets     in ('any','no_pets','loves_pets')),
  constraint fw_sleep    check (sleep    in ('any','early_riser','night_owl')),
  constraint fw_guests   check (guests   in ('any','occasionally','rarely')),
  constraint fw_clean    check (cleanliness_min is null or cleanliness_min between 1 and 5),
  constraint fw_work     check (work_style in ('any','office','hybrid','home')),
  constraint fw_cooking  check (cooking  in ('any','cook_together','separate'))
);

alter table public.role_tenant_flatmate_wants enable row level security;
drop policy if exists fw_own on public.role_tenant_flatmate_wants;
create policy fw_own on public.role_tenant_flatmate_wants
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
grant select, insert, update, delete on public.role_tenant_flatmate_wants to authenticated;

-- Backfill from the old dealbreaker switches on role_tenant_lifestyle.
insert into public.role_tenant_flatmate_wants (user_id, gender, food, smoking, drinking, pets)
select l.user_id,
       coalesce(l.flatmate_gender_pref, 'any'),
       case when l.food_dealbreaker and l.food in ('veg','vegan') then 'veg_only'
            when l.food_dealbreaker and l.food = 'eggetarian'     then 'eggetarian_ok'
            else 'any' end,
       case when l.smoking_dealbreaker  then 'never' else 'any' end,
       case when l.drinking_dealbreaker then 'never' else 'any' end,
       case when l.pets_dealbreaker then 'no_pets'
            when l.pets_welcome      then 'loves_pets' else 'any' end
  from public.role_tenant_lifestyle l
on conflict (user_id) do nothing;

-- ---------------------------------------------------------------------
-- 3. match_preferences: one row per side, each side with its own factor
--    names:
--      tenant   = ranking for HOMES
--      flatmate = ranking for PEOPLE
--      host     = unchanged
-- ---------------------------------------------------------------------
alter table public.match_preferences drop constraint if exists mp_side;
alter table public.match_preferences drop constraint if exists mp_factors;
alter table public.match_preferences drop constraint if exists mp_ranked;
alter table public.match_preferences drop constraint if exists mp_flat_factors;
alter table public.match_preferences drop constraint if exists mp_mate_factors;
alter table public.match_preferences drop constraint if exists mp_host_factors;

-- Move people factors out of the tenant row into a new flatmate row,
-- keeping the person's original order ("lifestyle" expands to three factors).
insert into public.match_preferences (user_id, side, ranked, must_have, flexible)
select m.user_id, 'flatmate',
       array(select z.k from (
               select k, min(u.n) n
                 from unnest(m.ranked) with ordinality u(x, n)
                 cross join lateral unnest(case u.x
                     when 'lifestyle'  then array['sleep','guests','cleanliness']
                     when 'occupation' then array['work_style']
                     else array[u.x] end) k
                where k in ('budget','location','move_in','flatmate_gender','food','smoking',
                            'drinking','pets','sleep','guests','cleanliness','work_style')
                group by k) z
              order by z.n, z.k),
       array(select x from unnest(m.must_have) x
              where x in ('flatmate_gender','food','smoking','drinking','pets')),
       '{}'
  from public.match_preferences m
 where m.side = 'tenant'
on conflict (user_id, side) do nothing;

-- Tenant (home) rows keep home factors only.
update public.match_preferences
   set ranked    = array(select x from unnest(ranked) x
                          where x in ('budget','location','commute','move_in','property_type',
                                      'bhk','furnishing','food','pets','household','amenities','verified')),
       must_have = array(select x from unnest(must_have) x
                          where x in ('budget','location','commute','move_in','property_type',
                                      'bhk','furnishing','food','pets','household','amenities','verified')),
       flexible  = array(select x from unnest(flexible) x
                          where x in ('budget','location','commute','move_in','property_type',
                                      'bhk','furnishing','food','pets','household','amenities','verified'))
 where side = 'tenant';

alter table public.match_preferences
  add constraint mp_side check (side in ('tenant','flatmate','host')),
  add constraint mp_ranked check (cardinality(ranked) <= 15),
  add constraint mp_flat_factors check (side <> 'tenant' or (ranked || must_have || flexible) <@ array[
      'budget','location','commute','move_in','property_type','bhk','furnishing',
      'food','pets','household','amenities','verified']::text[]),
  add constraint mp_mate_factors check (side <> 'flatmate' or (ranked || must_have || flexible) <@ array[
      'budget','location','move_in','flatmate_gender','age','food','smoking','drinking',
      'pets','sleep','guests','cleanliness','work_style','cooking','language']::text[]),
  add constraint mp_host_factors check (side <> 'host' or (ranked || must_have || flexible) <@ array[
      'budget','location','commute','move_in','property_type','furnishing','lifestyle','food',
      'smoking','drinking','pets','flatmate_gender','occupation','verified','response_time']::text[]);

-- ---------------------------------------------------------------------
-- 4. Shared helpers
-- ---------------------------------------------------------------------
create schema if not exists private;

-- Weight by rank: 1st 26, 2nd 22, 3rd 18, 4th 14, 5th 10, 6th 6, then 4.
-- A factor the person did not rank still counts with weight 3.
create or replace function private.fit_weight(p_ranked text[], p_key text)
returns numeric language sql immutable as $f$
  select case when array_position(p_ranked, p_key) is null then 3
              else greatest(26 - 4 * (array_position(p_ranked, p_key) - 1), 4) end::numeric
$f$;

-- Learned weight multipliers. Every factor starts at 1.0. The learning
-- layer (20261209100000_question_rules_and_learning.sql) moves a factor
-- between 0.6 and 1.4 from the person's own likes and passes. It never
-- touches must-haves.
create table if not exists public.learned_weights (
  user_id    uuid not null references public.users (id) on delete cascade,
  side       text not null check (side in ('tenant','flatmate')),
  factor     text not null,
  multiplier numeric(4,2) not null default 1.0 check (multiplier between 0.6 and 1.4),
  evidence   integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, side, factor)
);
alter table public.learned_weights enable row level security;
drop policy if exists lw_own on public.learned_weights;
create policy lw_own on public.learned_weights for select to authenticated
  using (user_id = (select auth.uid()));
revoke insert, update, delete on public.learned_weights from authenticated, anon;

create or replace function private.learned_multiplier(p_user uuid, p_side text, p_key text)
returns numeric language sql stable security definer set search_path = '' as $f$
  select coalesce((select w.multiplier from public.learned_weights w
                    where w.user_id = p_user and w.side = p_side and w.factor = p_key), 1.0)
$f$;

create or replace function private.km(a_lat double precision, a_lng double precision,
                                      b_lat double precision, b_lng double precision)
returns double precision language sql immutable as $f$
  select 2 * 6371 * asin(sqrt(
           power(sin(radians(b_lat - a_lat) / 2), 2) +
           cos(radians(a_lat)) * cos(radians(b_lat)) * power(sin(radians(b_lng - a_lng) / 2), 2)))
$f$;

-- Rough door-to-door minutes: road distance is about 1.3x the straight line,
-- plus 5 minutes to start and park.
create or replace function private.commute_minutes(p_km double precision, p_mode text)
returns integer language sql immutable as $f$
  select round(p_km * 1.3 / case p_mode when 'car' then 20 when 'public_transport' then 15
                                        when 'walk' then 4.5 else 22 end * 60 + 5)::int
$f$;

-- Turns factor rows into the final result.
-- p_factors: jsonb array of {key, credit (null = not answered), weight, must, mine, theirs}
create or replace function private.fit_result(p_factors jsonb, p_approx boolean default false)
returns jsonb language sql immutable as $f$
  with f as (
    select e as row,
           (e->>'credit')::numeric credit,
           (e->>'weight')::numeric w,
           coalesce((e->>'must')::boolean, false) must
      from jsonb_array_elements(coalesce(p_factors, '[]')) e
  ), agg as (
    select sum(w) filter (where credit is not null) answered_w,
           sum(w) possible_w,
           sum(w * credit) filter (where credit is not null) got,
           bool_or(must and credit is not null and credit < 0.5) missed
      from f
  ), s as (
    select case when answered_w > 0 then round(100 * got / answered_w)::int end raw,
           coalesce(missed, false) missed,
           (answered_w is null or answered_w < 0.7 * possible_w or p_approx) estimated
      from agg
  )
  select jsonb_build_object(
    'score',       case when s.missed then least(s.raw, 49) else s.raw end,
    'band',        case when s.raw is null then 'unknown'
                        when s.missed then 'misses_must'
                        when s.raw >= 85 then 'great'
                        when s.raw >= 70 then 'good'
                        when s.raw >= 50 then 'partial' else 'low' end,
    'estimated',   s.estimated,
    'misses_must', s.missed,
    'factors', coalesce((select jsonb_agg(
        f.row || jsonb_build_object('state',
          case when f.credit is null then 'gap'
               when f.credit >= 1 then 'full'
               when f.credit <= 0 then 'miss' else 'partial' end)
        order by f.w desc, f.row->>'key') from f), '[]'))
  from s
$f$;

-- ---------------------------------------------------------------------
-- 5. FLAT FIT: how well each home fits the signed-in tenant.
--    select * from public.flat_fit(array['<listing uuid>', ...]::uuid[]);
-- ---------------------------------------------------------------------
create or replace function public.flat_fit(p_listing_ids uuid[])
returns table (listing_id uuid, score integer, band text, estimated boolean,
               misses_must boolean, factors jsonb)
language plpgsql stable security definer set search_path = '' as $f$
declare
  me uuid := auth.uid();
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

    fx := jsonb_build_array(
      -- budget: rent + maintenance against the tenant's maximum
      jsonb_build_object('key','budget','must','budget' = any(mu),
        'mine', jsonb_build_array(t.budget_min_inr, t.budget_max_inr),
        'theirs', p.rent_inr + p.maintenance_inr,
        'credit', case when t.budget_max_inr is null then null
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
$f$;

-- ---------------------------------------------------------------------
-- 6. FLATMATE FIT: one person's wants against the other's habits, both
--    ways. The shown score is the geometric mean of the two directions,
--    so both people always see the same number.
-- ---------------------------------------------------------------------
create or replace function private.mate_direction(a uuid, b uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
declare
  ta public.role_tenant;  tb public.role_tenant;
  la public.role_tenant_lifestyle; lb public.role_tenant_lifestyle;
  ia public.account_identity; ib public.account_identity;
  wa public.role_tenant_flatmate_wants;
  rk text[]; mu text[];
  age_b int; pets_b text;
  inf text[] := '{}';
  fx jsonb;
begin
  select * into ta from public.role_tenant where user_id = a;
  select * into tb from public.role_tenant where user_id = b;
  select * into la from public.role_tenant_lifestyle where user_id = a;
  select * into lb from public.role_tenant_lifestyle where user_id = b;
  select * into ia from public.account_identity where user_id = a;
  select * into ib from public.account_identity where user_id = b;
  select * into wa from public.role_tenant_flatmate_wants where user_id = a;
  select coalesce(m.ranked, '{}'), coalesce(m.must_have, '{}') into rk, mu
    from public.match_preferences m where m.user_id = a and m.side = 'flatmate';
  rk := coalesce(rk, array['budget','location','move_in','flatmate_gender','food',
                           'smoking','sleep','cleanliness','guests','drinking','pets','work_style']);
  mu := coalesce(mu, '{}');
  -- A factor the person RANKED but left as 'any' falls back to "someone
  -- like me", taken from their own habits. It is marked inferred so the app
  -- can say "Based on your own habits. Set what you want."
  if 'sleep' = any(rk) and coalesce(wa.sleep,'any') = 'any' and la.sleep_schedule in ('early_riser','night_owl') then
    wa.sleep := la.sleep_schedule; inf := array_append(inf, 'sleep');
  end if;
  if 'guests' = any(rk) and coalesce(wa.guests,'any') = 'any' and la.guests in ('rarely','occasionally') then
    wa.guests := la.guests; inf := array_append(inf, 'guests');
  end if;
  if 'cleanliness' = any(rk) and wa.cleanliness_min is null and la.cleanliness is not null then
    wa.cleanliness_min := greatest(la.cleanliness - 1, 1); inf := array_append(inf, 'cleanliness');
  end if;
  if 'work_style' = any(rk) and coalesce(wa.work_style,'any') = 'any' and la.work_from_home is not null then
    wa.work_style := case la.work_from_home when 'never' then 'office' when 'always' then 'home' else 'hybrid' end;
    inf := array_append(inf, 'work_style');
  end if;
  if 'smoking' = any(rk) and coalesce(wa.smoking,'any') = 'any' and la.smoking = 'no' then
    wa.smoking := 'outside_only'; inf := array_append(inf, 'smoking');
  end if;
  if 'drinking' = any(rk) and coalesce(wa.drinking,'any') = 'any' and la.drinking = 'no' then
    wa.drinking := 'occasional_ok'; inf := array_append(inf, 'drinking');
  end if;
  if 'food' = any(rk) and coalesce(wa.food,'any') = 'any' and la.food in ('veg','vegan') then
    wa.food := 'eggetarian_ok'; inf := array_append(inf, 'food');
  end if;

  age_b := case when ib.date_of_birth is not null
                then extract(year from age(current_date, ib.date_of_birth))::int end;
  pets_b := case when tb.pets in ('dog','cat','other') then 'has'
                 when tb.pets = 'none' then 'none' end;

  fx := jsonb_build_array(
    jsonb_build_object('key','budget','must','budget' = any(mu),
      'mine', jsonb_build_array(ta.budget_min_inr, ta.budget_max_inr),
      'theirs', jsonb_build_array(tb.budget_min_inr, tb.budget_max_inr),
      'credit', case when ta.budget_max_inr is null or tb.budget_max_inr is null then null
                     when greatest(coalesce(ta.budget_min_inr,0), coalesce(tb.budget_min_inr,0))
                          <= least(ta.budget_max_inr, tb.budget_max_inr) then 1
                     when greatest(coalesce(ta.budget_min_inr,0), coalesce(tb.budget_min_inr,0))
                          - least(ta.budget_max_inr, tb.budget_max_inr) <= 0.15 * ta.budget_max_inr then 0.5
                     else 0 end),
    jsonb_build_object('key','location','must','location' = any(mu),
      'mine', to_jsonb(ta.preferred_localities), 'theirs', to_jsonb(tb.preferred_localities),
      'credit', case when ta.search_city is null or tb.search_city is null then null
                     when lower(btrim(ta.search_city)) <> lower(btrim(tb.search_city)) then 0
                     when cardinality(ta.preferred_localities) = 0 or cardinality(tb.preferred_localities) = 0 then 0.8
                     when array(select lower(btrim(x)) from unnest(ta.preferred_localities) x)
                          && array(select lower(btrim(x)) from unnest(tb.preferred_localities) x) then 1
                     else 0.6 end),
    jsonb_build_object('key','move_in','must','move_in' = any(mu),
      'mine', ta.move_in_date, 'theirs', tb.move_in_date,
      'credit', case when ta.move_in_date is null or tb.move_in_date is null then null
                     when abs(ta.move_in_date - tb.move_in_date) <= 15 then 1
                     when abs(ta.move_in_date - tb.move_in_date) <= 45 then 0.5 else 0 end),
    -- a stated gender preference is always a must
    jsonb_build_object('key','flatmate_gender','must', coalesce(wa.gender,'any') <> 'any',
      'mine', wa.gender, 'theirs', ib.gender,
      'credit', case when coalesce(wa.gender,'any') = 'any' or ib.gender is null or ib.gender = 'undisclosed' then null
                     when (wa.gender = 'women' and ib.gender = 'woman')
                       or (wa.gender = 'men' and ib.gender = 'man')
                       or (wa.gender = 'same' and ib.gender = ia.gender) then 1
                     else 0 end),
    jsonb_build_object('key','age','must','age' = any(mu),
      'mine', jsonb_build_array(wa.age_min, wa.age_max), 'theirs', age_b,
      'credit', case when (wa.age_min is null and wa.age_max is null) or age_b is null then null
                     when age_b between coalesce(wa.age_min,18) and coalesce(wa.age_max,80) then 1
                     when age_b between coalesce(wa.age_min,18) - 3 and coalesce(wa.age_max,80) + 3 then 0.5
                     else 0 end),
    jsonb_build_object('key','food','must','food' = any(mu),
      'mine', wa.food, 'theirs', lb.food,
      'credit', case when coalesce(wa.food,'any') = 'any' or lb.food is null or lb.food = 'undisclosed' then null
                     when wa.food = 'veg_only' then case lb.food when 'veg' then 1 when 'vegan' then 1
                                                      when 'eggetarian' then 0.3 else 0 end
                     else case when lb.food in ('veg','vegan','eggetarian') then 1 else 0 end end),
    jsonb_build_object('key','smoking','must','smoking' = any(mu),
      'mine', wa.smoking, 'theirs', lb.smoking,
      'credit', case when coalesce(wa.smoking,'any') = 'any' or lb.smoking is null or lb.smoking = 'undisclosed' then null
                     when wa.smoking = 'never' then case lb.smoking when 'no' then 1 when 'occasional' then 0.3 else 0 end
                     else case lb.smoking when 'no' then 1 when 'occasional' then 0.7 else 0.4 end end),
    jsonb_build_object('key','drinking','must','drinking' = any(mu),
      'mine', wa.drinking, 'theirs', lb.drinking,
      'credit', case when coalesce(wa.drinking,'any') = 'any' or lb.drinking is null or lb.drinking = 'undisclosed' then null
                     when wa.drinking = 'never' then case lb.drinking when 'no' then 1 when 'occasional' then 0.3 else 0 end
                     else case lb.drinking when 'yes' then 0.5 else 1 end end),
    jsonb_build_object('key','pets','must','pets' = any(mu),
      'mine', wa.pets, 'theirs', pets_b,
      'credit', case when coalesce(wa.pets,'any') = 'any' or pets_b is null then null
                     when wa.pets = 'no_pets' then case when pets_b = 'none' then 1 else 0 end
                     else 1 end),
    jsonb_build_object('key','sleep','must','sleep' = any(mu),
      'mine', wa.sleep, 'theirs', lb.sleep_schedule,
      'credit', case when coalesce(wa.sleep,'any') = 'any' or lb.sleep_schedule is null then null
                     when lb.sleep_schedule = wa.sleep then 1
                     when lb.sleep_schedule = 'flexible' then 0.6 else 0 end),
    jsonb_build_object('key','guests','must','guests' = any(mu),
      'mine', wa.guests, 'theirs', lb.guests,
      'credit', case when coalesce(wa.guests,'any') = 'any' or lb.guests is null then null
                     when wa.guests = 'rarely' then case lb.guests when 'rarely' then 1 when 'occasionally' then 0.5 else 0 end
                     else case lb.guests when 'frequently' then 0.4 else 1 end end),
    jsonb_build_object('key','cleanliness','must','cleanliness' = any(mu),
      'mine', wa.cleanliness_min, 'theirs', lb.cleanliness,
      'credit', case when wa.cleanliness_min is null or lb.cleanliness is null then null
                     when lb.cleanliness >= wa.cleanliness_min then 1
                     when lb.cleanliness = wa.cleanliness_min - 1 then 0.5 else 0 end),
    jsonb_build_object('key','work_style','must','work_style' = any(mu),
      'mine', wa.work_style, 'theirs', lb.work_from_home,
      'credit', case when coalesce(wa.work_style,'any') = 'any' or lb.work_from_home is null then null
                     when (wa.work_style = 'office' and lb.work_from_home = 'never')
                       or (wa.work_style = 'home' and lb.work_from_home = 'always')
                       or (wa.work_style = 'hybrid' and lb.work_from_home = 'hybrid') then 1
                     when lb.work_from_home = 'hybrid' or wa.work_style = 'hybrid' then 0.5
                     else 0 end),
    jsonb_build_object('key','cooking','must','cooking' = any(mu),
      'mine', wa.cooking, 'theirs', lb.cooking,
      'credit', case when coalesce(wa.cooking,'any') = 'any' or lb.cooking is null then null
                     when wa.cooking = 'cook_together' then case lb.cooking when 'prefer_not' then 0.5 else 1 end
                     else 1 end),
    jsonb_build_object('key','language','must','language' = any(mu),
      'mine', to_jsonb(ia.languages), 'theirs', to_jsonb(ib.languages),
      'credit', case when cardinality(ia.languages) = 0 or cardinality(ib.languages) = 0 then null
                     when ia.languages && ib.languages then 1 else 0.3 end)
  );
  fx := (select jsonb_agg(e || jsonb_build_object('weight', private.fit_weight(rk, e->>'key') * private.learned_multiplier(a, 'flatmate', e->>'key'),
                                                   'learned', private.learned_multiplier(a, 'flatmate', e->>'key'),
                                                   'inferred', (e->>'key') = any(inf)))
           from jsonb_array_elements(fx) e);
  return private.fit_result(fx);
end;
$f$;

create or replace function public.flatmate_fit(p_user_ids uuid[])
returns table (user_id uuid, score integer, band text, estimated boolean,
               misses_must boolean, my_side integer, their_side integer, factors jsonb)
language plpgsql stable security definer set search_path = '' as $f$
declare
  me uuid := auth.uid();
  other uuid;
  mine jsonb; theirs jsonb;
  s1 int; s2 int; m int;
begin
  if me is null then return; end if;
  foreach other in array coalesce(p_user_ids, '{}') loop
    continue when other = me;
    -- only people who chose to be found as a flatmate, never a blocked pair
    continue when not exists (select 1 from public.role_tenant t
                               where t.user_id = other
                                 and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false));
    continue when exists (select 1 from public.blocks bl
                           where (bl.blocker_id = me and bl.blocked_user_id = other)
                              or (bl.blocker_id = other and bl.blocked_user_id = me));
    mine   := private.mate_direction(me, other);
    theirs := private.mate_direction(other, me);
    s1 := (mine->>'score')::int;
    s2 := (theirs->>'score')::int;
    m := case when s1 is null then s2 when s2 is null then s1
              else round(sqrt(s1::numeric * s2))::int end;
    user_id     := other;
    my_side     := s1;
    their_side  := s2;
    misses_must := coalesce((mine->>'misses_must')::boolean, false)
                or coalesce((theirs->>'misses_must')::boolean, false);
    score       := case when misses_must then least(m, 49) else m end;
    band        := case when score is null then 'unknown'
                        when misses_must then 'misses_must'
                        when score >= 85 then 'great' when score >= 70 then 'good'
                        when score >= 50 then 'partial' else 'low' end;
    estimated   := coalesce((mine->>'estimated')::boolean, true)
                or coalesce((theirs->>'estimated')::boolean, true)
                or s1 is null or s2 is null;
    -- Only MY side's factor detail is returned: what I want vs who they
    -- are. Their wants stay private.
    factors     := mine->'factors';
    return next;
  end loop;
end;
$f$;

revoke all on function public.flat_fit(uuid[])     from public, anon;
revoke all on function public.flatmate_fit(uuid[]) from public, anon;
grant execute on function public.flat_fit(uuid[])     to authenticated;
grant execute on function public.flatmate_fit(uuid[]) to authenticated;
revoke all on function private.mate_direction(uuid, uuid) from public, anon, authenticated;
revoke all on function private.learned_multiplier(uuid, text, text) from public, anon, authenticated;

commit;
