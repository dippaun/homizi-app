-- On a migrated database this harness is already applied.
-- psql (supabase test db) records one pass and skips the body.
-- The pglite runner strips these lines.
select case when to_regclass('auth.users') is not null then 1 else 0 end as homizi_schema_ready \gset
\if :homizi_schema_ready
begin;
select plan(1);
select pass('rules fixture skipped; the app schema is already installed');
select * from finish();
rollback;
\endif
select case when to_regclass('auth.users') is null then 1 else 0 end as homizi_schema_missing \gset
\if :homizi_schema_missing
create schema auth; create schema private;
create role authenticated; create role anon;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.uid', true),'')::uuid $$;
create table public.users (id uuid primary key);
create table public.staff_roles (user_id uuid primary key);
create function public.set_updated_at() returns trigger language plpgsql as $$ begin new.updated_at := now(); return new; end $$;
create function public.is_staff() returns boolean language sql stable as $$ select exists (select 1 from public.staff_roles where user_id = auth.uid()) $$;
\endif
