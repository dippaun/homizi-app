-- Commute to my office shown on the very first card (HOM-93 plan, DRAFT, not applied).
--
-- Needs 20261215120000_one_office_source.sql first (the one office row).
--
-- 1. public.commute_to_my_office(listing_ids): one call for a whole page of
--    cards. Returns the straight-line km and the estimate from the SAME formula
--    flat_fit_as already uses for the Commute factor (private.km +
--    private.commute_minutes), so the minutes on a card and the minutes inside
--    the match % can never disagree. No Google call, no waiting.
-- 2. public.office_commute_cache: the measured Google time for one (office,
--    home, travel mode), saved once and reused on every later view. The app
--    measures only the cards on screen, in one batched request, and saves
--    the result with public.save_measured_commute.
-- A home or office that moves makes the cached time stale, and it is then
-- ignored (the coordinates it was measured for are stored beside it).
-- flat_fit, flatmate_fit and seeker_fit_for_host are NOT changed.

create table if not exists public.office_commute_cache (
  office_id uuid not null references public.account_offices(id) on delete cascade,
  listing_id uuid not null references public.properties(id) on delete cascade,
  transport_mode text not null,
  minutes integer not null check (minutes between 1 and 600),
  meters integer not null check (meters between 1 and 400000),
  office_lat double precision not null,
  office_lng double precision not null,
  listing_lat numeric not null,
  listing_lng numeric not null,
  source text not null default 'google' check (source = 'google'),
  measured_at timestamptz not null default now(),
  primary key (office_id, listing_id, transport_mode)
);
create index if not exists office_commute_cache_listing on public.office_commute_cache (listing_id);
alter table public.office_commute_cache enable row level security;
-- Own rows only, read-only for the app. Writes go through save_measured_commute.
drop policy if exists office_commute_cache_own_select on public.office_commute_cache;
create policy office_commute_cache_own_select on public.office_commute_cache
  for select to authenticated
  using (exists (select 1 from public.account_offices o
                  where o.id = office_id and o.user_id = (select auth.uid())));
revoke all on public.office_commute_cache from anon, authenticated;
grant select on public.office_commute_cache to authenticated;

create or replace function public.commute_to_my_office(p_listing_ids uuid[])
returns table(
  listing_id uuid,
  office_label text,
  organisation_name text,
  transport_mode text,
  km numeric,
  estimated_minutes integer,
  measured_minutes integer,
  measured_meters integer,
  max_commute_minutes integer,
  within_limit boolean
)
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $$
  with me as (
    select o.id, o.area, o.organisation_name, o.latitude, o.longitude,
           o.transport_mode, o.max_commute_minutes
      from public.account_offices o
     where o.user_id = auth.uid() and o.is_primary
  )
  select p.id,
         me.area,
         me.organisation_name,
         me.transport_mode,
         case when me.latitude is not null and p.approx_latitude is not null
              then round(private.km(me.latitude, me.longitude,
                         p.approx_latitude::float8, p.approx_longitude::float8)::numeric, 1) end,
         case when me.latitude is not null and p.approx_latitude is not null
              then private.commute_minutes(private.km(me.latitude, me.longitude,
                         p.approx_latitude::float8, p.approx_longitude::float8), me.transport_mode) end,
         c.minutes,
         c.meters,
         me.max_commute_minutes::int,
         case when me.latitude is null or p.approx_latitude is null then null
              else coalesce(c.minutes,
                     private.commute_minutes(private.km(me.latitude, me.longitude,
                         p.approx_latitude::float8, p.approx_longitude::float8), me.transport_mode))
                   <= me.max_commute_minutes end
    from unnest(p_listing_ids) as ids(id)
    join public.properties p on p.id = ids.id and p.status = 'published'
    cross join me
    left join public.office_commute_cache c
           on c.office_id = me.id and c.listing_id = p.id
          and c.transport_mode = me.transport_mode
          and c.office_lat = me.latitude and c.office_lng = me.longitude
          and c.listing_lat = p.approx_latitude and c.listing_lng = p.approx_longitude;
$$;
revoke all on function public.commute_to_my_office(uuid[]) from public, anon;
grant execute on function public.commute_to_my_office(uuid[]) to authenticated;

create or replace function public.save_measured_commute(
  p_listing_id uuid, p_minutes integer, p_meters integer)
returns void
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
declare
  o public.account_offices;
  p public.properties;
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '42501'; end if;
  select * into o from public.account_offices where user_id = auth.uid() and is_primary;
  if not found or o.latitude is null then
    raise exception 'Add your office or college place first' using errcode = '22023';
  end if;
  select * into p from public.properties where id = p_listing_id and status = 'published';
  if not found or p.approx_latitude is null then
    raise exception 'That home has no location to measure' using errcode = '22023';
  end if;
  if p_minutes is null or p_minutes not between 1 and 600
     or p_meters is null or p_meters not between 1 and 400000 then
    raise exception 'That measurement is not valid' using errcode = '22023';
  end if;
  insert into public.office_commute_cache
    (office_id, listing_id, transport_mode, minutes, meters,
     office_lat, office_lng, listing_lat, listing_lng)
  values (o.id, p.id, o.transport_mode, p_minutes, p_meters,
          o.latitude, o.longitude, p.approx_latitude, p.approx_longitude)
  on conflict (office_id, listing_id, transport_mode) do update
    set minutes = excluded.minutes, meters = excluded.meters,
        office_lat = excluded.office_lat, office_lng = excluded.office_lng,
        listing_lat = excluded.listing_lat, listing_lng = excluded.listing_lng,
        measured_at = now();
end;
$$;
revoke all on function public.save_measured_commute(uuid, integer, integer) from public, anon;
grant execute on function public.save_measured_commute(uuid, integer, integer) to authenticated;
