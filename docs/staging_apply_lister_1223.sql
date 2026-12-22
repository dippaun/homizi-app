-- Staging: lister real data (owners, PG owners, brokers). Paste whole file into the staging SQL editor.
-- Idempotent: create or replace only; safe to run twice. Same body as
-- supabase/migrations/20261223040000_lister_real_data.sql.

-- Real seeker data for owners, PG owners and brokers (lister screens).
--
-- Additive: three read-only RPCs and one private helper. No table, column,
-- policy or score changes. Scores stay with seeker_fit_for_host /
-- seeker_fit_reasons_for_host (flat_fit's engine, the seeker's own side).
--
-- 1. private.host_seeker_reach(host, person): why a host may see a person:
--      'list' : a seeker the host's own lists already show (host_live_seekers
--               rules: tenant brief, visible to hosts, same city as the
--               host's published homes, else their own city)
--      'lead' : a person who liked or asked to visit one of the host's homes
--      null   : neither, or a block either way, or a suspended account.
--
-- 2. public.host_seeker_cards(p_user_ids uuid[]): the card fields a host's
--    seeker lists were missing: public name, photo path, age (only when the
--    person shows their age on their profile: member_profile.age, never the
--    date of birth), occupation, ID verified, and, for 'list' seekers only,
--    food, smoking, pets, move-in day and budget (the same brief fields
--    host_live_seekers already returns). No phone, email or date of birth.
--
-- 3. public.host_seeker_demand(): real counts for the done pages and the
--    partner desk: how many seekers the caller can see (same rules as
--    host_live_seekers), how many want a PG or a shared room, and how many
--    joined in the last 7 days. Counts only, no people.
--
-- 4. public.host_lead_extras(p_lead_ids uuid[]): for the caller's own leads,
--    the person's latest chat message to them (hidden when it carries a phone
--    number or email: public.contains_contact_text, the chat's own rule), the
--    visit request's status and asked-for times (proposed_slots), and the
--    person's public photo and shown age.
--
-- 5. public.my_listing_view_weeks(): for each of the caller's own homes, the
--    views in the last 7 India days and the 7 before (listing_views), so My
--    listings can show "this week" and the change. Counts only, no viewers.
--
-- 6. public.seeker_fit_by_home_for_host(p_user_ids uuid[]): the same engine
--    and the same gate as seeker_fit_for_host, but one row per seeker and
--    per published home of the caller in the seeker's city (not only the
--    best one), with the owner-safe factors (private.host_safe_factors).
--    An owner with two homes then sees each seeker's own score for the home
--    they picked. The best row equals seeker_fit_for_host's row.
--
-- Needs 20261219120000_launch_safety_city.sql (private.seeker_city_key,
-- private.host_seeker_cities, private.seeker_hidden_from_hosts) and
-- 20261215103623_host_fit_reasons.sql (private.host_safe_factors).
-- Test: supabase/tests/S64_lister_real_data.sql.

begin;

-- ------------------------------------------------------------------ 1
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
    when exists (select 1 from public.tenant_brief b where b.user_id = p_user)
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

-- ------------------------------------------------------------------ 2
create or replace function public.host_seeker_cards(p_user_ids uuid[])
returns table (
  user_id        uuid,
  display_name   text,
  avatar_path    text,
  age            integer,
  occupation     text,
  id_verified    boolean,
  food           text,
  smoking        text,
  pets           text,
  move_in_date   date,
  budget_min_inr integer,
  budget_max_inr integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with asked as (
    select distinct x.id
      from unnest(coalesce(p_user_ids, '{}'::uuid[])) as x(id)
     limit 500
  ),
  seen as (
    select a.id, private.host_seeker_reach((select auth.uid()), a.id) as reach
      from asked a
  )
  select m.user_id,
         m.public_name,
         m.avatar_path,
         m.age,
         m.occupation_type,
         coalesce(m.id_verified, false),
         case when s.reach = 'list'
              then nullif(m.lifestyle ->> 'food', 'undisclosed') end,
         case when s.reach = 'list'
              then nullif(m.lifestyle ->> 'smoking', 'undisclosed') end,
         case when s.reach = 'list' then t.pets end,
         case when s.reach = 'list' then t.move_in_date end,
         case when s.reach = 'list' then t.budget_min_inr end,
         case when s.reach = 'list' then t.budget_max_inr end
    from seen s
    join private.member_profile_src m on m.user_id = s.id
    left join public.role_tenant t on t.user_id = s.id
   where s.reach is not null
$fn$;

revoke all on function public.host_seeker_cards(uuid[]) from public, anon;
grant execute on function public.host_seeker_cards(uuid[]) to authenticated;

comment on function public.host_seeker_cards(uuid[]) is
  'Card fields for seekers a host can already see (their lists) or who reached out about their homes: public name, photo, shown age, occupation, ID verified; brief fields only for listed seekers. No phone, email or date of birth.';

-- ------------------------------------------------------------------ 3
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

comment on function public.host_seeker_demand() is
  'Counts of the seekers the caller can see (host_live_seekers rules): all, wanting a PG or shared room, joined in 7 days. Counts only.';

-- ------------------------------------------------------------------ 4
create or replace function public.host_lead_extras(p_lead_ids uuid[])
returns table (
  lead_id      uuid,
  message      text,
  message_at   timestamptz,
  visit_status text,
  visit_slots  timestamptz[],
  avatar_path  text,
  age          integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select l.id,
         case when msg.body is null or public.contains_contact_text(msg.body)
              then null
              else left(btrim(msg.body), 280) end,
         case when msg.body is null or public.contains_contact_text(msg.body)
              then null
              else msg.created_at end,
         v.status,
         v.slots,
         m.avatar_path,
         m.age
    from public.owner_leads l
    join public.properties p
      on p.id = l.property_id
     and p.host_user_id = (select auth.uid())
    left join private.member_profile_src m on m.user_id = l.person_user_id
    left join lateral (
      select g.body, g.created_at
        from public.matches mt
        join public.conversations c on c.match_id = mt.id
        join public.messages g on g.conversation_id = c.id
       where mt.participant_a = least(l.person_user_id, p.host_user_id)
         and mt.participant_b = greatest(l.person_user_id, p.host_user_id)
         and (c.listing_id is null or c.listing_id = l.property_id)
         and g.sender_id = l.person_user_id
         and g.status <> 'hidden'
       order by g.created_at desc
       limit 1
    ) msg on true
    left join lateral (
      select r.status::text as status,
             array(
               select (s.value ->> 'starts_at')::timestamptz
                 from jsonb_array_elements(r.proposed_slots) s
                order by 1
             ) as slots
        from public.visit_requests r
       where (l.kind = 'visit'::public.owner_lead_kind and r.id = l.source_id)
          or (l.kind <> 'visit'::public.owner_lead_kind
              and r.property_id = l.property_id
              and r.requester_id = l.person_user_id)
       order by r.created_at desc
       limit 1
    ) v on true
   where l.id = any (coalesce(p_lead_ids, '{}'::uuid[]))
     and not exists (
       select 1 from public.blocks k
        where (k.blocker_id = p.host_user_id and k.blocked_user_id = l.person_user_id)
           or (k.blocker_id = l.person_user_id and k.blocked_user_id = p.host_user_id))
$fn$;

revoke all on function public.host_lead_extras(uuid[]) from public, anon;
grant execute on function public.host_lead_extras(uuid[]) to authenticated;

comment on function public.host_lead_extras(uuid[]) is
  'For the caller''s own leads: the person''s latest chat message (hidden when it has a phone number or email), the visit request status and asked-for times, public photo and shown age.';

-- ------------------------------------------------------------------ 5
create or replace function public.my_listing_view_weeks()
returns table (
  property_id     uuid,
  views_this_week integer,
  views_last_week integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with today as (
    select (now() at time zone 'Asia/Kolkata')::date as d
  )
  select p.id,
         count(v.property_id) filter (where v.viewed_on > t.d - 7)::integer,
         count(v.property_id) filter (
           where v.viewed_on <= t.d - 7 and v.viewed_on > t.d - 14)::integer
    from public.properties p
    cross join today t
    left join public.listing_views v
      on v.property_id = p.id
     and v.viewed_on > t.d - 14
   where (select auth.uid()) is not null
     and p.host_user_id = (select auth.uid())
   group by p.id
$fn$;

revoke all on function public.my_listing_view_weeks() from public, anon;
grant execute on function public.my_listing_view_weeks() to authenticated;

comment on function public.my_listing_view_weeks() is
  'Views on the caller''s own homes in the last 7 India days and the 7 before. Counts only, no viewer ids.';

-- ------------------------------------------------------------------ 6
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
  -- Only seekers the host can already see in host_live_seekers.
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
     limit 500
  loop
    -- Same primary-office pick as private.host_view_factors.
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
         and private.city_key(p.city) = private.seeker_city_key(v_seeker);
  end loop;
end;
$fn$;

revoke all on function public.seeker_fit_by_home_for_host(uuid[]) from public, anon;
grant execute on function public.seeker_fit_by_home_for_host(uuid[]) to authenticated;

comment on function public.seeker_fit_by_home_for_host(uuid[]) is
  'seeker_fit_for_host for every published home of the caller in the seeker''s city, not only the best, with owner-safe factors. Same engine (flat_fit_as), same gate. No answers, phone or email.';

commit;
