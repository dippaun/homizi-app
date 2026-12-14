-- HOM-68 part 2: last active.
-- profiles.last_active_at is stamped by touch_activity(), which the app calls
-- at most once per 5 minutes (sign-in, open, swipe, send) and the server also
-- throttles. Members cannot write the column themselves.
-- deck_rank(kind, ids) is the one ordering call for every deck and list: it
-- orders by the rules engine's own score (flat_fit / flatmate_fit /
-- seeker_fit_for_host, unchanged) plus a small boost for people and hosts
-- active today or this week. The match % on cards is not changed.
-- People not seen for 30 days come back with visible = false so decks drop
-- them; existing chats do not use deck_rank, so they stay there.
-- activity_labels(ids) gives 'today' / 'week' for person cards, from a real
-- last_active_at only (never guessed).

alter table public.profiles add column if not exists last_active_at timestamptz;
create index if not exists profiles_last_active_at_idx on public.profiles (last_active_at desc);

comment on column public.profiles.last_active_at is
  'Last time the member used the app, stamped by touch_activity() at most every 5 minutes.';

create or replace function private.guard_last_active()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if coalesce(current_setting('homizi.touch_activity', true), '') = 'on'
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.last_active_at := null;
  elsif new.last_active_at is distinct from old.last_active_at then
    new.last_active_at := old.last_active_at;
  end if;
  return new;
end;
$$;

revoke all on function private.guard_last_active() from public, anon, authenticated;

drop trigger if exists profiles_guard_last_active on public.profiles;
create trigger profiles_guard_last_active
  before insert or update of last_active_at on public.profiles
  for each row execute function private.guard_last_active();

create or replace function public.touch_activity()
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_at timestamptz;
begin
  if v_uid is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  perform set_config('homizi.touch_activity', 'on', true);
  update public.profiles
     set last_active_at = now()
   where user_id = v_uid
     and (last_active_at is null or last_active_at < now() - interval '5 minutes')
  returning last_active_at into v_at;
  perform set_config('homizi.touch_activity', '', true);
  if v_at is null then
    select last_active_at into v_at from public.profiles where user_id = v_uid;
  end if;
  return v_at;
end;
$$;

revoke all on function public.touch_activity() from public, anon;
grant execute on function public.touch_activity() to authenticated;

-- Last known activity. Before the first touch, the profile's own last edit
-- stands in, so people who signed up before this change are not all hidden.
create or replace function private.last_seen(p_user uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(p.last_active_at, p.updated_at, p.created_at)
  from public.profiles p
  where p.user_id = p_user;
$$;

revoke all on function private.last_seen(uuid) from public, anon, authenticated;

create or replace function private.activity_bonus(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p.last_active_at > now() - interval '1 day' then 60
    when p.last_active_at > now() - interval '7 days' then 30
    else 0
  end
  from public.profiles p
  where p.user_id = p_user;
$$;

revoke all on function private.activity_bonus(uuid) from public, anon, authenticated;

-- Message pushes: active also means the app touched in the window.
create or replace function private.recently_active(p_user uuid, p_window interval)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.user_id = p_user and p.last_active_at > now() - p_window
  ) or exists (
    select 1 from public.messages m
    where m.sender_id = p_user and m.created_at > now() - p_window
  ) or exists (
    select 1
    from public.messages m
    join public.conversation_members cm
      on cm.conversation_id = m.conversation_id and cm.user_id = p_user
    where m.sender_id <> p_user and m.read_at > now() - p_window
  );
$$;

revoke all on function private.recently_active(uuid, interval) from public, anon, authenticated;

create or replace function public.activity_labels(p_user_ids uuid[])
returns table (user_id uuid, label text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  return query
  select p.user_id,
         case
           when p.last_active_at > now() - interval '1 day' then 'today'
           when p.last_active_at > now() - interval '7 days' then 'week'
         end
  from public.profiles p
  where p.user_id = any (coalesce(p_user_ids[1:200], '{}'::uuid[]))
    and p.user_id <> auth.uid()
    and not exists (
      select 1 from public.blocks b
      where (b.blocker_id = auth.uid() and b.blocked_user_id = p.user_id)
         or (b.blocker_id = p.user_id and b.blocked_user_id = auth.uid())
    );
end;
$$;

revoke all on function public.activity_labels(uuid[]) from public, anon;
grant execute on function public.activity_labels(uuid[]) to authenticated;

-- One ordering call. p_kind: 'listing' (homes), 'flatmate' (people),
-- 'seeker' (a host's seeker deck). rank_key: higher comes first.
create or replace function public.deck_rank(p_kind text, p_ids uuid[])
returns table (id uuid, rank_key integer, visible boolean, active text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_ids uuid[] := coalesce(p_ids[1:300], '{}'::uuid[]);
begin
  if auth.uid() is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if p_kind = 'listing' then
    return query
    with fit as (
      select f.listing_id, f.score from public.flat_fit(v_ids) f
    )
    select pr.id,
           coalesce(fit.score, -1) * 10 + coalesce(private.activity_bonus(pr.host_user_id), 0),
           true,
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
      select f.user_id, f.score from public.flatmate_fit(v_ids) f where p_kind = 'flatmate'
      union all
      select s.user_id, s.score from public.seeker_fit_for_host(v_ids) s where p_kind = 'seeker'
    )
    select p.user_id,
           coalesce(fit.score, -1) * 10 + coalesce(private.activity_bonus(p.user_id), 0),
           coalesce(private.last_seen(p.user_id) > now() - interval '30 days', true),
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
