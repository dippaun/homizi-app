-- HOMIZI staging: listing real data (1223). Safe to run more than once.
-- Same as supabase/migrations/20261223030000_listing_real_data.sql.
begin;

-- Listing real data (listing area, 1223).
--
-- 1. properties.bathrooms, properties.pg_room_count and
--    properties.pg_beds_per_room: real columns for the counts the listing
--    page and the preview show. The app saves them on its feature rows
--    (`wizard:baths`, and `rooms` / `beds_per_room` inside `wizard:pg`) so
--    it keeps working on a project without these columns; a trigger copies
--    them into the columns, and a backfill fills rows saved before.
-- 2. public.listing_view_daily: one row per listing and day with the
--    number of people who opened it (viewers) and every open (opens).
--    record_listing_view keeps it up to date; the owner reads it.
-- 3. get_my_listing_stats: same answer as before, plus per-day saves and
--    interests, opens, and last period's views so the stats page can show
--    a real week-on-week change.
-- Additive only. Nothing existing is dropped.

-- 1. Counts on properties -------------------------------------------------

alter table public.properties
  add column if not exists bathrooms smallint
    check (bathrooms is null or bathrooms between 0 and 20);
alter table public.properties
  add column if not exists pg_room_count smallint
    check (pg_room_count is null or pg_room_count between 1 and 500);
alter table public.properties
  add column if not exists pg_beds_per_room smallint
    check (pg_beds_per_room is null or pg_beds_per_room between 1 and 12);

comment on column public.properties.bathrooms is
  'Bathrooms in the home, from the wizard (wizard:baths). Null when not said.';
comment on column public.properties.pg_room_count is
  'PG rooms, from wizard:pg.rooms. Null when not said or not a PG.';
comment on column public.properties.pg_beds_per_room is
  'PG beds in each room, from wizard:pg.beds_per_room. Null when not said.';

-- A whole number from text, or null when it is not one or out of range.
create or replace function private.small_count(p_value text, p_min int, p_max int)
returns smallint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_text text := btrim(coalesce(p_value, ''));
  v_num int;
begin
  if v_text !~ '^[0-9]{1,4}$' then
    return null;
  end if;
  v_num := v_text::int;
  if v_num < p_min or v_num > p_max then
    return null;
  end if;
  return v_num::smallint;
end;
$$;

-- The value of one key in a JSON text, or null for broken JSON.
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

-- Copies the saved counts of one listing from its feature rows.
create or replace function private.sync_property_counts(p_property_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_baths smallint;
  v_rooms smallint;
  v_beds smallint;
  v_pg text;
begin
  select private.small_count(f.value, 0, 20)
    into v_baths
    from public.property_features f
   where f.property_id = p_property_id
     and f.feature_key = 'wizard:baths';
  select f.value
    into v_pg
    from public.property_features f
   where f.property_id = p_property_id
     and f.feature_key = 'wizard:pg';
  v_rooms := private.small_count(private.json_text_field(v_pg, 'rooms'), 1, 500);
  v_beds := private.small_count(private.json_text_field(v_pg, 'beds_per_room'), 1, 12);
  update public.properties p
     set bathrooms = v_baths,
         pg_room_count = v_rooms,
         pg_beds_per_room = v_beds
   where p.id = p_property_id
     and (p.bathrooms, p.pg_room_count, p.pg_beds_per_room)
         is distinct from (v_baths, v_rooms, v_beds);
end;
$$;

revoke all on function private.sync_property_counts(uuid) from public, anon, authenticated;

create or replace function private.property_features_sync_counts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    perform private.sync_property_counts(old.property_id);
    return old;
  end if;
  perform private.sync_property_counts(new.property_id);
  return new;
end;
$$;

revoke all on function private.property_features_sync_counts() from public, anon, authenticated;

drop trigger if exists property_features_sync_counts_write on public.property_features;
create trigger property_features_sync_counts_write
  after insert or update on public.property_features
  for each row
  when (new.feature_key in ('wizard:baths', 'wizard:pg'))
  execute function private.property_features_sync_counts();

drop trigger if exists property_features_sync_counts_delete on public.property_features;
create trigger property_features_sync_counts_delete
  after delete on public.property_features
  for each row
  when (old.feature_key in ('wizard:baths', 'wizard:pg'))
  execute function private.property_features_sync_counts();

-- Rows saved before this migration.
do $$
declare
  v_id uuid;
begin
  for v_id in
    select distinct f.property_id
      from public.property_features f
     where f.feature_key in ('wizard:baths', 'wizard:pg')
  loop
    perform private.sync_property_counts(v_id);
  end loop;
end;
$$;

-- 2. Daily views -----------------------------------------------------------

create table if not exists public.listing_view_daily (
  property_id uuid not null references public.properties (id) on delete cascade,
  viewed_on date not null,
  viewers integer not null default 0 check (viewers >= 0),
  opens integer not null default 0 check (opens >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (property_id, viewed_on)
);

comment on table public.listing_view_daily is
  'Per listing and day: people who opened it (viewers) and every open (opens). No viewer ids. The owner reads their own rows.';

-- The primary key starts with property_id, which covers the foreign key.
create index if not exists listing_view_daily_day_idx
  on public.listing_view_daily (viewed_on);

alter table public.listing_view_daily enable row level security;

revoke all on public.listing_view_daily from anon, authenticated;
grant select on public.listing_view_daily to authenticated;

drop policy if exists listing_view_daily_owner_select on public.listing_view_daily;
create policy listing_view_daily_owner_select on public.listing_view_daily
  for select to authenticated
  using (
    exists (
      select 1
        from public.properties p
       where p.id = listing_view_daily.property_id
         and p.host_user_id = auth.uid()
    )
  );

drop trigger if exists listing_view_daily_set_updated_at on public.listing_view_daily;
create trigger listing_view_daily_set_updated_at
  before update on public.listing_view_daily
  for each row execute function public.set_updated_at();

-- Days already recorded as one row per viewer.
insert into public.listing_view_daily (property_id, viewed_on, viewers, opens)
select v.property_id, v.viewed_on, count(*)::int, count(*)::int
  from public.listing_views v
 group by v.property_id, v.viewed_on
on conflict (property_id, viewed_on) do update
  set viewers = greatest(public.listing_view_daily.viewers, excluded.viewers),
      opens = greatest(public.listing_view_daily.opens, excluded.opens);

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
  v_new integer := 0;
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
  insert into public.listing_views (viewer_id, property_id, viewed_on)
  values (v_uid, p_property_id, current_date)
  on conflict (viewer_id, property_id, viewed_on) do nothing;
  get diagnostics v_new = row_count;
  insert into public.listing_view_daily (property_id, viewed_on, viewers, opens)
  values (p_property_id, current_date, v_new, 1)
  on conflict (property_id, viewed_on) do update
    set viewers = public.listing_view_daily.viewers + v_new,
        opens = public.listing_view_daily.opens + 1;
  return jsonb_build_object('ok', true, 'recorded', true);
end;
$$;

revoke all on function public.record_listing_view(uuid) from public, anon;
grant execute on function public.record_listing_view(uuid) to authenticated;

-- 3. Owner stats with trends ----------------------------------------------

create or replace function public.get_my_listing_stats(p_property_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_host uuid;
  v_days jsonb;
  v_saves integer;
  v_interests integer;
  v_prev7 integer;
  v_prev30 integer;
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

  select coalesce(jsonb_agg(ordered.day_row order by ordered.day), '[]'::jsonb)
  into v_days
  from (
    select jsonb_build_object(
      'day', series.day::date,
      'views', coalesce(counts.views, 0),
      'opens', greatest(coalesce(daily.opens, 0), coalesce(counts.views, 0)),
      'saves', coalesce(acts.saves, 0),
      'interests', coalesce(acts.likes, 0)
    ) as day_row,
    series.day::date as day
    from generate_series(
      (current_date - 29),
      current_date,
      interval '1 day'
    ) as series(day)
    left join (
      select viewed_on, count(*)::integer as views
      from public.listing_views
      where property_id = p_property_id
      group by viewed_on
    ) counts on counts.viewed_on = series.day::date
    left join public.listing_view_daily daily
      on daily.property_id = p_property_id
     and daily.viewed_on = series.day::date
    left join (
      select created_at::date as day,
             count(*) filter (where action = 'save')::integer as saves,
             count(*) filter (where action = 'like')::integer as likes
      from public.interests
      where target_type = 'property'
        and target_id = p_property_id
        and created_at >= (current_date - 29)
      group by created_at::date
    ) acts on acts.day = series.day::date
  ) ordered;

  select count(*)::integer into v_prev7
  from public.listing_views
  where property_id = p_property_id
    and viewed_on between current_date - 13 and current_date - 7;

  select count(*)::integer into v_prev30
  from public.listing_views
  where property_id = p_property_id
    and viewed_on between current_date - 59 and current_date - 30;

  select count(*)::integer into v_saves
  from public.interests
  where target_type = 'property'
    and target_id = p_property_id
    and action = 'save';

  select count(*)::integer into v_interests
  from public.interests
  where target_type = 'property'
    and target_id = p_property_id
    and action = 'like';

  return jsonb_build_object(
    'ok', true,
    'property_id', p_property_id,
    'days', v_days,
    'prev_views_7', coalesce(v_prev7, 0),
    'prev_views_30', coalesce(v_prev30, 0),
    'saves', coalesce(v_saves, 0),
    'interests', coalesce(v_interests, 0),
    'visit_requests', public.listing_visit_count(p_property_id, v_host)
  );
end;
$$;

comment on function public.get_my_listing_stats(uuid) is
  'Owner-only totals and 30 daily rows (views, opens, saves, interests) for one listing, plus the previous period''s views. Other accounts receive not_owner.';

revoke all on function public.get_my_listing_stats(uuid) from public, anon;
grant execute on function public.get_my_listing_stats(uuid) to authenticated;

commit;

-- Ask PostgREST to see the new columns and table.
notify pgrst, 'reload schema';
