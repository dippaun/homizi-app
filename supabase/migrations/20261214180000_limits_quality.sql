-- HOM-68 part 5: daily limits and the profile / home quality gate.
--
-- Limits: 100 likes and 20 first messages per account per IST day, enforced
-- by triggers so every path (create_interest, direct inserts, send_message)
-- is covered. The error message is exactly 'daily_limit'.
-- Quality gate: a home or person shows in other people's decks only when it
-- is complete. Owners always see their own; nothing is deleted or unpublished.

create or replace function private.ist_day_start()
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select (private.ist_today()::timestamp at time zone 'Asia/Kolkata');
$$;

revoke all on function private.ist_day_start() from public, anon, authenticated;

-- 1) Likes: 100 a day.
create or replace function private.enforce_daily_likes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  -- Only members are limited; the server and its jobs are not.
  if coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    return new;
  end if;
  if new.action <> 'like'::public.interest_action then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.action = 'like'::public.interest_action then
    return new;
  end if;
  select count(*) into v_count
  from public.interests i
  where i.actor_user_id = new.actor_user_id
    and i.action = 'like'::public.interest_action
    and greatest(i.created_at, coalesce(i.updated_at, i.created_at)) >= private.ist_day_start()
    and i.id is distinct from new.id;
  if v_count >= 100 then
    raise exception 'daily_limit'
      using errcode = 'P0001',
            detail = 'likes',
            hint = 'You''ve used today''s likes — back tomorrow';
  end if;
  return new;
end;
$$;

revoke all on function private.enforce_daily_likes() from public, anon, authenticated;

drop trigger if exists interests_a_daily_limit on public.interests;
create trigger interests_a_daily_limit
  before insert or update of action on public.interests
  for each row execute function private.enforce_daily_likes();

-- 2) First messages: 20 new chats a day. Replies in a chat you already
-- started are never limited.
create or replace function private.enforce_daily_first_messages()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
  v_start timestamptz := private.ist_day_start();
begin
  if coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    return new;
  end if;
  if exists (
    select 1 from public.messages m
    where m.conversation_id = new.conversation_id
      and m.sender_id = new.sender_id
  ) then
    return new;
  end if;
  select count(*) into v_count
  from (
    select m.conversation_id
    from public.messages m
    where m.sender_id = new.sender_id
      and m.created_at >= v_start
    group by m.conversation_id
    having not exists (
      select 1 from public.messages e
      where e.conversation_id = m.conversation_id
        and e.sender_id = new.sender_id
        and e.created_at < v_start
    )
  ) firsts;
  if v_count >= 20 then
    raise exception 'daily_limit'
      using errcode = 'P0001',
            detail = 'first_messages',
            hint = 'You''ve started today''s new chats — back tomorrow';
  end if;
  return new;
end;
$$;

revoke all on function private.enforce_daily_first_messages() from public, anon, authenticated;

drop trigger if exists messages_a_daily_limit on public.messages;
create trigger messages_a_daily_limit
  before insert on public.messages
  for each row execute function private.enforce_daily_first_messages();

create index if not exists messages_sender_created_idx
  on public.messages (sender_id, created_at desc);

-- 3) Quality gate. What is missing, as short keys the app turns into words.
-- Home: name (title), photos (3), city, locality (from the localities list).
create or replace function private.listing_missing(p_listing uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array_remove(array[
           case when nullif(btrim(p.title), '') is null then 'name' end,
           case when (select count(*) from public.property_photos ph
                      where ph.property_id = p.id
                        and ph.moderation_status::text <> 'rejected') < 3 then 'photos' end,
           case when nullif(btrim(p.city), '') is null then 'city' end,
           case when nullif(btrim(p.locality), '') is null
                  or not exists (
                    select 1 from public.localities l
                    where lower(btrim(l.city)) = lower(btrim(split_part(coalesce(p.city, ''), ',', 1)))
                      and lower(btrim(l.name)) = lower(btrim(p.locality))
                  ) then 'locality' end
         ], null)
  from public.properties p
  where p.id = p_listing;
$$;

revoke all on function private.listing_missing(uuid) from public, anon, authenticated;

create or replace function private.listing_quality_ok(p_listing uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(cardinality(private.listing_missing(p_listing)) = 0, false);
$$;

revoke all on function private.listing_quality_ok(uuid) from public, anon, authenticated;

-- Person: name, 1 photo, 1 prompt answer.
create or replace function private.person_missing(p_user uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array_remove(array[
           case when coalesce(
                  (select nullif(btrim(coalesce(nullif(btrim(p.first_name), ''), p.display_name)), '')
                     from public.profiles p where p.user_id = p_user),
                  (select nullif(btrim(ai.first_name), '')
                     from public.account_identity ai where ai.user_id = p_user)) is null
                then 'name' end,
           case when not exists (select 1 from public.profile_photos f where f.user_id = p_user)
                 and not exists (select 1 from public.profiles p
                                 where p.user_id = p_user and nullif(btrim(p.avatar_path), '') is not null)
                then 'photo' end,
           case when not exists (select 1 from public.profile_prompts r
                                 where r.user_id = p_user and nullif(btrim(r.answer), '') is not null)
                then 'prompt' end
         ], null);
$$;

revoke all on function private.person_missing(uuid) from public, anon, authenticated;

create or replace function private.person_quality_ok(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(cardinality(private.person_missing(p_user)) = 0, false);
$$;

revoke all on function private.person_quality_ok(uuid) from public, anon, authenticated;

-- What the owner must add, for Profile and My Listings.
create or replace function public.my_quality()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'profile', to_jsonb(private.person_missing(v_me)),
    'listings', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', p.id,
               'title', p.title,
               'photos', (select count(*) from public.property_photos ph
                          where ph.property_id = p.id
                            and ph.moderation_status::text <> 'rejected'),
               'missing', to_jsonb(private.listing_missing(p.id)))
             order by p.updated_at desc)
      from public.properties p
      where p.host_user_id = v_me
        and p.status::text in ('draft', 'published', 'paused', 'in_review')
        and cardinality(private.listing_missing(p.id)) > 0
    ), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.my_quality() from public, anon;
grant execute on function public.my_quality() to authenticated;

-- 4) Home feeds skip incomplete homes (the owner still sees their own).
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
    and (p.published_until is null or p.published_until > now())
    and (p.host_user_id = auth.uid() or private.listing_quality_ok(p.id));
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
    and (p.published_until is null or p.published_until > now())
    and (p.host_user_id = auth.uid() or private.listing_quality_ok(p.id));
$fn$;

revoke all on function private.published_listing_rows() from public, anon, authenticated;

-- 5) Decks: incomplete homes and people come back visible = false (part 2's
-- hide path), and they are never Today's best pick.
create or replace function public.deck_rank(p_kind text, p_ids uuid[])
returns table (id uuid, rank_key integer, visible boolean, active text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_ids uuid[] := coalesce(p_ids[1:300], '{}'::uuid[]);
begin
  if v_me is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if p_kind = 'listing' then
    return query
    with fit as (
      select f.listing_id, private.mutual_from(f.score, f.factors) as mutual
      from public.flat_fit(v_ids) f
    )
    select pr.id,
           (round(coalesce(fit.mutual, -1) * 10 * private.rank_weight(v_me, pr.id))
             + coalesce(private.activity_bonus(pr.host_user_id), 0))::integer,
           (pr.host_user_id = v_me or private.listing_quality_ok(pr.id)),
           case
             when private.activity_bonus(pr.host_user_id) = 60 then 'today'
             when private.activity_bonus(pr.host_user_id) = 30 then 'week'
           end
    from public.properties pr
    left join fit on fit.listing_id = pr.id
    where pr.id = any (v_ids);
  elsif p_kind in ('flatmate', 'seeker') then
    return query
    with fit as (
      select f.user_id,
             case when f.score = 0 then 0
                  when f.misses_must then least(coalesce(least(f.my_side, f.their_side), f.my_side, f.their_side), 49)
                  else coalesce(least(f.my_side, f.their_side), f.my_side, f.their_side, f.score)
             end as mutual
      from public.flatmate_fit(v_ids) f
      where p_kind = 'flatmate'
      union all
      select s.user_id,
             coalesce(private.mutual_fit(v_me, s.user_id, 'seeker'), s.score) as mutual
      from public.seeker_fit_for_host(v_ids) s
      where p_kind = 'seeker'
    )
    select p.user_id,
           (coalesce(fit.mutual, -1) * 10 + coalesce(private.activity_bonus(p.user_id), 0))::integer,
           (coalesce(private.last_seen(p.user_id) > now() - interval '30 days', true)
             and private.person_quality_ok(p.user_id)),
           case
             when p.last_active_at > now() - interval '1 day' then 'today'
             when p.last_active_at > now() - interval '7 days' then 'week'
           end
    from public.profiles p
    left join fit on fit.user_id = p.user_id
    where p.user_id = any (v_ids);
  else
    raise exception 'Unknown deck kind.' using errcode = '22023';
  end if;
end;
$$;

revoke all on function public.deck_rank(text, uuid[]) from public, anon;
grant execute on function public.deck_rank(text, uuid[]) to authenticated;

create or replace function private.best_pick_for(p_user uuid)
returns table (kind text, target uuid, score integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_city text := private.person_city(p_user);
  v_best record;
begin
  if p_user is null then
    return;
  end if;
  if v_city is not null then
    select f.listing_id, f.score into v_best
    from private.flat_fit_as(
      p_user,
      array(
        select pr.id
        from public.properties pr
        where pr.status = 'published'::public.listing_status
          and (pr.published_until is null or pr.published_until > now())
          and pr.host_user_id <> p_user
          and private.same_city(pr.city, v_city)
          and private.listing_quality_ok(pr.id)
          and not exists (
            select 1 from public.interests i
            where i.actor_user_id = p_user
              and i.target_type = 'property'::public.interest_target_type
              and i.target_id = pr.id
          )
          and not exists (
            select 1 from public.card_engagements e
            where e.actor_user_id = p_user and e.listing_id = pr.id
          )
        limit 300
      )
    ) f
    where f.score is not null
    order by private.mutual_from(f.score, f.factors) * private.rank_weight(p_user, f.listing_id) desc,
             f.score desc, f.listing_id
    limit 1;
    if v_best.listing_id is not null then
      kind := 'listing';
      target := v_best.listing_id;
      score := v_best.score;
      return next;
      return;
    end if;
  end if;
  if not exists (
    select 1 from public.role_tenant t
    where t.user_id = p_user
      and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false)
  ) then
    return;
  end if;
  select c.user_id, private.mutual_fit(p_user, c.user_id, 'flatmate') as mutual into v_best
  from (
    select t.user_id
    from public.role_tenant t
    join public.profiles p on p.user_id = t.user_id
    where t.user_id <> p_user
      and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false)
      and coalesce(private.last_seen(t.user_id) > now() - interval '30 days', true)
      and private.person_quality_ok(t.user_id)
      and private.same_search_city(p_user, t.user_id)
      and not exists (
        select 1 from public.blocks b
        where (b.blocker_id = p_user and b.blocked_user_id = t.user_id)
           or (b.blocker_id = t.user_id and b.blocked_user_id = p_user)
      )
      and not exists (
        select 1 from public.card_engagements e
        where e.actor_user_id = p_user and e.target_user_id = t.user_id
      )
      and not exists (
        select 1 from public.interests i
        where i.actor_user_id = p_user
          and i.target_type = 'user'::public.interest_target_type
          and i.target_id = t.user_id
      )
    order by p.last_active_at desc nulls last, t.user_id
    limit 100
  ) c
  order by 2 desc nulls last, c.user_id
  limit 1;
  if v_best.user_id is not null and v_best.mutual is not null then
    kind := 'flatmate';
    target := v_best.user_id;
    score := null;
    return next;
  end if;
end;
$$;

revoke all on function private.best_pick_for(uuid) from public, anon, authenticated;
