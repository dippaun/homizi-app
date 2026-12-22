-- =====================================================================
-- STAGING: match accuracy, seeker fit for owners, PG owners and brokers
-- (same SQL as supabase/migrations/20261223150000_match_accuracy_seekerfit.sql)
--
-- Paste into the staging SQL editor and run. Safe to run twice.
-- ORDER: run this AFTER docs/staging_apply_listing_1223.sql (or any file
-- that creates private.json_text_field; a copy is included below) and AFTER
-- the engine file of 23 Dec (20261223130000, flat_fit_as) and the flat_fit /
-- flatmate files if any. It patches
-- private.flat_fit_as in place; if flat_fit_as is replaced later, run this
-- file again (it re-adds the house-rule line and changes nothing else).
--
-- Check afterwards:
--   select position('house_rule_factors' in
--          pg_get_functiondef('private.flat_fit_as(uuid,uuid[])'::regprocedure)) > 0;
--   -> true
-- =====================================================================

-- Helper from 20261223030000_listing_real_data.sql (identical copy).
create or replace function private.json_text_field(p_json text, p_key text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_json is null or btrim(p_json) = '' then
    return null;
  end if;
  return (p_json::jsonb) ->> p_key;
exception when others then
  return null;
end;
$$;

-- =====================================================================
-- HOMIZI · Match accuracy: seeker fit for owners, PG owners and brokers
-- Migration: 20261223150000_match_accuracy_seekerfit.sql
--
-- The % an owner, PG owner or broker sees for a seeker is the seeker's own
-- flat_fit for that home (private.flat_fit_as(seeker, home)). One engine, so
-- "home fits them" (seeker side) and "they fit your home" (host side) are the
-- SAME number for the same pair. This migration keeps that and fixes:
--
-- 1. House rules the engine ignored. The listing wizard stores "Open for"
--    (property_features 'wizard:gender': male / female / any), the PG gender
--    (the 'wizard:pg' JSON "gender": boys / girls / coliving) and
--    "Preferred occupation" ('wizard:occupation': working_professional,
--    student, any; comma separated). None of them counted, so a man scored
--    100% on a women-only PG. New private.house_rule_factors(seeker, home, rk)
--    adds two factors to flat_fit_as:
--      gender     (must, a host rule): woman/man against female/male;
--                 non-binary, undisclosed or no answer = unknown (left out);
--      occupation (flexible, a host rule): student vs working professional
--                 (self-employed counts as working); homemaker, retired,
--                 other or no answer = unknown (left out).
--    No rule, or 'any' / 'coliving', adds no factor. Weights follow the
--    seeker's ranking exactly like every other factor (private.fit_weight
--    times the learned multiplier). flat_fit_as is patched IN PLACE (a new
--    line before its private.fit_result call), so whatever body the flat_fit
--    agent's migration left is kept. Safe to run twice.
-- 2. "Why N% fit" disagreed with the %: private.host_view_factors compared
--    the raw home city with role_tenant.search_city only (no city_key, no
--    profile-city fallback), so a seeker who searched by profile city, or a
--    home saved as "Pune, Maharashtra", got the single "location: miss" line
--    (which the app treats as "no score") while the % said e.g. 82. It now
--    uses the same private.city_key / private.seeker_city_key gate as
--    seeker_fit_for_host.
-- 3. host_view_factors hid reasons only for visible_to_hosts = false; it now
--    uses private.seeker_hidden_from_hosts like the score functions.
-- 4. seeker_fit_for_host and seeker_fit_by_home_for_host scored suspended or
--    deleted accounts that host_live_seekers never lists. Both now skip them,
--    and both use the same order (score desc, nulls last, home id), so the
--    best by-home row is always seeker_fit_for_host's row.
-- 5. host_safe_factors marks gender and occupation as host rules and never
--    sends the seeker's gender value (the state already says fit / no fit).
--
-- Needs 20261223030000_listing_real_data.sql (private.json_text_field),
-- 20261219120000_launch_safety_city.sql, 20261223040000_lister_real_data.sql
-- and 20261215103623_host_fit_reasons.sql.
-- Test: supabase/tests/S72_match_accuracy_seekerfit.sql.
-- =====================================================================

begin;

-- ------------------------------------------------------------------ 1
create or replace function private.house_rule_factors(p_me uuid, p_listing uuid, p_rk text[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $f$
  with home as (
    select p.id, p.property_type::text as kind,
           (select nullif(lower(btrim(f.value)), '') from public.property_features f
             where f.property_id = p.id and f.feature_key = 'wizard:gender' limit 1) as open_for,
           (select f.value from public.property_features f
             where f.property_id = p.id and f.feature_key = 'wizard:pg' limit 1) as pg_json,
           (select nullif(lower(btrim(f.value)), '') from public.property_features f
             where f.property_id = p.id and f.feature_key = 'wizard:occupation' limit 1) as occ_raw
      from public.properties p
     where p.id = p_listing
  ), rules as (
    select h.id,
           -- the flat's "Open for" first, else the PG's gender
           case
             when h.open_for in ('male', 'female') then h.open_for
             when h.open_for is not null then null
             else case lower(btrim(coalesce(private.json_text_field(h.pg_json, 'gender'), '')))
               when 'girls' then 'female'
               when 'boys' then 'male'
               else null end
           end as gender_rule,
           case
             when h.occ_raw is null then null
             when exists (select 1 from unnest(string_to_array(h.occ_raw, ',')) x
                           where btrim(x) in ('any', 'others')) then null
             else nullif(array(select distinct btrim(x) from unnest(string_to_array(h.occ_raw, ',')) x
                                where btrim(x) in ('working_professional', 'student')
                                order by 1), '{}'::text[])
           end as occ_rule
      from home h
  ), me as (
    select (select ai.gender from public.account_identity ai where ai.user_id = p_me) as gender,
           (select case t.occupation_type
                     when 'student' then 'student'
                     when 'working_professional' then 'working_professional'
                     when 'self_employed' then 'working_professional'
                     else null end
              from public.role_tenant t where t.user_id = p_me) as occ
  ), fx as (
    select 1 as ord,
           jsonb_build_object('key', 'gender', 'must', true,
             'mine', me.gender, 'theirs', r.gender_rule,
             'credit', case
               when r.gender_rule = 'female' and me.gender = 'woman' then 1
               when r.gender_rule = 'female' and me.gender = 'man' then 0
               when r.gender_rule = 'male' and me.gender = 'man' then 1
               when r.gender_rule = 'male' and me.gender = 'woman' then 0
               else null end) as e
      from rules r cross join me
     where r.gender_rule is not null
    union all
    select 2,
           jsonb_build_object('key', 'occupation', 'must', false,
             'mine', me.occ, 'theirs', to_jsonb(r.occ_rule),
             'credit', case
               when me.occ is null then null
               when me.occ = any (r.occ_rule) then 1
               else 0 end)
      from rules r cross join me
     where r.occ_rule is not null
  )
  select coalesce(jsonb_agg(
           fx.e || jsonb_build_object(
             'weight', private.fit_weight(coalesce(p_rk, '{}'::text[]), fx.e ->> 'key')
                       * private.learned_multiplier(p_me, 'tenant', fx.e ->> 'key'),
             'learned', private.learned_multiplier(p_me, 'tenant', fx.e ->> 'key'))
           order by fx.ord), '[]'::jsonb)
    from fx
$f$;
revoke all on function private.house_rule_factors(uuid, uuid, text[]) from public, anon, authenticated;

-- Patch flat_fit_as in place: add the house-rule factors right before the
-- score is worked out. Keeps every other line of the current body.
do $patch$
declare
  v_def text;
  v_new text;
begin
  v_def := pg_get_functiondef('private.flat_fit_as(uuid, uuid[])'::regprocedure);
  if position('private.house_rule_factors' in v_def) > 0 then
    return;  -- already patched
  end if;
  if position('wizard:gender' in v_def) > 0 or position('wizard:occupation' in v_def) > 0 then
    raise warning 'flat_fit_as already scores house gender/occupation rules; not patched';
    return;
  end if;
  v_new := regexp_replace(
    v_def,
    '(\n[ \t]*r[ \t]*:=[ \t]*private\.fit_result\()',
    chr(10) || '    fx := coalesce(fx, ''[]''::jsonb) || private.house_rule_factors(me, p.id, rk);' || '\1');
  if v_new = v_def then
    raise warning 'flat_fit_as: no "r := private.fit_result(" line found; house rules not added';
    return;
  end if;
  begin
    execute v_new;
  exception when others then
    raise warning 'flat_fit_as house-rule patch failed: %', sqlerrm;
  end;
end
$patch$;

-- ------------------------------------------------------------------ 5
-- Copied from 20261215103623_host_fit_reasons.sql. Changed: gender and
-- occupation are host rules; the seeker's gender value is never sent.
create or replace function private.host_safe_factors(p_factors jsonb, p_show_office boolean)
returns jsonb
language sql
stable
set search_path = ''
as $fn$
  select coalesce(jsonb_agg(m.item order by m.ord), '[]'::jsonb)
    from (
      select x.ord,
             jsonb_build_object(
               'key', x.e ->> 'key',
               'state', x.e ->> 'state',
               'credit', x.e -> 'credit',
               'weight_tier', case when (x.e ->> 'weight')::numeric >= 18 then 'high'
                                   when (x.e ->> 'weight')::numeric >= 10 then 'medium'
                                   else 'low' end,
               'host_rule', coalesce(
                   (x.e ->> 'key') in ('household', 'gender', 'occupation')
                   or ((x.e ->> 'key') in ('pets', 'food') and (x.e -> 'theirs') = 'false'::jsonb),
                   false),
               'mine', case
                   when x.e ->> 'state' = 'gap' then null
                   else case x.e ->> 'key'
                          when 'budget'   then null
                          when 'location' then null
                          when 'commute'  then null
                          when 'gender'   then null  -- relation only
                          when 'move_in'  then to_jsonb(to_char((x.e ->> 'mine')::date, 'YYYY-MM'))
                          when 'amenities' then to_jsonb(jsonb_array_length(x.e -> 'mine'))
                          else x.e -> 'mine' end
                   end,
               'theirs', case when x.e ->> 'key' = 'commute' then null else x.e -> 'theirs' end,
               'gap_side', case
                   when x.e ->> 'state' <> 'gap' then null
                   when x.e ->> 'key' = 'commute' then 'unknown'
                   when mb.mine_blank and tb.theirs_blank then 'both'
                   when mb.mine_blank then 'seeker'
                   when tb.theirs_blank then 'home'
                   else 'rule' end
             ) as item
        from jsonb_array_elements(coalesce(p_factors, '[]'::jsonb)) with ordinality as x(e, ord)
        cross join lateral (
          select (x.e -> 'mine') is null
                 or (x.e -> 'mine') in ('null'::jsonb, '[]'::jsonb, '""'::jsonb, '"undisclosed"'::jsonb)
                 or ((x.e ->> 'key') = 'budget' and (x.e -> 'mine' ->> 1) is null) as mine_blank
        ) mb
        cross join lateral (
          select (x.e -> 'theirs') is null
                 or (x.e -> 'theirs') in ('null'::jsonb, '[]'::jsonb, '""'::jsonb) as theirs_blank
        ) tb
       where (x.e ->> 'key') <> 'verified'
         and not ((x.e ->> 'key') = 'commute' and not coalesce(p_show_office, false))
    ) m
$fn$;
revoke all on function private.host_safe_factors(jsonb, boolean) from public, anon, authenticated;

-- ------------------------------------------------------------------ 2 + 3
-- Copied from 20261215103623_host_fit_reasons.sql. Changed: the same city
-- gate and the same hidden-seeker rule as seeker_fit_for_host.
create or replace function private.host_view_factors(p_seeker uuid, p_listing uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_host    uuid := auth.uid();
  v_prop    public.properties;
  v_show    boolean;
  v_factors jsonb;
begin
  if v_host is null then
    return '[]'::jsonb;
  end if;
  select p.* into v_prop
    from public.properties p
   where p.id = p_listing and p.host_user_id = v_host;
  if v_prop.id is null then
    return '[]'::jsonb;
  end if;
  if private.seeker_hidden_from_hosts(p_seeker) then
    return '[]'::jsonb;
  end if;
  if private.city_key(v_prop.city) is distinct from private.seeker_city_key(p_seeker) then
    return jsonb_build_array(jsonb_build_object(
      'key', 'location', 'state', 'miss', 'credit', 0, 'weight_tier', 'high',
      'host_rule', false, 'mine', null, 'theirs', v_prop.city, 'gap_side', null));
  end if;
  select o.show_on_profile into v_show
    from public.account_offices o
   where o.user_id = p_seeker
   order by o.is_primary desc, o.updated_at desc
   limit 1;
  select f.factors into v_factors
    from private.flat_fit_as(p_seeker, array[p_listing]) f
   limit 1;
  return private.host_safe_factors(v_factors, coalesce(v_show, false));
end;
$fn$;
revoke all on function private.host_view_factors(uuid, uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ 4
-- Copied from 20261219120000_launch_safety_city.sql. Changed: suspended or
-- deleted accounts get no row.
create or replace function public.seeker_fit_for_host(p_user_ids uuid[])
 returns table(user_id uuid, score integer, band text, estimated boolean, misses_must boolean, listing_id uuid, listing_title text)
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  host uuid := auth.uid();
  s    uuid;
  best record;
  v_cities text[];
begin
  if host is null then
    return;
  end if;
  v_cities := private.host_seeker_cities(host);
  for s in
    select distinct b.user_id
      from public.tenant_brief b
     where b.user_id = any (coalesce(p_user_ids, '{}'::uuid[]))
       and b.user_id <> host
       and not private.seeker_hidden_from_hosts(b.user_id)
       and private.seeker_city_key(b.user_id) = any (v_cities)
       and not exists (
         select 1 from public.blocks k
          where (k.blocker_id = host and k.blocked_user_id = b.user_id)
             or (k.blocker_id = b.user_id and k.blocked_user_id = host))
       and not exists (
         select 1 from public.users u
          where u.id = b.user_id and u.status <> 'active')
  loop
    select f.listing_id, f.score, f.band, f.estimated, f.misses_must, p.title
      into best
      from public.properties p
      cross join lateral private.flat_fit_as(s, array[p.id]) f
     where p.host_user_id = host
       and p.status = 'published'
       and private.city_key(p.city) = private.seeker_city_key(s)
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
$function$;
revoke all on function public.seeker_fit_for_host(uuid[]) from public, anon;
grant execute on function public.seeker_fit_for_host(uuid[]) to authenticated;

-- Copied from 20261223040000_lister_real_data.sql. Changed: suspended or
-- deleted accounts get no rows; rows come in seeker_fit_for_host's order.
create or replace function public.seeker_fit_by_home_for_host(p_user_ids uuid[])
returns table (
  user_id     uuid,
  listing_id  uuid,
  score       integer,
  band        text,
  estimated   boolean,
  misses_must boolean,
  factors     jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_host   uuid := auth.uid();
  v_cities text[];
  v_seeker uuid;
  v_show   boolean;
begin
  if v_host is null then
    return;
  end if;
  v_cities := private.host_seeker_cities(v_host);
  for v_seeker in
    select distinct b.user_id
      from public.tenant_brief b
     where b.user_id = any (coalesce(p_user_ids, '{}'::uuid[]))
       and b.user_id <> v_host
       and not private.seeker_hidden_from_hosts(b.user_id)
       and private.seeker_city_key(b.user_id) = any (v_cities)
       and not exists (
         select 1 from public.blocks k
          where (k.blocker_id = v_host and k.blocked_user_id = b.user_id)
             or (k.blocker_id = b.user_id and k.blocked_user_id = v_host))
       and not exists (
         select 1 from public.users u
          where u.id = b.user_id and u.status <> 'active')
     limit 500
  loop
    v_show := null;
    select o.show_on_profile into v_show
      from public.account_offices o
     where o.user_id = v_seeker
     order by o.is_primary desc, o.updated_at desc
     limit 1;
    return query
      select v_seeker, f.listing_id, f.score, f.band, f.estimated,
             f.misses_must,
             private.host_safe_factors(f.factors, coalesce(v_show, false))
        from public.properties p
        cross join lateral private.flat_fit_as(v_seeker, array[p.id]) f
       where p.host_user_id = v_host
         and p.status = 'published'
         and private.city_key(p.city) = private.seeker_city_key(v_seeker)
       order by f.score desc nulls last, p.id;
  end loop;
end;
$fn$;
revoke all on function public.seeker_fit_by_home_for_host(uuid[]) from public, anon;
grant execute on function public.seeker_fit_by_home_for_host(uuid[]) to authenticated;

commit;
