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
-- columns and tables from later staging migrations that the matching and rules migrations read
alter table public.role_tenant add column if not exists open_to_flatmates boolean;
alter table public.role_tenant_lifestyle add column if not exists pets_welcome boolean,
  add column if not exists flatmate_occupancy text, add column if not exists flatmate_note text;
create type public.property_type as enum ('apartment','independent_house','villa','pg','studio','shared_room','private_room');
create type public.furnishing as enum ('unfurnished','semi_furnished','furnished');
create type public.listing_status as enum ('draft','published','paused','removed','expired');
create table public.properties (id uuid primary key default gen_random_uuid(), host_user_id uuid not null, title text, locality text not null, city text not null,
  property_type public.property_type not null, furnishing public.furnishing not null, rent_inr int not null, deposit_inr int default 0,
  maintenance_inr int not null default 0, status public.listing_status not null default 'published', available_from date,
  approx_latitude numeric(6,3), approx_longitude numeric(6,3), non_veg_allowed boolean not null default false, pets_allowed boolean not null default false,
  preferred_tenants text[] not null default '{}', listing_verified boolean);
create table public.property_features (property_id uuid, feature_key text, value text, primary key(property_id, feature_key));
create table public.blocks (blocker_id uuid, blocked_user_id uuid);
create type public.interest_target_type as enum ('property','listing_requirement','user');
create type public.interest_action as enum ('like','pass','save');
create table public.interests (id uuid primary key default gen_random_uuid(), actor_user_id uuid not null references public.users(id),
  target_type public.interest_target_type not null, target_id uuid not null, action public.interest_action not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (actor_user_id, target_type, target_id, action));
create unique index interests_one_stance on public.interests (actor_user_id, target_type, target_id) where action in ('like','pass');
\endif
