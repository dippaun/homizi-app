-- =====================================================================
-- HOMIZI · Homi House invites (Deep, 15 Dec 2026)
-- Migration: 20261215180000_homi_house_invites.sql
--
-- On an open bed, a member searches HOMIZI people by name and sends them
-- an invite for that bed. The invited person sees it on their Home and
-- accepts or declines. Accepting puts them in the house and in that bed
-- (or another open bed if that one was taken meanwhile), and their face
-- shows on the plan. Members see pending invites as "Invited" on the bed.
-- Needs 20261215040000_homi_house.sql. NOT APPLIED. Grok applies this.
-- =====================================================================

begin;

create table if not exists public.homi_house_invites (
  id           uuid primary key default gen_random_uuid(),
  house_id     uuid not null references public.homi_houses (id) on delete cascade,
  bed_id       uuid references public.homi_house_beds (id) on delete set null,
  from_user_id uuid not null references public.users (id) on delete cascade,
  to_user_id   uuid not null references public.users (id) on delete cascade,
  status       text not null default 'pending',
  created_at   timestamptz not null default now(),
  responded_at timestamptz,
  constraint hi_status check (status in ('pending','accepted','declined','cancelled')),
  constraint hi_not_self check (from_user_id <> to_user_id)
);
create unique index if not exists homi_house_invites_one_pending
  on public.homi_house_invites (house_id, to_user_id) where status = 'pending';
create index if not exists homi_house_invites_to_idx
  on public.homi_house_invites (to_user_id) where status = 'pending';
create index if not exists homi_house_invites_house_idx on public.homi_house_invites (house_id);
create index if not exists homi_house_invites_bed_idx on public.homi_house_invites (bed_id);
create index if not exists homi_house_invites_from_idx on public.homi_house_invites (from_user_id);

alter table public.homi_house_invites enable row level security;
drop policy if exists hi_read on public.homi_house_invites;
create policy hi_read on public.homi_house_invites for select to authenticated
  using (to_user_id = (select auth.uid()) or private.is_homi_member(house_id));
grant select on public.homi_house_invites to authenticated;
revoke insert, update, delete on public.homi_house_invites from authenticated, anon;

-- The house JSON now carries pending invites for members.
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
    -- Pending invites, for members only: who was asked and for which bed.
    'invites', case when p_with_code then coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', i.id, 'bed_id', i.bed_id, 'user_id', i.to_user_id,
               'name', coalesce(nullif(btrim(ai.public_name), ''),
                                nullif(btrim(p.display_name), ''), 'Homizi member'),
               'avatar_path', coalesce(ai.avatar_path, p.avatar_path))
             order by i.created_at)
        from public.homi_house_invites i
        left join public.account_identity ai on ai.user_id = i.to_user_id
        left join public.profiles p on p.user_id = i.to_user_id
       where i.house_id = h.id and i.status = 'pending'), '[]'::jsonb)
      else '[]'::jsonb end,
    'members', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'role', m.role) order by m.joined_at)
        from public.homi_house_members m where m.house_id = h.id), '[]'::jsonb)
  )
  from public.homi_houses h
  where h.id = p_house
$f$;
revoke all on function private.homi_house_json(uuid, boolean) from public, anon, authenticated;

-- Search HOMIZI people by name to invite. Name, photo and city only. Leaves
-- out the searcher, blocked people and people already in a house.
create or replace function public.search_homi_people(p_query text, p_limit integer default 20)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  q text := btrim(coalesce(p_query, ''));
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if char_length(q) < 2 then
    return '[]'::jsonb;
  end if;
  q := replace(replace(replace(q, '\', ''), '%', ''), '_', '');
  return coalesce((
    select jsonb_agg(row_to_json(x)::jsonb)
      from (
        select ai.user_id,
               btrim(ai.public_name) as name,
               coalesce(ai.avatar_path, p.avatar_path) as avatar_path,
               private.person_city(ai.user_id) as city
          from public.account_identity ai
          left join public.profiles p on p.user_id = ai.user_id
         where ai.user_id <> me
           and nullif(btrim(ai.public_name), '') is not null
           and ai.public_name ilike '%' || q || '%'
           and not public.is_blocked_with(ai.user_id)
           and not exists (select 1 from public.homi_house_members m where m.user_id = ai.user_id)
         order by (lower(ai.public_name) like lower(q) || '%') desc, ai.public_name
         limit least(greatest(coalesce(p_limit, 20), 1), 30)
      ) x), '[]'::jsonb);
end;
$f$;

-- A member invites someone for an open bed.
create or replace function public.homi_invite(p_bed uuid, p_user uuid)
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
  if taken is not null then
    raise exception 'This bed is taken.' using errcode = '23505';
  end if;
  if p_user is null or p_user = me then
    raise exception 'Pick someone to invite.' using errcode = '22023';
  end if;
  if public.is_blocked_with(p_user) then
    raise exception 'You cannot invite this person.' using errcode = '42501';
  end if;
  if exists (select 1 from public.homi_house_members m where m.user_id = p_user) then
    raise exception 'This person is already in a Homi House.' using errcode = '23505';
  end if;
  if exists (select 1 from public.homi_house_invites i
              where i.bed_id = p_bed and i.status = 'pending') then
    raise exception 'Someone is already invited for this bed.' using errcode = '23505';
  end if;
  insert into public.homi_house_invites (house_id, bed_id, from_user_id, to_user_id)
  values (hid, p_bed, me, p_user)
  on conflict (house_id, to_user_id) where status = 'pending'
  do update set bed_id = excluded.bed_id, from_user_id = excluded.from_user_id, created_at = now();
  return private.homi_house_json(hid, true);
end;
$f$;

-- A member takes back an invite.
create or replace function public.homi_cancel_invite(p_invite uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  hid uuid;
begin
  select i.house_id into hid from public.homi_house_invites i
   where i.id = p_invite and i.status = 'pending';
  if hid is null then
    raise exception 'That invite is no longer open.' using errcode = 'P0002';
  end if;
  perform private.homi_require_member(hid);
  update public.homi_house_invites set status = 'cancelled', responded_at = now() where id = p_invite;
  return private.homi_house_json(hid, true);
end;
$f$;

-- Invites waiting for the signed-in person: the house (no code), the bed's
-- room and who invited them.
create or replace function public.my_homi_invites()
returns jsonb language sql stable security definer set search_path = '' as $f$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', i.id,
           'bed_id', i.bed_id,
           'room', (select r.label from public.homi_house_beds b
                      join public.homi_house_rooms r on r.id = b.room_id where b.id = i.bed_id),
           'from_name', coalesce(nullif(btrim(ai.public_name), ''), 'A Homizi member'),
           'from_avatar_path', ai.avatar_path,
           'house', private.homi_house_json(i.house_id, false))
         order by i.created_at desc), '[]'::jsonb)
    from public.homi_house_invites i
    left join public.account_identity ai on ai.user_id = i.from_user_id
   where i.to_user_id = (select auth.uid()) and i.status = 'pending'
$f$;

-- The invited person accepts (joins and takes the bed) or declines.
create or replace function public.respond_homi_invite(p_invite uuid, p_accept boolean)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  inv record;
  bed uuid;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  select * into inv from public.homi_house_invites i
   where i.id = p_invite and i.to_user_id = me and i.status = 'pending';
  if inv.id is null then
    raise exception 'That invite is no longer open.' using errcode = 'P0002';
  end if;
  if not coalesce(p_accept, false) then
    update public.homi_house_invites set status = 'declined', responded_at = now() where id = inv.id;
    return null;
  end if;
  if exists (select 1 from public.homi_house_members m where m.user_id = me and m.house_id <> inv.house_id) then
    raise exception 'You are already in a Homi House. Leave it first.' using errcode = '23505';
  end if;
  -- The invited bed, or another open bed if it was taken meanwhile.
  select b.id into bed from public.homi_house_beds b
   where b.house_id = inv.house_id and b.occupant_user_id is null
   order by (b.id = inv.bed_id) desc, b.position
   limit 1
   for update;
  if bed is null then
    update public.homi_house_invites set status = 'cancelled', responded_at = now() where id = inv.id;
    raise exception 'Every bed in this house is taken now.' using errcode = '23505';
  end if;
  insert into public.homi_house_members (house_id, user_id, role)
  values (inv.house_id, me, 'member') on conflict do nothing;
  update public.homi_house_beds set occupant_user_id = me where id = bed;
  update public.homi_house_invites set status = 'accepted', responded_at = now() where id = inv.id;
  -- Other invites to this person end.
  update public.homi_house_invites set status = 'cancelled', responded_at = now()
   where to_user_id = me and status = 'pending';
  return private.homi_house_json(inv.house_id, true);
end;
$f$;

revoke all on function public.search_homi_people(text, integer) from public, anon;
revoke all on function public.homi_invite(uuid, uuid) from public, anon;
revoke all on function public.homi_cancel_invite(uuid) from public, anon;
revoke all on function public.my_homi_invites() from public, anon;
revoke all on function public.respond_homi_invite(uuid, boolean) from public, anon;
grant execute on function public.search_homi_people(text, integer) to authenticated;
grant execute on function public.homi_invite(uuid, uuid) to authenticated;
grant execute on function public.homi_cancel_invite(uuid) to authenticated;
grant execute on function public.my_homi_invites() to authenticated;
grant execute on function public.respond_homi_invite(uuid, boolean) to authenticated;

commit;
