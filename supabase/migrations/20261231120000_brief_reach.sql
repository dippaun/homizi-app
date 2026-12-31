-- The home brief's live count: how many owners and brokers match it.
--
-- brief_reach(city, localities, property types, budget) returns
--   total    = owners with a live home in the brief's city, plus active
--              brokers who work in that city (the people who see the brief);
--   matching = those of them with a live home that fits the brief's areas,
--              kind and maximum budget, or a broker who works in one of its
--              areas.
-- Counts only, never who. Blocked pairs and inactive accounts are left out.
-- Same pattern as host_seeker_demand (security definer, empty search_path).

begin;

create or replace function public.brief_reach(
  p_city           text,
  p_localities     text[]  default '{}',
  p_property_types text[]  default '{}',
  p_budget_min     integer default null,
  p_budget_max     integer default null
)
returns table (
  matching integer,
  total    integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with me as (
    select auth.uid() as uid,
           private.city_key(p_city) as city,
           coalesce((select array_agg(lower(btrim(x)))
                       from unnest(coalesce(p_localities, '{}'::text[])) x
                      where btrim(x) <> ''), '{}'::text[]) as areas,
           coalesce(p_property_types, '{}'::text[]) as kinds
  ),
  homes as (
    select p.host_user_id as host_id,
           p.locality,
           p.property_type::text as kind,
           p.rent_inr
      from public.properties p
      cross join me
     where me.uid is not null
       and me.city is not null
       and p.status = 'published'
       and (p.published_until is null or p.published_until > now())
       and private.city_key(p.city) = me.city
       and p.host_user_id <> me.uid
  ),
  brokers as (
    select b.user_id as host_id,
           b.operating_localities
      from public.role_broker b
      join public.account_roles r
        on r.user_id = b.user_id and r.role = 'broker' and r.status = 'active'
      cross join me
     where me.uid is not null
       and me.city is not null
       and b.user_id <> me.uid
       and exists (select 1 from unnest(b.operating_cities) c
                    where private.city_key(c) = me.city)
  ),
  hosts as (
    select host_id from homes
    union
    select host_id from brokers
  ),
  visible as (
    select h.host_id
      from hosts h
      cross join me
     where not exists (
             select 1 from public.users u
              where u.id = h.host_id and u.status <> 'active')
       and not exists (
             select 1 from public.blocks k
              where (k.blocker_id = me.uid and k.blocked_user_id = h.host_id)
                 or (k.blocker_id = h.host_id and k.blocked_user_id = me.uid))
  ),
  fits as (
    select v.host_id
      from visible v
      cross join me
     where exists (
             select 1 from homes m
              where m.host_id = v.host_id
                and (cardinality(me.areas) = 0
                     or lower(btrim(m.locality)) = any (me.areas))
                and (p_budget_max is null or m.rent_inr <= p_budget_max)
                and (cardinality(me.kinds) = 0
                     or m.kind = any (me.kinds)
                     or (m.kind in ('independent_house', 'villa', 'studio')
                         and 'apartment' = any (me.kinds))
                     or (m.kind like 'room_in_%'
                         and 'private_room' = any (me.kinds))
                     or (m.kind = 'pg' and 'shared_room' = any (me.kinds))))
        or exists (
             select 1 from brokers b
              where b.host_id = v.host_id
                and (cardinality(me.areas) = 0
                     or exists (select 1 from unnest(b.operating_localities) l
                                 where lower(btrim(l)) = any (me.areas))))
  )
  select (select count(*) from fits)::integer,
         (select count(*) from visible)::integer
$fn$;

revoke all on function public.brief_reach(text, text[], text[], integer, integer)
  from public, anon;
grant execute on function public.brief_reach(text, text[], text[], integer, integer)
  to authenticated;

comment on function public.brief_reach(text, text[], text[], integer, integer) is
  'Home brief reach: owners and brokers in the brief''s city (total) and those whose live homes or broker areas fit it (matching). Counts only.';

commit;
