-- Draft only. Not applied.
-- Premium status for the signed-in account. The app reads this row.
-- There is no payment column and no client insert, so a tap cannot
-- mark a plan active.

create table if not exists public.premium_status (
  user_id uuid primary key references public.users (id) on delete cascade,
  plan text,
  status text not null default 'inactive',
  started_at timestamptz,
  ends_at timestamptz,
  updated_at timestamptz not null default now(),
  constraint premium_status_plan check (
    plan is null or plan in ('monthly', 'annual')
  ),
  constraint premium_status_status check (status in ('inactive', 'active'))
);

alter table public.premium_status enable row level security;

drop policy if exists premium_status_select_own on public.premium_status;
create policy premium_status_select_own on public.premium_status
  for select to authenticated
  using (user_id = auth.uid());

grant select on public.premium_status to authenticated;
