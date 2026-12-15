-- Live inbox alerts (new posting, good roommate match, new interest, new
-- message) are built from existing rows, not from public.notifications, so a
-- Dismiss had nowhere to be saved and came back on every reload. One row per
-- account and alert key; each person reads and writes only their own rows.
create table if not exists public.notice_dismissals (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  notice_key text not null check (char_length(notice_key) between 1 and 200),
  created_at timestamptz not null default now(),
  primary key (user_id, notice_key)
);

alter table public.notice_dismissals enable row level security;

drop policy if exists notice_dismissals_own_select on public.notice_dismissals;
create policy notice_dismissals_own_select on public.notice_dismissals
  for select to authenticated using (user_id = auth.uid());

drop policy if exists notice_dismissals_own_insert on public.notice_dismissals;
create policy notice_dismissals_own_insert on public.notice_dismissals
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists notice_dismissals_own_update on public.notice_dismissals;
create policy notice_dismissals_own_update on public.notice_dismissals
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

revoke all on public.notice_dismissals from anon;
grant select, insert, update on public.notice_dismissals to authenticated;
