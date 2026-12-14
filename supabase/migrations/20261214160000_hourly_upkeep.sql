-- HOM-68 part 3: background loop.
-- Uses pg_cron (available on the free plan). One job, every hour at :05,
-- runs private.hourly_upkeep(), which:
--  a) expires published homes whose published_until has passed and tells
--     the owner ("Your listing in Kothrud expired — renew?"). Renew is the
--     existing set_my_listing_status(id, 'renew'): +30 days. Every home feed
--     and the properties policy already ignore a home past published_until,
--     even before the job runs;
--  b) reminds both people once when a match with no message is 24 hours
--     from closing (48 hours in), and closes it at 72 hours
--     (status 'unmatched', closed_reason 'expired'). extend_match() adds
--     72 hours once per match. Only matches made after this migration get a
--     deadline; older ones are left alone;
--  c) logs new homes matching each saved search since the last run and sends
--     at most one push per member per day (saved_search_digest);
--  d) builds tomorrow's Best pick (daily_picks) for each seeker active in the
--     last 7 days who has none yet. Part 4 swaps the score for mutual_fit.
-- Idempotent: an advisory lock, state columns and on-conflict guards make a
-- second run in the same hour change nothing. Every run logs one
-- audit_events row ('hourly_upkeep') with counts only.

create extension if not exists pg_cron;

-- Notice types for the loop.
alter table public.notifications drop constraint if exists notifications_type;
alter table public.notifications add constraint notifications_type check (
  type = any (array[
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like', 'listing_expired', 'match_reminder',
    'saved_search_digest'
  ]::text[])
);

create or replace function public.notification_category(p_type text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_type in ('match', 'like', 'match_reminder') then 'matches'
    when p_type = 'message' then 'chat'
    when p_type in (
      'visit_requested', 'visit_accepted', 'visit_declined', 'visit_cancelled'
    ) then 'visits'
    when p_type in (
      'listing_interest', 'photo_request', 'saved_search_match',
      'listing_expired', 'saved_search_digest'
    ) then 'listings'
    else 'system'
  end;
$$;


create or replace function public.enqueue_notification(
  p_user_id uuid,
  p_type text,
  p_payload jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_user_id is null then
    return;
  end if;
  if p_type not in (
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like',
    'listing_expired', 'match_reminder', 'saved_search_digest'
  ) then
    return;
  end if;
  if not public.notification_allowed(p_user_id, p_type) then
    return;
  end if;
  if p_type in ('saved_search_match', 'saved_search_digest') then
    if not (p_payload ? 'saved_search_id' and (p_payload - 'saved_search_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type in ('listing_interest', 'photo_request', 'listing_expired') then
    if not (p_payload ? 'property_id' and (p_payload - 'property_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type = 'deposit_reminder' then
    if not (p_payload ? 'deposit_id' and (p_payload - 'deposit_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type = 'like' then
    if not (p_payload ? 'interest_id' and (p_payload - 'interest_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_payload ?| array['property_id', 'deposit_id', 'saved_search_id', 'interest_id']
    or not (p_payload ? 'match_id') then
    return;
  end if;
  if not public.notification_payload_ok(p_payload) then
    return;
  end if;
  insert into public.notifications (user_id, type, payload_minimal)
  values (p_user_id, p_type, p_payload);
end;
$$;


revoke all on function public.enqueue_notification(uuid, text, jsonb) from public, anon, authenticated;

create or replace function public.push_allowed(p_user_id uuid, p_type text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_user_id is null or p_type not in (
    'like', 'match', 'message', 'listing_interest', 'visit_requested',
    'visit_accepted', 'visit_declined', 'visit_cancelled',
    'listing_expired', 'match_reminder', 'saved_search_digest'
  ) then
    return false;
  end if;
  if not public.notification_allowed(p_user_id, p_type) then
    return false;
  end if;
  if p_type = 'message' and private.recently_active(p_user_id, interval '2 minutes') then
    return false;
  end if;
  return true;
end;
$$;


revoke all on function public.push_allowed(uuid, text) from public, anon, authenticated;
grant execute on function public.push_allowed(uuid, text) to service_role;

create or replace function public.push_payload(p_notification_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_n public.notifications;
  v_other uuid;
  v_name text;
  v_locality text;
  v_title text;
  v_body text;
begin
  if auth.uid() is not null
     or coalesce(current_setting('role', true), '') in ('authenticated', 'anon') then
    raise exception 'push_payload is for the push service only' using errcode = '42501';
  end if;
  select * into v_n from public.notifications where id = p_notification_id;
  if v_n.id is null then
    return jsonb_build_object('send', false, 'reason', 'missing');
  end if;
  if not public.push_allowed(v_n.user_id, v_n.type) then
    return jsonb_build_object('send', false, 'reason', 'preference');
  end if;
  if v_n.payload_minimal ? 'match_id' then
    select case when m.participant_a = v_n.user_id then m.participant_b else m.participant_a end
      into v_other
    from public.matches m
    where m.id::text = v_n.payload_minimal ->> 'match_id';
  end if;
  if v_other is not null then
    v_name := split_part(btrim(coalesce(
      (select nullif(btrim(ai.public_name), '') from public.account_identity ai where ai.user_id = v_other),
      (select nullif(btrim(ai.first_name), '') from public.account_identity ai where ai.user_id = v_other),
      (select nullif(btrim(p.first_name), '') from public.profiles p where p.user_id = v_other),
      (select nullif(btrim(p.display_name), '') from public.profiles p where p.user_id = v_other)
    )), ' ', 1);
    if v_name is not null and (
      v_name = '' or char_length(v_name) > 30 or v_name ~ '[0-9@]'
      or private.has_contact_details(v_name)
    ) then
      v_name := null;
    end if;
  end if;
  if v_n.type in ('listing_interest', 'listing_expired') then
    select pr.locality into v_locality
    from public.properties pr
    where pr.id::text = v_n.payload_minimal ->> 'property_id';
    if v_locality ~ '[0-9@]' then
      v_locality := null;
    end if;
  end if;
  v_title := case v_n.type
    when 'like' then 'Someone liked your profile'
    when 'match' then coalesce('New match with ' || v_name, 'New match on HOMIZI')
    when 'message' then coalesce('New message from ' || v_name, 'New message on HOMIZI')
    when 'listing_interest' then coalesce('Someone liked your home in ' || v_locality, 'Someone liked your home')
    when 'listing_expired' then coalesce('Your listing in ' || v_locality || ' expired — renew?', 'Your listing expired — renew?')
    when 'match_reminder' then coalesce('Your match with ' || v_name || ' closes in 24 hours', 'A match closes in 24 hours')
    when 'saved_search_digest' then 'New homes match your saved search'
    else 'Visit update on HOMIZI'
  end;
  v_body := case v_n.type
    when 'like' then 'Open HOMIZI to see who.'
    when 'match' then 'Say hello in HOMIZI.'
    when 'message' then 'Open the chat in HOMIZI.'
    when 'listing_interest' then 'Open HOMIZI to see who.'
    when 'listing_expired' then 'Renew to keep it live for 30 more days.'
    when 'match_reminder' then 'Say hello, or extend it by 3 days.'
    when 'saved_search_digest' then 'Open HOMIZI to see them.'
    else 'Open HOMIZI to see the visit.'
  end;
  return jsonb_build_object(
    'send', true,
    'user_id', v_n.user_id,
    'type', v_n.type,
    'title', v_title,
    'body', v_body,
    'link', case
      when v_n.type in ('message', 'match') then '/chats'
      when v_n.type in ('like', 'listing_interest') then '/likes'
      when v_n.type = 'saved_search_digest' then '/saved-searches'
      else '/notifications'
    end,
    'action', case v_n.type
      when 'listing_expired' then 'renew'
      when 'match_reminder' then 'extend'
    end,
    'action_label', case v_n.type
      when 'listing_expired' then 'Renew'
      when 'match_reminder' then 'Extend'
    end
  );
end;
$$;


revoke all on function public.push_payload(uuid) from public, anon, authenticated;
grant execute on function public.push_payload(uuid) to service_role;

-- a) Feeds ignore a home past published_until right away.
create or replace function public.public_listings()
 RETURNS TABLE(id uuid, host_user_id uuid, title text, locality text, city text, rent_inr integer, deposit_inr integer, maintenance_inr integer, brokerage_inr integer, furnishing furnishing, property_type property_type, occupancy_max smallint, available_from date, published_at timestamp with time zone, area_sqft integer, preferred_tenants text[], parking boolean, pets_allowed boolean, non_veg_allowed boolean, gated_society boolean, floor_no smallint, total_floors smallint, approx_latitude numeric, approx_longitude numeric, listing_verified boolean, listed_by text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $fn$
  select
    p.id,
    p.host_user_id,
    p.title,
    p.locality,
    p.city,
    p.rent_inr,
    p.deposit_inr,
    p.maintenance_inr,
    p.brokerage_inr,
    p.furnishing,
    p.property_type,
    p.occupancy_max,
    p.available_from,
    p.published_at,
    p.area_sqft,
    p.preferred_tenants,
    p.parking,
    p.pets_allowed,
    p.non_veg_allowed,
    p.gated_society,
    p.floor_no,
    p.total_floors,
    p.approx_latitude,
    p.approx_longitude,
    p.listing_verified,
    p.listed_by
  from public.properties p
  where p.status = 'published'::public.listing_status
    and not public.is_blocked_with(p.host_user_id)
    and (p.published_until is null or p.published_until > now());
$fn$;


create or replace function private.published_listing_rows()
 RETURNS TABLE(id uuid, host_user_id uuid, title text, locality text, city text, rent_inr integer, deposit_inr integer, maintenance_inr integer, brokerage_inr integer, furnishing furnishing, property_type property_type, occupancy_max smallint, available_from date, published_at timestamp with time zone, area_sqft integer, preferred_tenants text[], parking boolean, pets_allowed boolean, non_veg_allowed boolean, gated_society boolean, floor_no smallint, total_floors smallint, approx_latitude numeric, approx_longitude numeric, listing_verified boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $fn$
  select
    p.id,
    p.host_user_id,
    p.title,
    p.locality,
    p.city,
    p.rent_inr,
    p.deposit_inr,
    p.maintenance_inr,
    p.brokerage_inr,
    p.furnishing,
    p.property_type,
    p.occupancy_max,
    p.available_from,
    p.published_at,
    p.area_sqft,
    p.preferred_tenants,
    p.parking,
    p.pets_allowed,
    p.non_veg_allowed,
    p.gated_society,
    p.floor_no,
    p.total_floors,
    p.approx_latitude,
    p.approx_longitude,
    p.listing_verified
  from public.properties p
  where p.status = 'published'
    and not public.is_blocked_with(p.host_user_id)
    and (p.published_until is null or p.published_until > now());
$fn$;


drop policy if exists properties_select on public.properties;
create policy properties_select on public.properties
  for select to authenticated
  using (
    host_user_id = auth.uid()
    or (
      status = 'published'::public.listing_status
      and not public.is_blocked_with(host_user_id)
      and (published_until is null or published_until > now())
    )
  );

-- b) Match deadlines.
alter table public.matches add column if not exists expires_at timestamptz;
alter table public.matches add column if not exists extended_at timestamptz;
alter table public.matches add column if not exists reminded_at timestamptz;
alter table public.matches add column if not exists closed_reason text;

comment on column public.matches.expires_at is
  'A match with no message closes here (72 hours after it was made, +72 once with extend_match).';

create or replace function private.match_deadline()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.status = 'active'::public.match_status then
      new.expires_at := coalesce(new.expires_at, now() + interval '72 hours');
    end if;
  elsif new.status = 'active'::public.match_status
        and old.status is distinct from new.status then
    new.expires_at := now() + interval '72 hours';
    new.extended_at := null;
    new.reminded_at := null;
    new.closed_reason := null;
  end if;
  return new;
end;
$$;

revoke all on function private.match_deadline() from public, anon, authenticated;

drop trigger if exists matches_deadline on public.matches;
create trigger matches_deadline
  before insert or update of status on public.matches
  for each row execute function private.match_deadline();

create or replace function private.match_has_message(p_match uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversations c
    join public.messages msg on msg.conversation_id = c.id
    where c.match_id = p_match
  );
$$;

revoke all on function private.match_has_message(uuid) from public, anon, authenticated;

create or replace function public.extend_match(p_match_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_match public.matches;
begin
  if v_uid is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  select * into v_match from public.matches where id = p_match_id for update;
  if v_match.id is null or v_uid not in (v_match.participant_a, v_match.participant_b) then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_match.status <> 'active'::public.match_status or v_match.expires_at is null then
    return jsonb_build_object('ok', false, 'error', 'closed');
  end if;
  if v_match.extended_at is not null then
    return jsonb_build_object('ok', false, 'error', 'already_extended');
  end if;
  update public.matches
     set expires_at = expires_at + interval '72 hours',
         extended_at = now()
   where id = p_match_id
  returning * into v_match;
  return jsonb_build_object('ok', true, 'expires_at', v_match.expires_at);
end;
$$;

revoke all on function public.extend_match(uuid) from public, anon;
grant execute on function public.extend_match(uuid) to authenticated;

-- c) One saved-search push per member per day.
create table if not exists private.saved_search_push_log (
  user_id uuid not null references public.users (id) on delete cascade,
  sent_on date not null,
  primary key (user_id, sent_on)
);

-- d) Best pick per day.
create table if not exists public.daily_picks (
  user_id uuid not null references public.users (id) on delete cascade,
  for_date date not null,
  kind text not null,
  target uuid not null,
  score smallint,
  created_at timestamptz not null default now(),
  primary key (user_id, for_date),
  constraint daily_picks_kind check (kind in ('listing', 'flatmate'))
);

comment on table public.daily_picks is
  'One Best pick per seeker per day (IST date), built by private.hourly_upkeep.';

alter table public.daily_picks enable row level security;

drop policy if exists daily_picks_own on public.daily_picks;
create policy daily_picks_own on public.daily_picks
  for select to authenticated
  using (user_id = auth.uid());

revoke all on public.daily_picks from anon, authenticated;
grant select on public.daily_picks to authenticated;
grant all on public.daily_picks to service_role;

create or replace function private.ist_today()
returns date
language sql
stable
set search_path = ''
as $$
  select (now() at time zone 'Asia/Kolkata')::date;
$$;

revoke all on function private.ist_today() from public, anon, authenticated;

create or replace function private.same_city(p_a text, p_b text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select nullif(lower(btrim(split_part(coalesce(p_a, ''), ',', 1))), '')
       = nullif(lower(btrim(split_part(coalesce(p_b, ''), ',', 1))), '');
$$;

revoke all on function private.same_city(text, text) from public, anon, authenticated;

-- Builds the pick for p_for_date for seekers who have none yet. Homes only
-- in the seeker's own city; never their own home or one they already
-- liked, passed or saved. Part 4 replaces this body to rank by mutual_fit.
create or replace function private.build_daily_picks(p_for_date date)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer := 0;
  v_seeker record;
  v_best record;
begin
  for v_seeker in
    select p.user_id, private.person_city(p.user_id) as city
    from public.profiles p
    where p.last_active_at > now() - interval '7 days'
      and exists (
        select 1 from public.account_roles r
        where r.user_id = p.user_id
          and r.role = 'tenant'::public.registration_role
          and r.status = 'active'::public.role_registration_status
      )
      and not exists (
        select 1 from public.daily_picks d
        where d.user_id = p.user_id and d.for_date = p_for_date
      )
  loop
    if v_seeker.city is null then
      continue;
    end if;
    select f.listing_id, f.score
      into v_best
    from private.flat_fit_as(
      v_seeker.user_id,
      array(
        select pr.id
        from public.properties pr
        where pr.status = 'published'::public.listing_status
          and (pr.published_until is null or pr.published_until > now())
          and pr.host_user_id <> v_seeker.user_id
          and private.same_city(pr.city, v_seeker.city)
          and not exists (
            select 1 from public.interests i
            where i.actor_user_id = v_seeker.user_id
              and i.target_type = 'property'::public.interest_target_type
              and i.target_id = pr.id
          )
        limit 300
      )
    ) f
    where f.score is not null
    order by f.score desc, f.listing_id
    limit 1;
    if v_best.listing_id is null then
      continue;
    end if;
    insert into public.daily_picks (user_id, for_date, kind, target, score)
    values (v_seeker.user_id, p_for_date, 'listing', v_best.listing_id, v_best.score)
    on conflict (user_id, for_date) do nothing;
    v_count := v_count + 1;
    v_best := null;
  end loop;
  return v_count;
end;
$$;

revoke all on function private.build_daily_picks(date) from public, anon, authenticated;

create or replace function private.hourly_upkeep()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_since timestamptz;
  v_row record;
  v_inserted integer;
  v_expired integer := 0;
  v_reminded integer := 0;
  v_closed integer := 0;
  v_alerts integer := 0;
  v_digests integer := 0;
  v_picks integer := 0;
  v_result jsonb;
begin
  if coalesce(current_setting('role', true), '') in ('authenticated', 'anon') then
    raise exception 'hourly_upkeep runs on the server only' using errcode = '42501';
  end if;
  if not pg_try_advisory_xact_lock(hashtext('homizi.hourly_upkeep')) then
    return jsonb_build_object('skipped', 'already_running');
  end if;
  select max(a.created_at) into v_since
  from public.audit_events a
  where a.action = 'hourly_upkeep';
  v_since := coalesce(v_since, now() - interval '1 hour');

  -- a) Expired homes.
  for v_row in
    update public.properties pr
       set status = 'expired'::public.listing_status
     where pr.status = 'published'::public.listing_status
       and pr.published_until is not null
       and pr.published_until < now()
    returning pr.id, pr.host_user_id
  loop
    perform public.enqueue_notification(
      v_row.host_user_id, 'listing_expired', jsonb_build_object('property_id', v_row.id)
    );
    v_expired := v_expired + 1;
  end loop;

  -- b) One reminder 24 hours before a silent match closes, then close it.
  for v_row in
    update public.matches m
       set reminded_at = now()
     where m.status = 'active'::public.match_status
       and m.expires_at is not null
       and m.reminded_at is null
       and m.expires_at > now()
       and m.expires_at <= now() + interval '24 hours'
       and not private.match_has_message(m.id)
    returning m.id, m.participant_a, m.participant_b
  loop
    perform public.enqueue_notification(
      v_row.participant_a, 'match_reminder', jsonb_build_object('match_id', v_row.id)
    );
    perform public.enqueue_notification(
      v_row.participant_b, 'match_reminder', jsonb_build_object('match_id', v_row.id)
    );
    v_reminded := v_reminded + 1;
  end loop;

  update public.matches m
     set status = 'unmatched'::public.match_status,
         closed_reason = 'expired'
   where m.status = 'active'::public.match_status
     and m.expires_at is not null
     and m.expires_at <= now()
     and not private.match_has_message(m.id);
  get diagnostics v_closed = row_count;

  -- c) New homes for saved searches since the last run, one push a day.
  for v_row in
    select s.id as search_id, pr.id as property_id
    from public.saved_searches s
    join public.properties pr
      on pr.status = 'published'::public.listing_status
     and pr.published_at >= v_since - interval '5 minutes'
     and (pr.published_until is null or pr.published_until > now())
     and pr.host_user_id <> s.user_id
  loop
    if public.property_matches_saved_search(v_row.property_id, v_row.search_id) then
      insert into public.saved_search_alert_log (saved_search_id, property_id)
      values (v_row.search_id, v_row.property_id)
      on conflict (saved_search_id, property_id) do nothing;
      get diagnostics v_inserted = row_count;
      v_alerts := v_alerts + v_inserted;
    end if;
  end loop;

  for v_row in
    select distinct on (s.user_id) s.user_id, s.id as search_id
    from public.saved_search_alert_log l
    join public.saved_searches s on s.id = l.saved_search_id
    where l.created_at >= v_since - interval '5 minutes'
    order by s.user_id, l.created_at desc
  loop
    insert into private.saved_search_push_log (user_id, sent_on)
    values (v_row.user_id, private.ist_today())
    on conflict do nothing;
    get diagnostics v_inserted = row_count;
    if v_inserted = 1 then
      perform public.enqueue_notification(
        v_row.user_id, 'saved_search_digest', jsonb_build_object('saved_search_id', v_row.search_id)
      );
      v_digests := v_digests + 1;
    end if;
  end loop;

  -- d) Tomorrow's Best pick.
  v_picks := private.build_daily_picks(private.ist_today() + 1);

  v_result := jsonb_build_object(
    'expired_homes', v_expired,
    'match_reminders', v_reminded,
    'matches_closed', v_closed,
    'saved_search_hits', v_alerts,
    'saved_search_pushes', v_digests,
    'best_picks', v_picks
  );
  insert into public.audit_events (actor_id, action, target, metadata_minimal)
  values (null, 'hourly_upkeep', 'system', v_result);
  return v_result;
end;
$$;

revoke all on function private.hourly_upkeep() from public, anon, authenticated;

-- The hourly job. Re-running this migration replaces it, never duplicates it.
do $cron$
begin
  if exists (select 1 from cron.job where jobname = 'homizi-hourly-upkeep') then
    perform cron.unschedule('homizi-hourly-upkeep');
  end if;
  perform cron.schedule('homizi-hourly-upkeep', '5 * * * *', 'select private.hourly_upkeep();');
end;
$cron$;
