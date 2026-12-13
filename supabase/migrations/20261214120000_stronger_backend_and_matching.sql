-- Stronger backend (Deep, 13 Dec 2026): smarter home matching, homes always
-- in the right city, and tighter links and checks.
--
-- 1. flat_fit scores near-matches the way a person would:
--    * parking: a car spot also takes a bike; "none" needs nothing;
--    * budget: a home under budget is never marked down;
--    * BHK: one room bigger = 0.75, one room smaller = 0.4;
--    * furnishing: more furnished than asked = full credit.
-- 2. A home's city follows its locality. When the locality is a known area
--    of exactly one city (public.localities), that city is stored, so a
--    Kothrud flat posted by an Ahmedabad owner is a Pune home. Existing homes
--    are repaired the same way.
-- 3. Links: interests must point at something that exists; listing ids in
--    card_engagements, fit_snapshots and thread_keys must be real homes
--    (added NOT VALID: new rows are checked, old rows are left alone).
-- 4. Checks (NOT VALID, so existing rows stay): a published home has a city
--    and locality; approximate coordinates sit inside India; a tenant's
--    move-in date is not years away; the account city is a plain name.
-- 5. Indexes on every foreign key that had none.
-- 6. profile_media returns a person's photos to anyone signed in, in any
--    city (blocks still hide them), so visitors see every photo, not just
--    the avatar.
--
-- Not applied to the hosted project until Deep says yes.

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
                       -- the home never answered its available-from date: leave it out
                       when p.available_from is null then null
                       when p.available_from - t.move_in_date
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end then 1
                       when p.available_from - t.move_in_date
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
                         or ('shared_room'  = any(t.looking_for) and p.property_type::text = 'shared_room')
                         or ('pg'           = any(t.looking_for) and p.property_type::text = 'pg')
                         or ('flatmate'     = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room')) then 1
                       -- a room post that never answered "Private bedroom or
                       -- shared bedroom?" is a gap for a private-room seeker
                       when ('private_room' = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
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
                                and f.feature_key = any(array(select 'amenity:' || lower(btrim(x))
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

    listing_id  := p.id;
    score       := (r->>'score')::int;
    band        := r->>'band';
    estimated   := (r->>'estimated')::boolean;
    misses_must := (r->>'misses_must')::boolean;
    factors     := r->'factors';
    return next;
  end loop;
end;
$function$

;

-- 2 ---------------------------------------------------------------- city
create or replace function private.city_for_locality(p_locality text, p_city text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  -- The one known city whose areas include this locality, when the given
  -- city does not have it. Null keeps the city as entered.
  select case when count(distinct l.city) = 1 then min(l.city) end
    from public.localities l
   where lower(btrim(l.name)) = lower(btrim(p_locality))
     and not exists (
       select 1 from public.localities x
        where lower(btrim(x.name)) = lower(btrim(p_locality))
          and lower(btrim(x.city)) = lower(btrim(coalesce(p_city, ''))));
$$;

create or replace function private.properties_city_from_locality()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  fixed text;
begin
  if new.locality is not null then
    fixed := private.city_for_locality(new.locality, new.city);
    if fixed is not null then
      new.city := fixed;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists properties_city_from_locality on public.properties;
create trigger properties_city_from_locality
  before insert or update of city, locality on public.properties
  for each row execute function private.properties_city_from_locality();

-- Repair homes saved in the wrong city.
update public.properties p
   set city = private.city_for_locality(p.locality, p.city)
 where p.locality is not null
   and private.city_for_locality(p.locality, p.city) is not null;

-- 3 --------------------------------------------------------------- links
create or replace function private.interests_target_exists()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  found boolean;
begin
  found := case new.target_type::text
    when 'property' then exists (select 1 from public.properties x where x.id = new.target_id)
    when 'listing_requirement' then exists (select 1 from public.listing_requirements x where x.id = new.target_id)
    when 'user' then exists (select 1 from public.users x where x.id = new.target_id)
    else false end;
  if not found then
    raise exception 'That % no longer exists', new.target_type using errcode = '23503';
  end if;
  return new;
end;
$$;

drop trigger if exists interests_target_exists on public.interests;
create trigger interests_target_exists
  before insert or update of target_type, target_id on public.interests
  for each row execute function private.interests_target_exists();

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'card_engagements_listing_fk') then
    alter table public.card_engagements add constraint card_engagements_listing_fk
      foreign key (listing_id) references public.properties(id) on delete cascade not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'fit_snapshots_listing_fk') then
    alter table public.fit_snapshots add constraint fit_snapshots_listing_fk
      foreign key (listing_id) references public.properties(id) on delete cascade not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'thread_keys_listing_fk') then
    alter table public.thread_keys add constraint thread_keys_listing_fk
      foreign key (listing_id) references public.properties(id) on delete cascade not valid;
  end if;
end $$;

-- 4 -------------------------------------------------------------- checks
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'properties_published_place') then
    alter table public.properties add constraint properties_published_place
      check (status::text <> 'published'
             or (char_length(btrim(coalesce(city, ''))) >= 2
                 and char_length(btrim(coalesce(locality, ''))) >= 2)) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'properties_approx_in_india') then
    alter table public.properties add constraint properties_approx_in_india
      check (approx_latitude is null
             or (approx_latitude between 6 and 37.5 and approx_longitude between 68 and 97.5)) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'rt_move_in_window') then
    alter table public.role_tenant add constraint rt_move_in_window
      check (move_in_date is null or move_in_date <= current_date + 400) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ai_current_city') then
    alter table public.account_identity add constraint ai_current_city
      check (current_city is null
             or (char_length(btrim(current_city)) between 2 and 60
                 and current_city !~ '[0-9<>{}@#$%^*=|\\]')) not valid;
  end if;
end $$;

-- 5 ------------------------------------------------------------- indexes
do $$
declare
  r record;
begin
  for r in
    select c.conrelid::regclass as tbl, a.attname as col
      from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where c.contype = 'f'
       and c.connamespace = 'public'::regnamespace
       and not exists (select 1 from pg_index i
                        where i.indrelid = c.conrelid and i.indkey[0] = c.conkey[1])
  loop
    execute format('create index if not exists %I on %s (%I)',
                   left(replace(r.tbl::text, 'public.', '') || '_' || r.col || '_fk_idx', 63),
                   r.tbl, r.col);
  end loop;
end $$;

-- 6 -------------------------------------------------------- profile photos
CREATE OR REPLACE FUNCTION public.profile_media(p_user uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  who uuid := coalesce(p_user, auth.uid());
  mine text;
  theirs text;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if who is null or who = me then
    who := me;
  else
    -- Every profile is visible in every city (Deep, 13 Dec 2026), so its
    -- photos are too. Blocks still hide them.
    if exists (
      select 1 from public.blocks b
      where (b.blocker_id = me and b.blocked_user_id = who)
         or (b.blocker_id = who and b.blocked_user_id = me)
    ) then
      return jsonb_build_object('ok', false, 'error', 'blocked');
    end if;
  end if;
  return jsonb_build_object(
    'ok', true,
    'user_id', who,
    'photos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'position', p.position,
               'path', p.storage_path
             ) order by p.position)
      from public.profile_photos p
      where p.user_id = who
    ), '[]'::jsonb),
    'prompts', coalesce((
      select jsonb_agg(jsonb_build_object(
               'key', a.prompt_key,
               'question', private.profile_prompt_question(a.prompt_key),
               'answer', a.answer
             ) order by a.prompt_key)
      from public.profile_prompts a
      where a.user_id = who
    ), '[]'::jsonb)
  );
end;
$function$;
