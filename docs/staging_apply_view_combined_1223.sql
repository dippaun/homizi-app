-- Staging: paste AFTER staging_apply_listing_1223.sql and staging_apply_feed_1223.sql. Safe to run twice.
-- One record_listing_view for both 23 Dec changes.
-- 20261223030000 (listing) counted daily viewers and opens in
-- listing_view_daily; 20261223050000 (feed) replaced the function to keep
-- the view time and per-day open count on listing_views, which dropped
-- the daily counts. This version does both.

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
  v_first boolean := false;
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
        view_count = public.listing_views.view_count + 1
  returning (xmax = 0) into v_first;
  insert into public.listing_view_daily (property_id, viewed_on, viewers, opens)
  values (p_property_id, current_date, case when v_first then 1 else 0 end, 1)
  on conflict (property_id, viewed_on) do update
    set viewers = public.listing_view_daily.viewers
          + case when v_first then 1 else 0 end,
        opens = public.listing_view_daily.opens + 1;
  return jsonb_build_object('ok', true, 'recorded', true);
end;
$$;

revoke all on function public.record_listing_view(uuid) from public, anon;
grant execute on function public.record_listing_view(uuid) to authenticated;
