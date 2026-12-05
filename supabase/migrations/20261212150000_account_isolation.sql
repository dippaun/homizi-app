-- =====================================================================
-- HOMIZI · Empty accounts stay empty, and owners see real viewers
-- Migration: 20261212150000_account_isolation.sql
-- Needs:     20261212140000_reciprocal_matches.sql
--
-- NOT APPLIED. Additive. Replaces functions only.
-- An inquiry is a like aimed at this person, not the fact that they
-- have a tenant row. A new account with no likes reports zero.
-- =====================================================================

begin;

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
  from public.interests i
  where i.action = 'like'
    and i.actor_user_id <> v_uid
    and (
      (i.target_type = 'user' and i.target_id = v_uid)
      or (
        i.target_type = 'property'
        and exists (
          select 1 from public.properties p
          where p.id = i.target_id and p.host_user_id = v_uid
        )
      )
      or (
        i.target_type = 'listing_requirement'
        and exists (
          select 1 from public.listing_requirements r
          where r.id = i.target_id and r.user_id = v_uid
        )
      )
    );

  select coalesce(jsonb_agg(jsonb_build_object(
    'city', r.city,
    'budget_min_inr', r.budget_min_inr,
    'budget_max_inr', r.budget_max_inr
  )), '[]'::jsonb)
  into v_requests
  from (
    select coalesce(p.city, '') as city, 0 as budget_min_inr, 0 as budget_max_inr
    from public.interests i
    left join public.properties p
      on i.target_type = 'property' and p.id = i.target_id
    where i.action = 'like'
      and i.actor_user_id <> v_uid
      and (
        (i.target_type = 'user' and i.target_id = v_uid)
        or (i.target_type = 'property' and p.host_user_id = v_uid)
      )
    order by i.created_at desc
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
    select nullif(btrim(ai.public_name), '') as name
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

create or replace function public.listing_viewers(p_property_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_host uuid;
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  select host_user_id into v_host
  from public.properties
  where id = p_property_id;
  if v_host is null or v_host <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'not_owner');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'user_id', v.viewer_id,
    'display_name', coalesce(pr.display_name, ''),
    'viewed_on', v.viewed_on
  ) order by v.viewed_on desc, v.created_at desc), '[]'::jsonb)
  into v_rows
  from (
    select viewer_id, viewed_on, created_at
    from public.listing_views
    where property_id = p_property_id
    order by viewed_on desc, created_at desc
    limit 50
  ) v
  left join public.profiles pr on pr.user_id = v.viewer_id;
  return jsonb_build_object('ok', true, 'viewers', v_rows);
end;
$fn$;

revoke all on function public.listing_viewers(uuid) from public, anon;
grant execute on function public.listing_viewers(uuid) to authenticated;

create or replace function public.list_property_interests(p_property_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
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
      coalesce(mp.public_name, pr.display_name, '') as display_name,
      coalesce(mp.occupation_type, pr.occupation, '') as occupation,
      coalesce(mp.about, pr.public_bio, '') as public_bio,
      coalesce(mp.avatar_path, pr.avatar_path) as avatar_path,
      mp.age::text as age_range,
      rt.budget_min_inr,
      rt.budget_max_inr,
      rt.move_in_date,
      array_remove(array[l.food, l.smoking, l.drinking, l.sleep_schedule, l.guests, l.cooking], null) as lifestyle
    from public.interests i
    left join public.member_profile mp on mp.user_id = i.actor_user_id
    left join public.profiles pr on pr.user_id = i.actor_user_id
    left join public.role_tenant rt on rt.user_id = i.actor_user_id
    left join public.role_tenant_lifestyle l on l.user_id = i.actor_user_id
    where i.target_type = 'property'
      and i.target_id = p_property_id
      and i.action = 'like'
      and i.actor_user_id <> v_uid
    order by i.actor_user_id, i.updated_at desc
  ) t;
  return jsonb_build_object('ok', true, 'tenants', v_rows);
end;
$fn$;

revoke all on function public.list_property_interests(uuid) from public, anon;
grant execute on function public.list_property_interests(uuid) to authenticated;

commit;
