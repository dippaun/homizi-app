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
create type public.property_type as enum ('apartment','independent_house','villa','pg','studio','shared_room','private_room');
create type public.furnishing as enum ('unfurnished','semi_furnished','furnished');
create type public.listing_status as enum ('draft','published','paused','removed','expired');
create table public.role_tenant (
  user_id uuid primary key references public.users(id), looking_for text[] not null default '{}',
  search_city text, preferred_localities text[] not null default '{}', bhk_preference text[] not null default '{}',
  furnishing_preference text[] not null default '{}', budget_min_inr int, budget_max_inr int, move_in_date date,
  move_in_flexibility text, household_type text, pets text, discoverable_as_flatmate boolean, open_to_flatmates boolean,
  updated_at timestamptz default now());
create table public.role_tenant_lifestyle (
  user_id uuid primary key references public.role_tenant(user_id), food text, food_dealbreaker boolean not null default false,
  smoking text, smoking_dealbreaker boolean not null default false, drinking text, drinking_dealbreaker boolean not null default false,
  pets_dealbreaker boolean not null default false, sleep_schedule text, cleanliness smallint, guests text, social_style text,
  work_from_home text, cooking text, hobbies text[] not null default '{}', flatmate_gender_pref text, pets_welcome boolean,
  flatmate_occupancy text, flatmate_note text, updated_at timestamptz default now());
create table public.account_identity (user_id uuid primary key, gender text, date_of_birth date, languages text[] not null default '{}');
create table public.account_offices (id uuid primary key default gen_random_uuid(), user_id uuid not null, label text default 'Office', area text not null,
  place_id text, latitude double precision, longitude double precision, transport_mode text not null default 'two_wheeler',
  max_commute_minutes smallint not null default 30, is_primary boolean not null default false, updated_at timestamptz default now());
create table public.match_preferences (user_id uuid not null, side text not null, ranked text[] not null default '{}',
  must_have text[] not null default '{}', flexible text[] not null default '{}', updated_at timestamptz default now(), primary key(user_id, side),
  constraint mp_side check (side in ('tenant','host')), constraint mp_ranked check (cardinality(ranked) <= 10),
  constraint mp_factors check ((ranked || must_have || flexible) <@ array['budget','location','commute','move_in','property_type','furnishing',
      'lifestyle','food','smoking','drinking','pets','flatmate_gender','occupation','verified','response_time']::text[]));
create table public.properties (id uuid primary key default gen_random_uuid(), host_user_id uuid not null, title text, locality text not null, city text not null,
  property_type public.property_type not null, furnishing public.furnishing not null, rent_inr int not null, deposit_inr int default 0,
  maintenance_inr int not null default 0, status public.listing_status not null default 'published', available_from date,
  approx_latitude numeric(6,3), approx_longitude numeric(6,3), non_veg_allowed boolean not null default false, pets_allowed boolean not null default false,
  preferred_tenants text[] not null default '{}', listing_verified boolean);
create table public.property_features (property_id uuid, feature_key text, value text, primary key(property_id, feature_key));
create table public.blocks (blocker_id uuid, blocked_user_id uuid);
\endif
