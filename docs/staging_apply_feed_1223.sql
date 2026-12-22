-- HOMIZI staging apply · feed area · 23 Dec 2026
-- Paste into the staging SQL editor. Safe to run twice.
-- Same as supabase/migrations/20261223050000_feed_viewed_times.sql.

-- =====================================================================
-- HOMIZI · Recently viewed shows real view times
-- Migration: 20261223050000_feed_viewed_times.sql
--
-- The Recently viewed canvas groups homes under "Today" and "This week",
-- shows the time of the last look ("10:42", "Tue") and "Viewed 3 times".
-- listing_views kept one row per viewer, home and day with no time and no
-- count, so none of that could be shown.
--
-- 1. listing_views gets last_viewed_at (time of the latest open that day)
--    and view_count (opens that day). Rows written before this migration
--    keep last_viewed_at null: their time is not known and the app shows
--    only the day. Their view_count is 1, the one open that is known.
-- 2. record_listing_view keeps every rule it had (signed in, published,
--    not blocked, not your own home) and now, on a second open the same
--    day, moves last_viewed_at and adds one to view_count.
-- 3. public.my_recently_viewed(p_limit) lists the caller's own viewed homes,
--    newest first: last time, last day and total opens. It runs as the
--    caller (security invoker), so the listing_views RLS policy (viewer_id =
--    auth.uid()) still decides what is returned.
-- 4. saved_search_new_count no longer counts the person's own homes or
--    homes whose live window has ended (see part 4 below).
--
-- Safe to run twice. Test: supabase/tests/S65_feed.sql.
-- =====================================================================

alter table public.listing_views
  add column if not exists last_viewed_at timestamptz;

alter table public.listing_views
  alter column last_viewed_at set default now();

alter table public.listing_views
  add column if not exists view_count integer not null default 1;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'listing_views_view_count_positive'
      and conrelid = 'public.listing_views'::regclass
  ) then
    alter table public.listing_views
      add constraint listing_views_view_count_positive check (view_count >= 1);
  end if;
end $$;

comment on column public.listing_views.last_viewed_at is
  'Time of the latest open on viewed_on. Null for rows written before 23 Dec 2026.';
comment on column public.listing_views.view_count is
  'Opens on viewed_on by this viewer. At least 1.';

create or replace function public.record_listing_view(p_property_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_host uuid;
  v_status public.listing_status;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  select host_user_id, status
  into v_host, v_status
  from public.properties
  where id = p_property_id;
  if v_host is null or v_status is distinct from 'published' then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if public.is_blocked_with(v_host) then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_host = v_uid then
    return jsonb_build_object('ok', true, 'recorded', false);
  end if;
  insert into public.listing_views (
    viewer_id, property_id, viewed_on, last_viewed_at, view_count
  )
  values (v_uid, p_property_id, current_date, now(), 1)
  on conflict (viewer_id, property_id, viewed_on) do update
    set last_viewed_at = now(),
        view_count = public.listing_views.view_count + 1;
  return jsonb_build_object('ok', true, 'recorded', true);
end;
$$;

revoke all on function public.record_listing_view(uuid) from public, anon;
grant execute on function public.record_listing_view(uuid) to authenticated;

create or replace function public.my_recently_viewed(p_limit integer default 30)
returns table (
  property_id uuid,
  last_viewed_at timestamptz,
  last_viewed_on date,
  views integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  select v.property_id,
         max(v.last_viewed_at) filter (
           where v.viewed_on = (
             select max(v2.viewed_on)
             from public.listing_views v2
             where v2.viewer_id = v.viewer_id
               and v2.property_id = v.property_id
           )
         ) as last_viewed_at,
         max(v.viewed_on) as last_viewed_on,
         sum(v.view_count)::integer as views
  from public.listing_views v
  where v.viewer_id = auth.uid()
  group by v.viewer_id, v.property_id
  order by max(v.viewed_on) desc,
           max(v.last_viewed_at) desc nulls last,
           v.property_id
  limit least(greatest(coalesce(p_limit, 30), 1), 100);
$$;

comment on function public.my_recently_viewed(integer) is
  'The caller''s viewed homes, newest first, with the last open time (null when unknown) and total opens. Runs under listing_views RLS.';

revoke all on function public.my_recently_viewed(integer) from public, anon;
grant execute on function public.my_recently_viewed(integer) to authenticated;

-- ---------------------------------------------------------------------
-- 4. Saved searches: "N new homes" counts only homes the person can see.
--    saved_search_new_count counted the person's own listings and homes
--    whose live window (published_until) had ended, so the badge could
--    promise homes the results never show. The live body is edited in
--    place, like 20261219160000: two conditions are added after its
--    "where p.status = 'published'" line. Nothing else changes. If that
--    line is not found exactly once, nothing changes and a notice is
--    raised.
-- ---------------------------------------------------------------------
do $mig$
declare
  def text := pg_get_functiondef('public.saved_search_new_count(uuid)'::regprocedure);
  anchor text := E'  where p.status = ''published''\n';
  added text := E'    -- 23 Dec 2026: never your own home, never an expired one.\n'
             || E'    and p.host_user_id <> v_user\n'
             || E'    and (p.published_until is null or p.published_until > now())\n';
  found integer;
begin
  if position(added in def) > 0 then
    raise notice 'saved_search_new_count already skips own and expired homes';
    return;
  end if;
  found := (length(def) - length(replace(def, anchor, ''))) / length(anchor);
  if found <> 1 then
    raise notice 'saved_search_new_count: anchor found % times, left unchanged', found;
    return;
  end if;
  execute replace(def, anchor, anchor || added);
end
$mig$;
