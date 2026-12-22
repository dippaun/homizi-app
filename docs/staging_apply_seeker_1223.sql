-- HOMIZI staging: seeker screens real data (23 Dec 2026).
-- Paste the whole file into the staging SQL editor and run it once. Safe to run again.
-- Same as supabase/migrations/20261223010100_seeker_real_data.sql.

begin;

-- Seeker screens read real numbers (22 Dec 2026).
--
-- 1. profile_views: one row per viewer, profile and India-calendar day.
--    record_profile_view(user_id) writes it when someone opens a person's
--    page. Nobody reads viewer ids: profile_tile_lines() returns counts only.
-- 2. deposit_trackers.reminder_set_at: the refund reminder is saved on the
--    tracker, so the switch stays on after the page is opened again.
-- 3. profile_tile_lines(): the small lines under the own-profile tiles and
--    "Who asked about you": unread replies from homes you liked, the newest
--    person who wrote to you, your next visit time, profile views in the last
--    7 days and how many people liked you.

create table if not exists public.profile_views (
  viewer_id uuid not null references public.users (id) on delete cascade,
  viewed_user_id uuid not null references public.users (id) on delete cascade,
  viewed_on date not null default ((now() at time zone 'Asia/Kolkata')::date),
  created_at timestamptz not null default now(),
  primary key (viewer_id, viewed_user_id, viewed_on),
  constraint profile_views_not_self check (viewer_id <> viewed_user_id)
);

comment on table public.profile_views is
  'One row per viewer, profile and India-calendar day. Read only as counts through profile_tile_lines().';

create index if not exists profile_views_viewed_day_idx
  on public.profile_views (viewed_user_id, viewed_on);

alter table public.profile_views enable row level security;

drop policy if exists profile_views_select_own on public.profile_views;
create policy profile_views_select_own on public.profile_views
  for select to authenticated
  using (viewer_id = auth.uid());

revoke all on public.profile_views from anon, authenticated;
grant select on public.profile_views to authenticated;

create or replace function public.record_profile_view(p_user_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or p_user_id is null or p_user_id = v_uid then
    return false;
  end if;
  if not exists (select 1 from public.users u where u.id = p_user_id) then
    return false;
  end if;
  insert into public.profile_views (viewer_id, viewed_user_id)
  values (v_uid, p_user_id)
  on conflict do nothing;
  return true;
end;
$$;

comment on function public.record_profile_view(uuid) is
  'Counts one view of a person''s profile per viewer and day. Your own page is never counted.';

alter table public.deposit_trackers
  add column if not exists reminder_set_at timestamptz;

create or replace function public.remind_own_deposit(p_tracker_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner uuid;
  v_due date;
  v_sent boolean;
begin
  if auth.uid() is null then
    raise exception 'Sign in before setting a reminder.';
  end if;
  select user_id, refund_due_on
    into v_owner, v_due
  from public.deposit_trackers
  where id = p_tracker_id;
  if v_owner is null or v_owner <> auth.uid() then
    raise exception 'That deposit record is not yours.';
  end if;
  if v_due is null then
    raise exception 'Add a refund due date before setting a reminder.';
  end if;
  perform public.enqueue_notification(
    auth.uid(),
    'deposit_reminder',
    jsonb_build_object('deposit_id', p_tracker_id)
  );
  v_sent := exists (
    select 1
    from public.notifications n
    where n.user_id = auth.uid()
      and n.type = 'deposit_reminder'
      and n.payload_minimal ->> 'deposit_id' = p_tracker_id::text
      and n.created_at >= now() - interval '1 minute'
  );
  if v_sent then
    update public.deposit_trackers
       set reminder_set_at = now()
     where id = p_tracker_id;
  end if;
  return v_sent;
end;
$$;

create or replace function public.profile_tile_lines()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_today date := (now() at time zone 'Asia/Kolkata')::date;
  v_replies integer := 0;
  v_writer text;
  v_next timestamptz;
  v_views integer := 0;
  v_liked integer := 0;
begin
  if v_uid is null then
    raise exception 'Sign in before opening your profile.';
  end if;

  -- Chats with an unread message from the owner of a home you liked.
  select count(distinct msg.conversation_id)::int into v_replies
  from public.messages msg
  join public.conversation_members me
    on me.conversation_id = msg.conversation_id and me.user_id = v_uid
  where msg.sender_id <> v_uid
    and msg.read_at is null
    and msg.status = 'sent'
    and exists (
      select 1
      from public.interests i
      join public.properties p on p.id = i.target_id
      where i.actor_user_id = v_uid
        and i.action = 'save'
        and i.target_type = 'property'
        and p.host_user_id = msg.sender_id
    );

  -- First name of the newest person with an unread message for you.
  select nullif(split_part(btrim(ai.public_name), ' ', 1), '') into v_writer
  from public.messages msg
  join public.conversation_members me
    on me.conversation_id = msg.conversation_id and me.user_id = v_uid
  left join public.account_identity ai on ai.user_id = msg.sender_id
  where msg.sender_id <> v_uid
    and msg.read_at is null
    and msg.status = 'sent'
  order by msg.created_at desc
  limit 1;

  -- Earliest proposed time still ahead on an open or confirmed visit.
  select min((slot ->> 'starts_at')::timestamptz) into v_next
  from public.visit_requests vr
  join public.matches m on m.id = vr.match_id
  cross join lateral jsonb_array_elements(
    case when jsonb_typeof(vr.proposed_slots) = 'array'
         then vr.proposed_slots else '[]'::jsonb end
  ) slot
  where v_uid in (m.participant_a, m.participant_b)
    and vr.status in ('requested', 'accepted', 'rescheduled')
    and slot ->> 'starts_at' is not null
    and (slot ->> 'starts_at')::timestamptz > now();

  select count(*)::int into v_views
  from public.profile_views pv
  where pv.viewed_user_id = v_uid
    and pv.viewed_on > v_today - 7;

  select count(distinct i.actor_user_id)::int into v_liked
  from public.interests i
  where i.action = 'like'
    and i.target_type = 'user'
    and i.target_id = v_uid
    and i.actor_user_id <> v_uid;

  return jsonb_build_object(
    'liked_home_replies', v_replies,
    'latest_writer', v_writer,
    'next_visit_at', v_next,
    'views_week', v_views,
    'liked_you', v_liked
  );
end;
$$;

comment on function public.profile_tile_lines() is
  'Counts under the own-profile tiles. Never returns another person''s id.';

revoke all on function public.record_profile_view(uuid) from public;
revoke all on function public.profile_tile_lines() from public;
revoke all on function public.remind_own_deposit(uuid) from public;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function public.record_profile_view(uuid) from anon;
    revoke all on function public.profile_tile_lines() from anon;
    revoke all on function public.remind_own_deposit(uuid) from anon;
  end if;
end $$;

grant execute on function public.record_profile_view(uuid) to authenticated;
grant execute on function public.profile_tile_lines() to authenticated;
grant execute on function public.remind_own_deposit(uuid) to authenticated;

commit;

-- Check: select to_regprocedure('public.profile_tile_lines()'), to_regclass('public.profile_views'); and
-- select column_name from information_schema.columns where table_name = 'deposit_trackers' and column_name = 'reminder_set_at';
