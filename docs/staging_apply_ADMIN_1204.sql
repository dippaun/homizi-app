-- Official HOMIZI posts and the admin overview, for staging project
-- loraalfiuklespaldotd.
-- NOT APPLIED. Paste this file in the Supabase SQL editor only after Deep
-- says yes. It is safe to run twice. It does not print or store a key.
--
-- README
-- 20261206100000_homizi_official_posts
--   Adds homizi_posts (staff write, everyone reads) and admin_overview()
--   (staff only). The app hides official posts and falls back to plain
--   counts until this runs.

begin;

-- Official HOMIZI posts and the staff overview.
--
-- homizi_posts holds announcements, listings, and roommate posts written by
-- staff. Every member and guest can read active posts, in every city and for
-- every role. Only staff (public.is_staff(), backed by staff_roles) can write.
-- admin_overview() returns the counts the admin hub shows, for staff only.

create table if not exists public.homizi_posts (
  id uuid primary key default gen_random_uuid(),
  kind text not null default 'announcement'
    check (kind in ('announcement', 'listing', 'roommate')),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  body text not null default '' check (char_length(body) <= 1000),
  -- Null means every city. The app shows official posts everywhere anyway;
  -- the city is only a label on the card.
  city text check (city is null or char_length(city) <= 60),
  property_id uuid references public.properties(id) on delete set null,
  pinned boolean not null default true,
  active boolean not null default true,
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists homizi_posts_feed_idx
  on public.homizi_posts (active, pinned desc, created_at desc);

alter table public.homizi_posts enable row level security;

revoke all on public.homizi_posts from anon, authenticated;
grant select on public.homizi_posts to anon, authenticated;
grant insert, update on public.homizi_posts to authenticated;

drop policy if exists homizi_posts_read on public.homizi_posts;
create policy homizi_posts_read on public.homizi_posts
  for select to anon, authenticated
  using (active or public.is_staff());

drop policy if exists homizi_posts_staff_insert on public.homizi_posts;
create policy homizi_posts_staff_insert on public.homizi_posts
  for insert to authenticated
  with check (public.is_staff() and created_by = auth.uid());

drop policy if exists homizi_posts_staff_update on public.homizi_posts;
create policy homizi_posts_staff_update on public.homizi_posts
  for update to authenticated
  using (public.is_staff())
  with check (public.is_staff());

create or replace function public.homizi_posts_touch()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists homizi_posts_touch on public.homizi_posts;
create trigger homizi_posts_touch
  before update on public.homizi_posts
  for each row execute function public.homizi_posts_touch();

create or replace function public.admin_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'people', (select count(*) from public.users),
    'listings', (select count(*) from public.properties where status = 'published'),
    'roommates', (select count(*) from public.roommate_profiles where discoverable),
    'requirements', (select count(*) from public.listing_requirements where status = 'published'),
    'likes', (select count(*) from public.interests where action = 'like'),
    'matches', (select count(*) from public.matches where status = 'active'),
    'reports', (select count(*) from public.reports where status in ('open', 'reviewing')),
    'kyc_pending', (select count(*) from public.identity_checks where status = 'pending'),
    'premium', (select count(*) from public.premium_status where status = 'active'),
    'roles_to_review', (select count(*) from public.account_roles where status = 'submitted'),
    'official_posts', (select count(*) from public.homizi_posts where active)
  );
end;
$$;

revoke all on function public.admin_overview() from public, anon;
grant execute on function public.admin_overview() to authenticated;

insert into supabase_migrations.schema_migrations (version, name, statements)
values (
  '20261206100000',
  'homizi_official_posts',
  array['docs/staging_apply_ADMIN_1204.sql']
)
on conflict (version) do update
set name = excluded.name,
    statements = excluded.statements;

commit;

/*
-- ADMIN GRANT (separate yes). Makes Deep's account staff.
insert into public.staff_roles (user_id)
select id from auth.users where email = 'deeppaun123@gmail.com'
on conflict do nothing;

-- ROLLBACK START
drop function if exists public.admin_overview();
drop table if exists public.homizi_posts;
drop function if exists public.homizi_posts_touch();
delete from supabase_migrations.schema_migrations where version = '20261206100000';
-- ROLLBACK END
*/
