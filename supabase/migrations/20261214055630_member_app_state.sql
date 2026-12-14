-- Everything a member sets in the app lives in the database, not on the phone.
--
-- Until now about twenty of the app's per-person choices were saved only in
-- the browser or phone storage (priorities order, search setup, applied
-- filters, saved search, office locations, roommate ask answers, role setup,
-- the listing draft copy, rent splits, seeker shortlist and more). A new
-- phone, another browser or a cleared cache lost them, and two people on one
-- browser could see each other's. Deep asked on 14 Dec 2026 that all data
-- come from the database.
--
-- member_app_state keeps those values per member, one row per key. The app
-- reads and writes it for every per-person key; only device settings (theme,
-- splash seen) stay on the device.
--
-- Not applied to the hosted project until Deep says yes.

create table if not exists public.member_app_state (
  user_id uuid not null references auth.users (id) on delete cascade,
  key text not null,
  value text not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, key),
  constraint member_app_state_key check (
    char_length(key) between 1 and 120 and key ~ '^[A-Za-z0-9_.:-]+$'
  ),
  constraint member_app_state_value check (char_length(value) <= 200000)
);

comment on table public.member_app_state is
  'Per-member app settings and drafts that used to live on the device. One row per key.';

alter table public.member_app_state enable row level security;

create policy member_app_state_own_select on public.member_app_state
  for select to authenticated using (user_id = (select auth.uid()));
create policy member_app_state_own_insert on public.member_app_state
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy member_app_state_own_update on public.member_app_state
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy member_app_state_own_delete on public.member_app_state
  for delete to authenticated using (user_id = (select auth.uid()));

revoke all on public.member_app_state from anon, public;
grant select, insert, update, delete on public.member_app_state to authenticated;

create or replace function private.member_app_state_touch()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists member_app_state_touch on public.member_app_state;
create trigger member_app_state_touch
  before update on public.member_app_state
  for each row execute function private.member_app_state_touch();
