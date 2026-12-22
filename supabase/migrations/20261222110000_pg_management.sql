-- PG management: rooms, beds, tenancies, monthly rent and issues for a PG
-- owner's own PG (a row in public.properties they host).
--
-- Who can do what
--   * The PG owner (properties.host_user_id) reads and changes every row of
--     their own PG.
--   * A resident reads their own tenancy, their own rent rows, the room and
--     bed they live in, and raises and reads their own issues.
--   * Nobody else sees any of it. Signed-out visitors see nothing.
-- Additive only: no existing table changes.

create table if not exists public.pg_rooms (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties (id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 40),
  sharing smallint not null check (sharing between 1 and 6),
  rent_per_bed_inr integer not null check (rent_per_bed_inr between 500 and 500000),
  floor smallint check (floor between -2 and 100),
  amenities text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists pg_rooms_property_idx on public.pg_rooms (property_id);

create table if not exists public.pg_beds (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.pg_rooms (id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 20),
  status text not null default 'open'
    check (status in ('open', 'held', 'occupied', 'blocked')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (room_id, label)
);
create index if not exists pg_beds_room_idx on public.pg_beds (room_id);

create table if not exists public.pg_tenancies (
  id uuid primary key default gen_random_uuid(),
  bed_id uuid not null references public.pg_beds (id) on delete restrict,
  tenant_user_id uuid references public.users (id) on delete set null,
  tenant_name text not null check (char_length(btrim(tenant_name)) between 1 and 80),
  move_in_on date not null,
  move_out_on date,
  deposit_inr integer not null default 0 check (deposit_inr between 0 and 5000000),
  deposit_refund_inr integer check (deposit_refund_inr between 0 and 5000000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (move_out_on is null or move_out_on >= move_in_on),
  check (deposit_refund_inr is null or deposit_refund_inr <= deposit_inr)
);
create index if not exists pg_tenancies_bed_idx on public.pg_tenancies (bed_id);
create index if not exists pg_tenancies_tenant_idx on public.pg_tenancies (tenant_user_id);
-- One person living in a bed at a time.
create unique index if not exists pg_tenancies_one_current_per_bed
  on public.pg_tenancies (bed_id) where move_out_on is null;

create table if not exists public.pg_rent_ledger (
  id uuid primary key default gen_random_uuid(),
  tenancy_id uuid not null references public.pg_tenancies (id) on delete cascade,
  month date not null check (extract(day from month) = 1),
  amount_inr integer not null check (amount_inr between 0 and 5000000),
  paid_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tenancy_id, month)
);

create table if not exists public.pg_issues (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties (id) on delete cascade,
  raised_by uuid not null default auth.uid() references public.users (id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 140),
  details text check (details is null or char_length(details) <= 1000),
  status text not null default 'open' check (status in ('open', 'in_progress', 'resolved')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists pg_issues_property_idx on public.pg_issues (property_id, status);
create index if not exists pg_issues_raised_by_idx on public.pg_issues (raised_by);

-- updated_at on every change.
do $$
declare
  t text;
begin
  foreach t in array array['pg_rooms', 'pg_beds', 'pg_tenancies', 'pg_rent_ledger', 'pg_issues'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_set_updated_at', t);
    execute format(
      'create trigger %I before update on public.%I for each row execute function public.set_updated_at()',
      t || '_set_updated_at', t
    );
  end loop;
end $$;

-- Ownership checks. Security definer so the policies do not recurse.
create or replace function public.pg_owns_property(p_property uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.properties p
     where p.id = p_property and p.host_user_id = auth.uid()
  );
$$;

create or replace function public.pg_room_property(p_room uuid)
returns uuid
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select property_id from public.pg_rooms where id = p_room;
$$;

create or replace function public.pg_bed_property(p_bed uuid)
returns uuid
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select r.property_id
    from public.pg_beds b
    join public.pg_rooms r on r.id = b.room_id
   where b.id = p_bed;
$$;

create or replace function public.pg_tenancy_property(p_tenancy uuid)
returns uuid
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.pg_bed_property(t.bed_id)
    from public.pg_tenancies t
   where t.id = p_tenancy;
$$;

-- True when the signed-in person lives (or lived) in this bed / room / PG.
create or replace function public.pg_is_resident_of_bed(p_bed uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.pg_tenancies t
     where t.bed_id = p_bed and t.tenant_user_id = auth.uid()
  );
$$;

create or replace function public.pg_is_current_resident(p_property uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.pg_tenancies t
     where t.tenant_user_id = auth.uid()
       and t.move_out_on is null
       and public.pg_bed_property(t.bed_id) = p_property
  );
$$;

revoke all on function public.pg_owns_property(uuid) from public, anon;
revoke all on function public.pg_room_property(uuid) from public, anon;
revoke all on function public.pg_bed_property(uuid) from public, anon;
revoke all on function public.pg_tenancy_property(uuid) from public, anon;
revoke all on function public.pg_is_resident_of_bed(uuid) from public, anon;
revoke all on function public.pg_is_current_resident(uuid) from public, anon;
grant execute on function public.pg_owns_property(uuid) to authenticated;
grant execute on function public.pg_room_property(uuid) to authenticated;
grant execute on function public.pg_bed_property(uuid) to authenticated;
grant execute on function public.pg_tenancy_property(uuid) to authenticated;
grant execute on function public.pg_is_resident_of_bed(uuid) to authenticated;
grant execute on function public.pg_is_current_resident(uuid) to authenticated;

alter table public.pg_rooms enable row level security;
alter table public.pg_beds enable row level security;
alter table public.pg_tenancies enable row level security;
alter table public.pg_rent_ledger enable row level security;
alter table public.pg_issues enable row level security;

-- Rooms
drop policy if exists pg_rooms_owner_all on public.pg_rooms;
create policy pg_rooms_owner_all on public.pg_rooms for all to authenticated
  using (public.pg_owns_property(property_id))
  with check (public.pg_owns_property(property_id));
drop policy if exists pg_rooms_resident_read on public.pg_rooms;
create policy pg_rooms_resident_read on public.pg_rooms for select to authenticated
  using (exists (
    select 1 from public.pg_beds b
     where b.room_id = pg_rooms.id and public.pg_is_resident_of_bed(b.id)
  ));

-- Beds
drop policy if exists pg_beds_owner_all on public.pg_beds;
create policy pg_beds_owner_all on public.pg_beds for all to authenticated
  using (public.pg_owns_property(public.pg_room_property(room_id)))
  with check (public.pg_owns_property(public.pg_room_property(room_id)));
drop policy if exists pg_beds_resident_read on public.pg_beds;
create policy pg_beds_resident_read on public.pg_beds for select to authenticated
  using (public.pg_is_resident_of_bed(id));

-- Tenancies
drop policy if exists pg_tenancies_owner_all on public.pg_tenancies;
create policy pg_tenancies_owner_all on public.pg_tenancies for all to authenticated
  using (public.pg_owns_property(public.pg_bed_property(bed_id)))
  with check (public.pg_owns_property(public.pg_bed_property(bed_id)));
drop policy if exists pg_tenancies_resident_read on public.pg_tenancies;
create policy pg_tenancies_resident_read on public.pg_tenancies for select to authenticated
  using (tenant_user_id = auth.uid());

-- Rent
drop policy if exists pg_rent_owner_all on public.pg_rent_ledger;
create policy pg_rent_owner_all on public.pg_rent_ledger for all to authenticated
  using (public.pg_owns_property(public.pg_tenancy_property(tenancy_id)))
  with check (public.pg_owns_property(public.pg_tenancy_property(tenancy_id)));
drop policy if exists pg_rent_resident_read on public.pg_rent_ledger;
create policy pg_rent_resident_read on public.pg_rent_ledger for select to authenticated
  using (exists (
    select 1 from public.pg_tenancies t
     where t.id = pg_rent_ledger.tenancy_id and t.tenant_user_id = auth.uid()
  ));

-- Issues
drop policy if exists pg_issues_owner_read on public.pg_issues;
create policy pg_issues_owner_read on public.pg_issues for select to authenticated
  using (public.pg_owns_property(property_id));
drop policy if exists pg_issues_owner_update on public.pg_issues;
create policy pg_issues_owner_update on public.pg_issues for update to authenticated
  using (public.pg_owns_property(property_id))
  with check (public.pg_owns_property(property_id));
drop policy if exists pg_issues_resident_read on public.pg_issues;
create policy pg_issues_resident_read on public.pg_issues for select to authenticated
  using (raised_by = auth.uid());
drop policy if exists pg_issues_resident_insert on public.pg_issues;
create policy pg_issues_resident_insert on public.pg_issues for insert to authenticated
  with check (
    raised_by = auth.uid()
    and status = 'open'
    and (public.pg_is_current_resident(property_id) or public.pg_owns_property(property_id))
  );

revoke all on public.pg_rooms, public.pg_beds, public.pg_tenancies,
  public.pg_rent_ledger, public.pg_issues from anon;
grant select, insert, update, delete on public.pg_rooms, public.pg_beds,
  public.pg_tenancies, public.pg_rent_ledger to authenticated;
grant select, insert, update on public.pg_issues to authenticated;
