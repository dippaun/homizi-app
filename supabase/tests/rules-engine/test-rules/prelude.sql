create schema auth; create schema private;
create role authenticated; create role anon;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.uid', true),'')::uuid $$;
create table public.users (id uuid primary key);
create table public.staff_roles (user_id uuid primary key);
create function public.set_updated_at() returns trigger language plpgsql as $$ begin new.updated_at := now(); return new; end $$;
create function public.is_staff() returns boolean language sql stable as $$ select exists (select 1 from public.staff_roles where user_id = auth.uid()) $$;
