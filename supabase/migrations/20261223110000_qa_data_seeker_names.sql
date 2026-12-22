-- QA fixes, data (23 Dec 2026 staging QA, bug 10).
--
-- PG Seekers (and every host seeker list) showed test and placeholder
-- accounts. The seeker lists and their counts now leave out a seeker whose
-- public name is blank, one letter, or a test/demo placeholder
-- (private.seeker_name_ok). tenant_brief already requires a finished
-- (active) tenant registration. Applies to host_live_seekers,
-- host_seeker_demand and private.host_seeker_reach, so the counts still
-- equal the lists.
--
-- Needs 20261223040000_lister_real_data.sql. Staging copy:
-- docs/staging_apply_qa_data_1223.sql. Test: supabase/tests/S71_qa_data.sql.

begin;

-- 1. A seeker's public name is ready to show to hosts: at least two letters,
--    and not a test or demo placeholder. NOT a judgement on real names: it
--    only drops names that are clearly not a person's (test, demo, fresh,
--    dummy, sample, asdf, qwerty), blanks, and one-letter names.
create or replace function private.seeker_name_ok(p_name text)
returns boolean
language sql
immutable
set search_path = ''
as $f$
  select coalesce(
    length(regexp_replace(btrim(p_name), '[^[:alpha:]]', '', 'g')) >= 2
    and lower(btrim(p_name)) !~ '(^|[^a-z])(test|tester|testing|demo|fresh|dummy|sample|asdf|qwerty|xyz)([^a-z]|$)',
    false)
$f$;

revoke all on function private.seeker_name_ok(text) from public, anon, authenticated;

comment on function private.seeker_name_ok(text) is
  'True when a seeker''s public name can be shown to hosts: two or more letters and not a test/demo placeholder.';

-- 2. host_live_seekers: as 20261219120000_launch_safety_city.sql, plus the
--    name rule. tenant_brief already requires a finished (active) tenant
--    registration.
CREATE OR REPLACE FUNCTION public.host_live_seekers()
 RETURNS TABLE(user_id uuid, display_name text, occupation text, avatar_path text, city text, localities text[], budget_min_inr integer, budget_max_inr integer, property_types text[], room_type text[], move_in_date date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with host as (
    select auth.uid() as uid, private.host_seeker_cities(auth.uid()) as cities
  )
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
  cross join host h
  where h.uid is not null
    and b.user_id <> h.uid
    and private.seeker_name_ok(b.public_name)
    and private.seeker_city_key(b.user_id) = any (h.cities)
    and not private.seeker_hidden_from_hosts(b.user_id)
    and not exists (
      select 1 from public.blocks k
       where (k.blocker_id = h.uid and k.blocked_user_id = b.user_id)
          or (k.blocker_id = b.user_id and k.blocked_user_id = h.uid))
    and not exists (
      select 1 from public.users u
       where u.id = b.user_id and u.status <> 'active')
  order by b.public_name;
$function$;

-- 3. host_seeker_demand: the same rule, so the counts equal the lists.
create or replace function public.host_seeker_demand()
returns table (
  seekers       integer,
  pg_seekers    integer,
  new_this_week integer
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_host   uuid := auth.uid();
  v_cities text[];
begin
  if v_host is null then
    return;
  end if;
  v_cities := private.host_seeker_cities(v_host);
  return query
  select count(distinct b.user_id)::integer,
         count(distinct b.user_id) filter (
           where b.looking_for && array['pg', 'shared_room'])::integer,
         count(distinct b.user_id) filter (
           where t.created_at >= now() - interval '7 days')::integer
    from public.tenant_brief b
    left join public.role_tenant t on t.user_id = b.user_id
   where b.user_id <> v_host
     and private.seeker_name_ok(b.public_name)
     and private.seeker_city_key(b.user_id) = any (v_cities)
     and not private.seeker_hidden_from_hosts(b.user_id)
     and not exists (
       select 1 from public.blocks k
        where (k.blocker_id = v_host and k.blocked_user_id = b.user_id)
           or (k.blocker_id = b.user_id and k.blocked_user_id = v_host))
     and not exists (
       select 1 from public.users u
        where u.id = b.user_id and u.status <> 'active');
end;
$fn$;

revoke all on function public.host_seeker_demand() from public, anon;
grant execute on function public.host_seeker_demand() to authenticated;

-- 4. host_seeker_reach: a seeker reaches a host's list only under the same
--    rule (a lead to the host's own home still reaches them).
create or replace function private.host_seeker_reach(p_host uuid, p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $f$
  select case
    when p_host is null or p_user is null or p_user = p_host then null
    when exists (
      select 1 from public.blocks k
       where (k.blocker_id = p_host and k.blocked_user_id = p_user)
          or (k.blocker_id = p_user and k.blocked_user_id = p_host)) then null
    when exists (
      select 1 from public.users u
       where u.id = p_user and u.status <> 'active') then null
    when exists (select 1 from public.tenant_brief b
                  where b.user_id = p_user
                    and private.seeker_name_ok(b.public_name))
     and not private.seeker_hidden_from_hosts(p_user)
     and private.seeker_city_key(p_user) = any (private.host_seeker_cities(p_host))
      then 'list'
    when exists (
      select 1 from public.owner_leads l
        join public.properties p on p.id = l.property_id
       where l.person_user_id = p_user
         and p.host_user_id = p_host) then 'lead'
    else null
  end
$f$;

revoke all on function private.host_seeker_reach(uuid, uuid) from public, anon, authenticated;

commit;
