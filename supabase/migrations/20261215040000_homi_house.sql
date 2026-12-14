-- =====================================================================
-- HOMIZI · Virtual Homi House (Deep, 15 Dec 2026)
-- Migration: 20261215040000_homi_house.sql
--
-- A person who has a flat creates a Homi House and gets a 6-character
-- code. Flatmates join with that code. The house has a floor plan made
-- from its size (1 RK to 4 BHK): bedrooms, hall, kitchen, bathroom, each
-- with a position on a 100 x 100 plan, so the app draws the plan from the
-- database. Members add beds to rooms and each member takes one bed. The
-- app shows a face pin on every taken bed and an "Open" pin on a free bed.
--
-- A listed house (is_listed) shows to signed-in people in the same city,
-- so a new roommate sees exactly which bed is free and who lives there.
-- The join code is never shown outside the house.
--
-- Tables are read through the RPCs below (security definer). Members can
-- read their own house rows directly. Nothing is deleted from other tables.
-- NOT APPLIED. Grok applies this.
-- =====================================================================

begin;

create table if not exists public.homi_houses (
  id            uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references public.users (id) on delete cascade,
  name          text not null,
  layout        text not null,
  city          text not null,
  locality      text,
  rent_per_bed_inr integer,
  join_code     text not null unique,
  is_listed     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint hh_name check (char_length(btrim(name)) between 2 and 40),
  constraint hh_layout check (layout in ('1rk','1bhk','2bhk','3bhk','4bhk')),
  constraint hh_city check (char_length(btrim(city)) between 2 and 60),
  constraint hh_rent check (rent_per_bed_inr is null or rent_per_bed_inr between 500 and 200000),
  constraint hh_code check (join_code ~ '^[A-HJ-NP-Z2-9]{6}$')
);

create table if not exists public.homi_house_rooms (
  id        uuid primary key default gen_random_uuid(),
  house_id  uuid not null references public.homi_houses (id) on delete cascade,
  kind      text not null,
  label     text not null,
  position  smallint not null,
  -- Place on the house plan, in percent of the plan's width and height.
  x smallint not null, y smallint not null, w smallint not null, h smallint not null,
  constraint hr_kind check (kind in ('bedroom','hall','kitchen','bathroom','balcony')),
  constraint hr_box check (x between 0 and 100 and y between 0 and 100
                           and w between 5 and 100 and h between 5 and 100
                           and x + w <= 100 and y + h <= 100),
  unique (house_id, position)
);

create table if not exists public.homi_house_beds (
  id               uuid primary key default gen_random_uuid(),
  house_id         uuid not null references public.homi_houses (id) on delete cascade,
  room_id          uuid not null references public.homi_house_rooms (id) on delete cascade,
  position         smallint not null,
  occupant_user_id uuid references public.users (id) on delete set null,
  created_at       timestamptz not null default now(),
  unique (room_id, position)
);
-- One bed per person per house.
create unique index if not exists homi_house_beds_one_per_person
  on public.homi_house_beds (house_id, occupant_user_id)
  where occupant_user_id is not null;

create table if not exists public.homi_house_members (
  house_id  uuid not null references public.homi_houses (id) on delete cascade,
  user_id   uuid not null references public.users (id) on delete cascade,
  role      text not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (house_id, user_id),
  constraint hm_role check (role in ('owner','member'))
);

create index if not exists homi_houses_owner_idx on public.homi_houses (owner_user_id);
create index if not exists homi_houses_city_idx on public.homi_houses (lower(city)) where is_listed;
create index if not exists homi_house_rooms_house_idx on public.homi_house_rooms (house_id);
create index if not exists homi_house_beds_house_idx on public.homi_house_beds (house_id);
create index if not exists homi_house_beds_room_idx on public.homi_house_beds (room_id);
create index if not exists homi_house_beds_occupant_idx on public.homi_house_beds (occupant_user_id);
create index if not exists homi_house_members_user_idx on public.homi_house_members (user_id);

alter table public.homi_houses enable row level security;
alter table public.homi_house_rooms enable row level security;
alter table public.homi_house_beds enable row level security;
alter table public.homi_house_members enable row level security;

create or replace function private.is_homi_member(p_house uuid)
returns boolean language sql stable security definer set search_path = '' as $f$
  select exists (select 1 from public.homi_house_members m
                  where m.house_id = p_house and m.user_id = (select auth.uid()))
$f$;
revoke all on function private.is_homi_member(uuid) from public, anon;
grant execute on function private.is_homi_member(uuid) to authenticated;

drop policy if exists hh_member_read on public.homi_houses;
create policy hh_member_read on public.homi_houses for select to authenticated
  using (private.is_homi_member(id));
drop policy if exists hr_member_read on public.homi_house_rooms;
create policy hr_member_read on public.homi_house_rooms for select to authenticated
  using (private.is_homi_member(house_id));
drop policy if exists hb_member_read on public.homi_house_beds;
create policy hb_member_read on public.homi_house_beds for select to authenticated
  using (private.is_homi_member(house_id));
drop policy if exists hm_member_read on public.homi_house_members;
create policy hm_member_read on public.homi_house_members for select to authenticated
  using (private.is_homi_member(house_id));
grant select on public.homi_houses, public.homi_house_rooms,
  public.homi_house_beds, public.homi_house_members to authenticated;
-- All writes go through the functions below.
revoke insert, update, delete on public.homi_houses, public.homi_house_rooms,
  public.homi_house_beds, public.homi_house_members from authenticated, anon;

-- ---------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------
create or replace function private.homi_code()
returns text language plpgsql volatile set search_path = '' as $f$
declare
  letters constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text;
begin
  loop
    code := '';
    for i in 1..6 loop
      code := code || substr(letters, 1 + floor(random() * length(letters))::int, 1);
    end loop;
    exit when not exists (select 1 from public.homi_houses h where h.join_code = code);
  end loop;
  return code;
end;
$f$;

-- The plan for each size: bedrooms along the top, hall, kitchen and
-- bathroom below. Values are percent of the plan.
create or replace function private.homi_plan(p_layout text)
returns table (kind text, label text, x int, y int, w int, h int)
language sql immutable as $f$
  select v.kind, v.label, v.x, v.y, v.w, v.h from (values
    ('1rk','bedroom','Room',0,0,100,60),
    ('1rk','kitchen','Kitchen',0,60,60,40),
    ('1rk','bathroom','Bathroom',60,60,40,40),

    ('1bhk','bedroom','Bedroom 1',0,0,50,55),
    ('1bhk','hall','Hall',50,0,50,55),
    ('1bhk','kitchen','Kitchen',0,55,60,45),
    ('1bhk','bathroom','Bathroom',60,55,40,45),

    ('2bhk','bedroom','Bedroom 1',0,0,50,45),
    ('2bhk','bedroom','Bedroom 2',50,0,50,45),
    ('2bhk','hall','Hall',0,45,60,55),
    ('2bhk','kitchen','Kitchen',60,45,40,30),
    ('2bhk','bathroom','Bathroom',60,75,40,25),

    ('3bhk','bedroom','Bedroom 1',0,0,34,45),
    ('3bhk','bedroom','Bedroom 2',34,0,33,45),
    ('3bhk','bedroom','Bedroom 3',67,0,33,45),
    ('3bhk','hall','Hall',0,45,60,55),
    ('3bhk','kitchen','Kitchen',60,45,40,30),
    ('3bhk','bathroom','Bathroom',60,75,40,25),

    ('4bhk','bedroom','Bedroom 1',0,0,25,45),
    ('4bhk','bedroom','Bedroom 2',25,0,25,45),
    ('4bhk','bedroom','Bedroom 3',50,0,25,45),
    ('4bhk','bedroom','Bedroom 4',75,0,25,45),
    ('4bhk','hall','Hall',0,45,60,55),
    ('4bhk','kitchen','Kitchen',60,45,40,30),
    ('4bhk','bathroom','Bathroom',60,75,40,25)
  ) v(layout, kind, label, x, y, w, h)
  where v.layout = p_layout
$f$;

-- The whole house as one JSON: rooms with their beds, each bed with its
-- occupant's public name and photo path. p_with_code adds the join code
-- (members only).
create or replace function private.homi_house_json(p_house uuid, p_with_code boolean)
returns jsonb language sql stable security definer set search_path = '' as $f$
  select jsonb_build_object(
    'id', h.id,
    'name', h.name,
    'layout', h.layout,
    'city', h.city,
    'locality', h.locality,
    'rent_per_bed_inr', h.rent_per_bed_inr,
    'is_listed', h.is_listed,
    'owner_user_id', h.owner_user_id,
    'join_code', case when p_with_code then h.join_code end,
    'beds_total', (select count(*) from public.homi_house_beds b where b.house_id = h.id),
    'beds_open', (select count(*) from public.homi_house_beds b
                   where b.house_id = h.id and b.occupant_user_id is null),
    'rooms', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', r.id, 'kind', r.kind, 'label', r.label, 'position', r.position,
               'x', r.x, 'y', r.y, 'w', r.w, 'h', r.h,
               'beds', coalesce((
                 select jsonb_agg(jsonb_build_object(
                          'id', b.id,
                          'position', b.position,
                          'occupant', case when b.occupant_user_id is null then null else
                            jsonb_build_object(
                              'user_id', b.occupant_user_id,
                              'name', coalesce(nullif(btrim(ai.public_name), ''),
                                               nullif(btrim(p.display_name), ''), 'Homizi member'),
                              'avatar_path', coalesce(ai.avatar_path, p.avatar_path))
                          end)
                        order by b.position)
                   from public.homi_house_beds b
                   left join public.account_identity ai on ai.user_id = b.occupant_user_id
                   left join public.profiles p on p.user_id = b.occupant_user_id
                  where b.room_id = r.id), '[]'::jsonb))
             order by r.position)
        from public.homi_house_rooms r where r.house_id = h.id), '[]'::jsonb),
    'members', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'role', m.role) order by m.joined_at)
        from public.homi_house_members m where m.house_id = h.id), '[]'::jsonb)
  )
  from public.homi_houses h
  where h.id = p_house
$f$;
revoke all on function private.homi_house_json(uuid, boolean) from public, anon, authenticated;

create or replace function private.homi_require_member(p_house uuid)
returns void language plpgsql stable security definer set search_path = '' as $f$
begin
  if (select auth.uid()) is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if not private.is_homi_member(p_house) then
    raise exception 'You are not in this Homi House.' using errcode = '42501';
  end if;
end;
$f$;

create or replace function private.homi_require_owner(p_house uuid)
returns void language plpgsql stable security definer set search_path = '' as $f$
begin
  if (select auth.uid()) is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.homi_houses h
                  where h.id = p_house and h.owner_user_id = (select auth.uid())) then
    raise exception 'Only the person who made this Homi House can change it.' using errcode = '42501';
  end if;
end;
$f$;

-- ---------------------------------------------------------------------
-- RPCs
-- ---------------------------------------------------------------------

-- Makes a house for the signed-in person: plan rooms, one bed per bedroom,
-- and the maker in the first bed. One house per person.
create or replace function public.create_homi_house(
  p_name text, p_layout text, p_city text, p_locality text default null,
  p_rent_per_bed_inr integer default null)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  hid uuid;
  pos int := 0;
  rm record;
  rid uuid;
  first_bed uuid;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if exists (select 1 from public.homi_house_members m where m.user_id = me) then
    raise exception 'You are already in a Homi House. Leave it first.' using errcode = '23505';
  end if;
  if coalesce(p_layout, '') not in ('1rk','1bhk','2bhk','3bhk','4bhk') then
    raise exception 'Pick the size of the flat.' using errcode = '22023';
  end if;
  insert into public.homi_houses (owner_user_id, name, layout, city, locality, rent_per_bed_inr, join_code)
  values (me, btrim(p_name), p_layout, btrim(p_city), nullif(btrim(coalesce(p_locality, '')), ''),
          p_rent_per_bed_inr, private.homi_code())
  returning id into hid;
  for rm in select * from private.homi_plan(p_layout) loop
    pos := pos + 1;
    insert into public.homi_house_rooms (house_id, kind, label, position, x, y, w, h)
    values (hid, rm.kind, rm.label, pos, rm.x, rm.y, rm.w, rm.h)
    returning id into rid;
    if rm.kind = 'bedroom' then
      insert into public.homi_house_beds (house_id, room_id, position)
      values (hid, rid, 1);
    end if;
  end loop;
  insert into public.homi_house_members (house_id, user_id, role) values (hid, me, 'owner');
  select b.id into first_bed
    from public.homi_house_beds b join public.homi_house_rooms r on r.id = b.room_id
   where b.house_id = hid order by r.position, b.position limit 1;
  update public.homi_house_beds set occupant_user_id = me where id = first_bed;
  return private.homi_house_json(hid, true);
end;
$f$;

-- Joins a house with its code. The person does not take a bed yet.
create or replace function public.join_homi_house(p_code text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  hid uuid;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  select h.id into hid from public.homi_houses h
   where h.join_code = upper(regexp_replace(coalesce(p_code, ''), '\s', '', 'g'));
  if hid is null then
    raise exception 'That code did not match a Homi House. Check the 6 letters and numbers.' using errcode = 'P0002';
  end if;
  if exists (select 1 from public.homi_house_members m where m.user_id = me and m.house_id <> hid) then
    raise exception 'You are already in a Homi House. Leave it first.' using errcode = '23505';
  end if;
  insert into public.homi_house_members (house_id, user_id, role)
  values (hid, me, 'member') on conflict do nothing;
  return private.homi_house_json(hid, true);
end;
$f$;

-- The signed-in person's house, with its code. Null when they have none.
create or replace function public.my_homi_house()
returns jsonb language sql stable security definer set search_path = '' as $f$
  select private.homi_house_json(m.house_id, true)
    from public.homi_house_members m
   where m.user_id = (select auth.uid())
   order by m.joined_at
   limit 1
$f$;

-- One listed house, without its code, for anyone signed in. Members always
-- see their own house.
create or replace function public.homi_house_view(p_house uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if private.is_homi_member(p_house) then
    return private.homi_house_json(p_house, true);
  end if;
  if not exists (select 1 from public.homi_houses h where h.id = p_house and h.is_listed)
     or exists (select 1 from public.homi_houses h
                 where h.id = p_house and public.is_blocked_with(h.owner_user_id)) then
    return null;
  end if;
  return private.homi_house_json(p_house, false);
end;
$f$;

-- Listed houses with at least one open bed in a city, most open beds first.
create or replace function public.list_open_homi_houses(p_city text, p_limit integer default 20)
returns jsonb language sql stable security definer set search_path = '' as $f$
  select coalesce(jsonb_agg(private.homi_house_json(x.id, false) order by x.open desc, x.created_at desc), '[]'::jsonb)
    from (
      select h.id, h.created_at,
             (select count(*) from public.homi_house_beds b
               where b.house_id = h.id and b.occupant_user_id is null) open
        from public.homi_houses h
       where h.is_listed
         and (select auth.uid()) is not null
         and lower(btrim(h.city)) = lower(btrim(coalesce(p_city, '')))
         and not public.is_blocked_with(h.owner_user_id)
         and not exists (select 1 from public.homi_house_members m
                          where m.house_id = h.id and m.user_id = (select auth.uid()))
       order by 3 desc, h.created_at desc
       limit least(greatest(coalesce(p_limit, 20), 1), 50)
    ) x
   where x.open > 0
$f$;

-- Owner: add a bed to a bedroom or hall (up to 6 per room).
create or replace function public.homi_add_bed(p_room uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  hid uuid;
  next_pos int;
begin
  select r.house_id into hid from public.homi_house_rooms r
   where r.id = p_room and r.kind in ('bedroom','hall');
  if hid is null then
    raise exception 'Beds go in a bedroom or the hall.' using errcode = '22023';
  end if;
  perform private.homi_require_owner(hid);
  select coalesce(max(b.position), 0) + 1 into next_pos from public.homi_house_beds b where b.room_id = p_room;
  if next_pos > 6 then
    raise exception 'A room holds up to 6 beds.' using errcode = '22023';
  end if;
  insert into public.homi_house_beds (house_id, room_id, position) values (hid, p_room, next_pos);
  update public.homi_houses set updated_at = now() where id = hid;
  return private.homi_house_json(hid, true);
end;
$f$;

-- Owner: remove an empty bed.
create or replace function public.homi_remove_bed(p_bed uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  hid uuid;
  taken uuid;
begin
  select b.house_id, b.occupant_user_id into hid, taken from public.homi_house_beds b where b.id = p_bed;
  if hid is null then
    raise exception 'That bed is not in a Homi House.' using errcode = 'P0002';
  end if;
  perform private.homi_require_owner(hid);
  if taken is not null then
    raise exception 'Someone sleeps in this bed. They need to move first.' using errcode = '22023';
  end if;
  delete from public.homi_house_beds where id = p_bed;
  update public.homi_houses set updated_at = now() where id = hid;
  return private.homi_house_json(hid, true);
end;
$f$;

-- Member: take a free bed (moves from any other bed in the house).
create or replace function public.homi_take_bed(p_bed uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  hid uuid;
  taken uuid;
begin
  select b.house_id, b.occupant_user_id into hid, taken from public.homi_house_beds b where b.id = p_bed;
  if hid is null then
    raise exception 'That bed is not in a Homi House.' using errcode = 'P0002';
  end if;
  perform private.homi_require_member(hid);
  if taken is not null and taken <> me then
    raise exception 'This bed is taken.' using errcode = '23505';
  end if;
  update public.homi_house_beds set occupant_user_id = null
   where house_id = hid and occupant_user_id = me and id <> p_bed;
  update public.homi_house_beds set occupant_user_id = me where id = p_bed;
  return private.homi_house_json(hid, true);
end;
$f$;

-- Member: leave the bed (stays in the house).
create or replace function public.homi_leave_bed(p_house uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
begin
  perform private.homi_require_member(p_house);
  update public.homi_house_beds set occupant_user_id = null
   where house_id = p_house and occupant_user_id = (select auth.uid());
  return private.homi_house_json(p_house, true);
end;
$f$;

-- Leave the house. The owner leaving deletes the house.
create or replace function public.leave_homi_house(p_house uuid)
returns void language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
begin
  perform private.homi_require_member(p_house);
  if exists (select 1 from public.homi_houses h where h.id = p_house and h.owner_user_id = me) then
    delete from public.homi_houses where id = p_house;
    return;
  end if;
  update public.homi_house_beds set occupant_user_id = null
   where house_id = p_house and occupant_user_id = me;
  delete from public.homi_house_members where house_id = p_house and user_id = me;
end;
$f$;

-- Owner: show or hide the house to people looking for a room.
create or replace function public.homi_set_listed(p_house uuid, p_listed boolean)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
begin
  perform private.homi_require_owner(p_house);
  update public.homi_houses set is_listed = coalesce(p_listed, true), updated_at = now()
   where id = p_house;
  return private.homi_house_json(p_house, true);
end;
$f$;

revoke all on function public.create_homi_house(text, text, text, text, integer) from public, anon;
revoke all on function public.join_homi_house(text) from public, anon;
revoke all on function public.my_homi_house() from public, anon;
revoke all on function public.homi_house_view(uuid) from public, anon;
revoke all on function public.list_open_homi_houses(text, integer) from public, anon;
revoke all on function public.homi_add_bed(uuid) from public, anon;
revoke all on function public.homi_remove_bed(uuid) from public, anon;
revoke all on function public.homi_take_bed(uuid) from public, anon;
revoke all on function public.homi_leave_bed(uuid) from public, anon;
revoke all on function public.leave_homi_house(uuid) from public, anon;
revoke all on function public.homi_set_listed(uuid, boolean) from public, anon;
grant execute on function public.create_homi_house(text, text, text, text, integer) to authenticated;
grant execute on function public.join_homi_house(text) to authenticated;
grant execute on function public.my_homi_house() to authenticated;
grant execute on function public.homi_house_view(uuid) to authenticated;
grant execute on function public.list_open_homi_houses(text, integer) to authenticated;
grant execute on function public.homi_add_bed(uuid) to authenticated;
grant execute on function public.homi_remove_bed(uuid) to authenticated;
grant execute on function public.homi_take_bed(uuid) to authenticated;
grant execute on function public.homi_leave_bed(uuid) to authenticated;
grant execute on function public.leave_homi_house(uuid) to authenticated;
grant execute on function public.homi_set_listed(uuid, boolean) to authenticated;
revoke all on function private.homi_code() from public, anon, authenticated;
revoke all on function private.homi_plan(text) from public, anon, authenticated;
revoke all on function private.homi_require_member(uuid) from public, anon, authenticated;
revoke all on function private.homi_require_owner(uuid) from public, anon, authenticated;

commit;
