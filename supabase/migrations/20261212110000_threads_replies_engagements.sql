-- =====================================================================
-- HOMIZI · Reply-time stats, thread keys, engagements, fit snapshots
-- Migration: 20261212110000_threads_replies_engagements.sql
-- Needs:     conversations, conversation_members, messages, interests,
--            properties, account_roles, users, blocks
--            20261208100000_matching_single_source.sql (flat_fit,
--            flatmate_fit) and 20261209100000 (match_signals trigger)
--
-- NOT APPLIED. Deep applies this. Additive only.
--
-- Messages already store a full thread. This file:
--   * records each real reply and keeps a mean for "Replies in about N min"
--   * keys a thread by the two people PLUS listing kind, because a
--     property id, a shared home, and a requirement can share a uuid
--   * mirrors likes into card_engagements with that same kind
--   * stores the flat_fit / flatmate_fit row the engine just computed
-- The device still does not score. match_signals keep learning from
-- the interests trigger in 20261209100000.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Which table a listing id lives in. Property ids are one sequence;
-- pg / broker / owner are distinguished so a later overlap cannot
-- collapse two cards into one key.
-- ---------------------------------------------------------------------
create or replace function private.listing_kind_for(p_property uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $f$
  select case
    when p.property_type::text = 'pg' then 'pg'
    when exists (
      select 1 from public.account_roles r
      where r.user_id = p.host_user_id
        and r.role::text = 'broker'
    ) then 'broker'
    else 'owner'
  end
  from public.properties p
  where p.id = p_property
$f$;

revoke all on function private.listing_kind_for(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- One row per reply. A reply is a sent message whose previous message
-- in the same thread was from the other person, within 7 days.
-- ---------------------------------------------------------------------
create table if not exists public.message_reply_samples (
  message_id     uuid primary key references public.messages (id) on delete cascade,
  replier_id     uuid not null references public.users (id) on delete cascade,
  waited_seconds integer not null check (waited_seconds between 0 and 604800),
  created_at     timestamptz not null default now()
);

create index if not exists message_reply_samples_replier_idx
  on public.message_reply_samples (replier_id, created_at desc);

alter table public.message_reply_samples enable row level security;

drop policy if exists message_reply_samples_own on public.message_reply_samples;
create policy message_reply_samples_own
  on public.message_reply_samples
  for select to authenticated
  using (replier_id = (select auth.uid()));

revoke insert, update, delete on public.message_reply_samples from authenticated, anon;
grant select on public.message_reply_samples to authenticated;

create table if not exists public.reply_time_stats (
  user_id       uuid primary key references public.users (id) on delete cascade,
  sample_count  integer not null default 0 check (sample_count >= 0),
  total_seconds bigint not null default 0 check (total_seconds >= 0),
  updated_at    timestamptz not null default now()
);

alter table public.reply_time_stats enable row level security;

drop policy if exists reply_time_stats_own on public.reply_time_stats;
create policy reply_time_stats_own
  on public.reply_time_stats
  for select to authenticated
  using (user_id = (select auth.uid()));

revoke insert, update, delete on public.reply_time_stats from authenticated, anon;
grant select on public.reply_time_stats to authenticated;

create or replace function private.capture_reply_sample()
returns trigger
language plpgsql
security definer
set search_path = ''
as $f$
declare
  prev_at timestamptz;
  prev_sender uuid;
  waited integer;
begin
  if new.status::text is distinct from 'sent' then
    return null;
  end if;
  select m.created_at, m.sender_id
    into prev_at, prev_sender
  from public.messages m
  where m.conversation_id = new.conversation_id
    and m.id <> new.id
    and m.status::text = 'sent'
    and m.created_at <= new.created_at
  order by m.created_at desc, m.id desc
  limit 1;
  if prev_sender is null or prev_sender = new.sender_id or prev_at is null then
    return null;
  end if;
  waited := extract(epoch from (new.created_at - prev_at))::integer;
  if waited is null or waited < 0 or waited > 604800 then
    return null;
  end if;
  insert into public.message_reply_samples (message_id, replier_id, waited_seconds)
  values (new.id, new.sender_id, waited)
  on conflict (message_id) do nothing;
  if not found then
    return null;
  end if;
  insert into public.reply_time_stats (user_id, sample_count, total_seconds, updated_at)
  values (new.sender_id, 1, waited, now())
  on conflict (user_id) do update
    set sample_count = public.reply_time_stats.sample_count + 1,
        total_seconds = public.reply_time_stats.total_seconds + waited,
        updated_at = now();
  return null;
end;
$f$;

drop trigger if exists messages_capture_reply on public.messages;
create trigger messages_capture_reply
  after insert on public.messages
  for each row
  execute function private.capture_reply_sample();

revoke all on function private.capture_reply_sample() from public, anon, authenticated;

-- Backfill from threads that already exist. Does not rewrite messages.
insert into public.message_reply_samples (message_id, replier_id, waited_seconds)
select s.id, s.sender_id, s.waited
from (
  select m.id,
         m.sender_id,
         extract(epoch from (
           m.created_at - lag(m.created_at) over (
             partition by m.conversation_id
             order by m.created_at, m.id
           )
         ))::integer as waited,
         lag(m.sender_id) over (
           partition by m.conversation_id
           order by m.created_at, m.id
         ) as prev_sender
  from public.messages m
  where m.status::text = 'sent'
) s
where s.prev_sender is not null
  and s.prev_sender <> s.sender_id
  and s.waited between 0 and 604800
on conflict (message_id) do nothing;

insert into public.reply_time_stats (user_id, sample_count, total_seconds, updated_at)
select replier_id, count(*)::integer, coalesce(sum(waited_seconds), 0), now()
from public.message_reply_samples
group by replier_id
on conflict (user_id) do update
  set sample_count = excluded.sample_count,
      total_seconds = excluded.total_seconds,
      updated_at = now();

-- Null until there are at least 3 measured replies. Minutes, not a guess.
create or replace function public.reply_about_minutes(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $f$
  select case
    when s.sample_count >= 3
      then greatest(1, round(s.total_seconds::numeric / s.sample_count / 60))::integer
    else null
  end
  from public.reply_time_stats s
  where s.user_id = p_user
$f$;

revoke all on function public.reply_about_minutes(uuid) from public, anon;
grant execute on function public.reply_about_minutes(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- Thread identity. Two people plus the listing and its kind.
-- A null listing (a roommate thread) uses kind 'none'.
-- ---------------------------------------------------------------------
create table if not exists public.thread_keys (
  conversation_id uuid primary key references public.conversations (id) on delete cascade,
  user_low        uuid not null references public.users (id) on delete cascade,
  user_high       uuid not null references public.users (id) on delete cascade,
  listing_id      uuid,
  listing_kind    text not null,
  created_at      timestamptz not null default now(),
  constraint thread_keys_order check (user_low < user_high),
  constraint thread_keys_kind check (
    (listing_id is null and listing_kind = 'none')
    or (listing_id is not null and listing_kind in ('owner', 'broker', 'pg', 'property', 'shared_home'))
  )
);

create unique index if not exists thread_keys_pair_idx
  on public.thread_keys (
    user_low,
    user_high,
    coalesce(listing_id, '00000000-0000-0000-0000-000000000000'::uuid),
    listing_kind
  );

create index if not exists thread_keys_listing_idx
  on public.thread_keys (listing_kind, listing_id)
  where listing_id is not null;

alter table public.thread_keys enable row level security;

drop policy if exists thread_keys_member on public.thread_keys;
create policy thread_keys_member
  on public.thread_keys
  for select to authenticated
  using (user_low = (select auth.uid()) or user_high = (select auth.uid()));

revoke insert, update, delete on public.thread_keys from authenticated, anon;
grant select on public.thread_keys to authenticated;

create or replace function private.sync_thread_key()
returns trigger
language plpgsql
security definer
set search_path = ''
as $f$
declare
  conv uuid := coalesce(new.conversation_id, old.conversation_id);
  low uuid;
  high uuid;
  listed uuid;
  kind text;
  n int;
begin
  select count(*) into n
  from public.conversation_members m
  where m.conversation_id = conv;
  if n <> 2 then
    return null;
  end if;
  select min(user_id), max(user_id) into low, high
  from public.conversation_members
  where conversation_id = conv;
  if low is null or high is null or low = high then
    return null;
  end if;
  select c.listing_id into listed
  from public.conversations c
  where c.id = conv;
  if listed is null then
    kind := 'none';
  else
    kind := coalesce(private.listing_kind_for(listed), 'property');
  end if;
  insert into public.thread_keys (conversation_id, user_low, user_high, listing_id, listing_kind)
  values (conv, low, high, listed, kind)
  on conflict (conversation_id) do update
    set listing_id = excluded.listing_id,
        listing_kind = excluded.listing_kind
  where public.thread_keys.user_low = excluded.user_low
    and public.thread_keys.user_high = excluded.user_high;
  return null;
exception when unique_violation then
  -- The pair already has a thread for this listing kind. Keep the first.
  return null;
end;
$f$;

drop trigger if exists conversation_members_thread_key on public.conversation_members;
create trigger conversation_members_thread_key
  after insert on public.conversation_members
  for each row
  execute function private.sync_thread_key();

revoke all on function private.sync_thread_key() from public, anon, authenticated;

-- Existing two-person threads.
insert into public.thread_keys (conversation_id, user_low, user_high, listing_id, listing_kind)
select c.id,
       least(a.user_id, b.user_id),
       greatest(a.user_id, b.user_id),
       c.listing_id,
       case
         when c.listing_id is null then 'none'
         else coalesce(private.listing_kind_for(c.listing_id), 'property')
       end
from public.conversations c
join lateral (
  select m.user_id
  from public.conversation_members m
  where m.conversation_id = c.id
  order by m.user_id
  limit 1
) a on true
join lateral (
  select m.user_id
  from public.conversation_members m
  where m.conversation_id = c.id
  order by m.user_id desc
  limit 1
) b on true
where a.user_id <> b.user_id
  and (
    select count(*) from public.conversation_members m
    where m.conversation_id = c.id
  ) = 2
on conflict do nothing;

-- ---------------------------------------------------------------------
-- Likes and passes, with listing kind in the unique key.
-- Written by a trigger on interests, so create_interest stays the
-- app's like path and the match_signals trigger still learns.
-- ---------------------------------------------------------------------
create table if not exists public.card_engagements (
  id             uuid primary key default gen_random_uuid(),
  actor_user_id  uuid not null references public.users (id) on delete cascade,
  target_user_id uuid references public.users (id) on delete cascade,
  listing_id     uuid,
  listing_kind   text not null,
  action         text not null check (action in ('like', 'pass', 'save', 'interested', 'skip')),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint card_engagements_kind check (listing_kind in (
    'user', 'owner', 'broker', 'pg', 'property', 'shared_home', 'requirement'
  )),
  constraint card_engagements_shape check (
    (listing_kind = 'user'
      and listing_id is null
      and target_user_id is not null
      and target_user_id <> actor_user_id)
    or (listing_kind <> 'user' and listing_id is not null)
  )
);

create unique index if not exists card_engagements_unique_idx
  on public.card_engagements (
    actor_user_id,
    coalesce(target_user_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(listing_id, '00000000-0000-0000-0000-000000000000'::uuid),
    listing_kind,
    action
  );

create index if not exists card_engagements_actor_idx
  on public.card_engagements (actor_user_id, created_at desc);

create index if not exists card_engagements_target_idx
  on public.card_engagements (target_user_id, created_at desc)
  where target_user_id is not null;

create index if not exists card_engagements_listing_idx
  on public.card_engagements (listing_kind, listing_id, created_at desc)
  where listing_id is not null;

alter table public.card_engagements enable row level security;

drop policy if exists card_engagements_read on public.card_engagements;
create policy card_engagements_read
  on public.card_engagements
  for select to authenticated
  using (
    actor_user_id = (select auth.uid())
    or target_user_id = (select auth.uid())
  );

revoke insert, update, delete on public.card_engagements from authenticated, anon;
grant select on public.card_engagements to authenticated;

create or replace function private.mirror_card_engagement()
returns trigger
language plpgsql
security definer
set search_path = ''
as $f$
declare
  kind text;
  who uuid;
  listed uuid;
  act text := new.action::text;
begin
  if act not in ('like', 'pass', 'save') then
    return null;
  end if;
  if new.target_type::text = 'user' then
    kind := 'user';
    who := new.target_id;
    listed := null;
  elsif new.target_type::text = 'property' then
    listed := new.target_id;
    kind := coalesce(private.listing_kind_for(listed), 'property');
    select p.host_user_id into who from public.properties p where p.id = listed;
  elsif new.target_type::text = 'listing_requirement' then
    kind := 'requirement';
    listed := new.target_id;
    who := null;
  else
    return null;
  end if;
  if kind = 'user' and (who is null or who = new.actor_user_id) then
    return null;
  end if;
  if kind <> 'user' and listed is null then
    return null;
  end if;
  -- A like can name a person who is not in public.users yet. The
  -- engagement row is a mirror; it must not abort the interest.
  if who is not null and not exists (
    select 1 from public.users u where u.id = who
  ) then
    if kind = 'user' then
      return null;
    end if;
    who := null;
  end if;
  update public.card_engagements e
     set updated_at = now()
   where e.actor_user_id = new.actor_user_id
     and e.listing_kind = kind
     and e.action = act
     and e.target_user_id is not distinct from who
     and e.listing_id is not distinct from listed;
  if not found then
    insert into public.card_engagements (
      actor_user_id, target_user_id, listing_id, listing_kind, action
    ) values (
      new.actor_user_id, who, listed, kind, act
    );
  end if;
  return null;
exception when others then
  raise warning 'mirror_card_engagement skipped: %', sqlerrm;
  return null;
end;
$f$;

drop trigger if exists interests_mirror_engagement on public.interests;
create trigger interests_mirror_engagement
  after insert or update of action on public.interests
  for each row
  execute function private.mirror_card_engagement();

revoke all on function private.mirror_card_engagement() from public, anon, authenticated;

-- Existing likes, so the other account's inbox matches the new table.
insert into public.card_engagements (
  actor_user_id, target_user_id, listing_id, listing_kind, action, created_at
)
select i.actor_user_id,
       case when i.target_type::text = 'user' then i.target_id
            when i.target_type::text = 'property' then p.host_user_id
            else null end,
       case when i.target_type::text = 'user' then null else i.target_id end,
       case
         when i.target_type::text = 'user' then 'user'
         when i.target_type::text = 'listing_requirement' then 'requirement'
         else coalesce(private.listing_kind_for(i.target_id), 'property')
       end,
       i.action::text,
       i.created_at
from public.interests i
left join public.properties p
  on i.target_type::text = 'property' and p.id = i.target_id
where i.action::text in ('like', 'pass', 'save')
  and (
    (i.target_type::text = 'user' and i.target_id <> i.actor_user_id)
    or i.target_type::text in ('property', 'listing_requirement')
  )
on conflict do nothing;

-- What the other person can see: likes and interests aimed at them.
create or replace function public.incoming_engagements()
returns table (
  engagement_id uuid,
  actor_user_id uuid,
  listing_id uuid,
  listing_kind text,
  action text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $f$
  select e.id, e.actor_user_id, e.listing_id, e.listing_kind, e.action, e.created_at
  from public.card_engagements e
  where e.action = 'like'
    and (
      e.target_user_id = auth.uid()
      or e.listing_id in (
        select p.id from public.properties p where p.host_user_id = auth.uid()
      )
    )
  order by e.created_at desc
$f$;

revoke all on function public.incoming_engagements() from public, anon;
grant execute on function public.incoming_engagements() to authenticated;

-- ---------------------------------------------------------------------
-- The engine's own row, stored so a profile can show the fits later
-- without the device scoring. listing kind is part of the key.
-- ---------------------------------------------------------------------
create table if not exists public.fit_snapshots (
  id              uuid primary key default gen_random_uuid(),
  viewer_id       uuid not null references public.users (id) on delete cascade,
  subject_user_id uuid references public.users (id) on delete cascade,
  listing_id      uuid,
  listing_kind    text not null,
  side            text not null check (side in ('tenant', 'flatmate')),
  score           smallint check (score is null or score between 0 and 100),
  band            text,
  factors         jsonb not null default '[]',
  updated_at      timestamptz not null default now(),
  constraint fit_snapshots_kind check (
    (side = 'flatmate' and listing_id is null and listing_kind = 'user' and subject_user_id is not null)
    or (side = 'tenant' and listing_id is not null and listing_kind in ('owner', 'broker', 'pg', 'property'))
  )
);

create unique index if not exists fit_snapshots_unique_idx
  on public.fit_snapshots (
    viewer_id,
    side,
    coalesce(subject_user_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(listing_id, '00000000-0000-0000-0000-000000000000'::uuid),
    listing_kind
  );

create index if not exists fit_snapshots_viewer_idx
  on public.fit_snapshots (viewer_id, side, score desc nulls last);

alter table public.fit_snapshots enable row level security;

drop policy if exists fit_snapshots_own on public.fit_snapshots;
create policy fit_snapshots_own
  on public.fit_snapshots
  for select to authenticated
  using (
    viewer_id = (select auth.uid())
    or subject_user_id = (select auth.uid())
  );

revoke insert, update, delete on public.fit_snapshots from authenticated, anon;
grant select on public.fit_snapshots to authenticated;

create or replace function public.refresh_fit_snapshots(p_side text, p_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  id uuid;
  fit record;
  kind text;
begin
  if me is null or p_side not in ('tenant', 'flatmate') or p_ids is null then
    return;
  end if;
  if p_side = 'tenant' then
    for fit in select * from public.flat_fit(p_ids) loop
      kind := coalesce(private.listing_kind_for(fit.listing_id), 'property');
      update public.fit_snapshots s
         set score = fit.score,
             band = fit.band,
             factors = coalesce(fit.factors, '[]'::jsonb),
             subject_user_id = p.host_user_id,
             updated_at = now()
        from public.properties p
       where p.id = fit.listing_id
         and s.viewer_id = me
         and s.side = 'tenant'
         and s.listing_id = fit.listing_id
         and s.listing_kind = kind;
      if not found then
        insert into public.fit_snapshots (
          viewer_id, subject_user_id, listing_id, listing_kind, side, score, band, factors, updated_at
        )
        select me, p.host_user_id, fit.listing_id, kind, 'tenant',
               fit.score, fit.band, coalesce(fit.factors, '[]'::jsonb), now()
        from public.properties p
        where p.id = fit.listing_id;
      end if;
    end loop;
  else
    foreach id in array p_ids loop
      for fit in select * from public.flatmate_fit(array[id]) loop
        update public.fit_snapshots s
           set score = fit.score,
               band = fit.band,
               factors = coalesce(fit.factors, '[]'::jsonb),
               updated_at = now()
         where s.viewer_id = me
           and s.side = 'flatmate'
           and s.subject_user_id = fit.user_id
           and s.listing_kind = 'user';
        if not found then
          insert into public.fit_snapshots (
            viewer_id, subject_user_id, listing_id, listing_kind, side, score, band, factors, updated_at
          ) values (
            me, fit.user_id, null, 'user', 'flatmate',
            fit.score, fit.band, coalesce(fit.factors, '[]'::jsonb), now()
          );
        end if;
      end loop;
    end loop;
  end if;
end;
$f$;

revoke all on function public.refresh_fit_snapshots(text, uuid[]) from public, anon;
grant execute on function public.refresh_fit_snapshots(text, uuid[]) to authenticated;

commit;
