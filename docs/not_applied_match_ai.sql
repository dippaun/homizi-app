-- NOT APPLIED. Do not run this against staging from the app or from CI.
--
-- Cache for the match-ai edge function. The function still works if this
-- file has not been pasted: it skips the tables and calls Claude.
-- Apply only after review, in the Supabase SQL editor for project
-- loraalfiuklespaldotd.
--
-- match_ai_profiles: one row per signed-in user. Recomputed when their
-- saved answers change. Screens read this so they do not wait on Claude.
-- match_ai_cache: one explanation per user, target, and answers hash.

create table if not exists public.match_ai_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  answers_hash text not null check (char_length(answers_hash) between 8 and 64),
  payload jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.match_ai_cache (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  target_kind text not null check (target_kind in ('listing', 'roommate', 'profile')),
  target_id text not null default '',
  answers_hash text not null check (char_length(answers_hash) between 8 and 64),
  payload jsonb not null,
  created_at timestamptz not null default now(),
  constraint match_ai_cache_unique unique (user_id, target_kind, target_id, answers_hash)
);

alter table public.match_ai_profiles enable row level security;
alter table public.match_ai_profiles force row level security;
alter table public.match_ai_cache enable row level security;
alter table public.match_ai_cache force row level security;

revoke all on table public.match_ai_profiles from public, anon;
revoke all on table public.match_ai_cache from public, anon;

grant select, insert, update on table public.match_ai_profiles to authenticated;
grant select, insert, update on table public.match_ai_cache to authenticated;

drop policy if exists match_ai_profiles_select on public.match_ai_profiles;
create policy match_ai_profiles_select
  on public.match_ai_profiles
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists match_ai_profiles_insert on public.match_ai_profiles;
create policy match_ai_profiles_insert
  on public.match_ai_profiles
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists match_ai_profiles_update on public.match_ai_profiles;
create policy match_ai_profiles_update
  on public.match_ai_profiles
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists match_ai_cache_select on public.match_ai_cache;
create policy match_ai_cache_select
  on public.match_ai_cache
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists match_ai_cache_insert on public.match_ai_cache;
create policy match_ai_cache_insert
  on public.match_ai_cache
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists match_ai_cache_update on public.match_ai_cache;
create policy match_ai_cache_update
  on public.match_ai_cache
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
