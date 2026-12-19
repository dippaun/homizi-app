-- =====================================================================
-- HOMIZI · Launch safety: Homi House checks, visible to hosts, same city
-- Migration: 20261219120000_launch_safety_city.sql
--
-- Deep, 19 Dec 2026: "make these 6 fixes too", "city rule should see of
-- same city". Copies the newest body of every function it changes and
-- changes only what is listed here. Safe to run twice. Nothing is deleted
-- and no existing row is changed.
--
-- A. Homi House (server-enforced)
--   1. Flatmate gender: a person fits a house only when, for every member,
--      the member's flatmate preference (role_tenant_flatmate_wants.gender)
--      accepts the person's gender and the person's preference accepts the
--      member's gender. 'any' or no row accepts everyone; 'women' needs
--      'woman'; 'men' needs 'man'; 'same' needs the same gender, and an
--      undisclosed or missing gender never satisfies women, men or same.
--      Checked in homi_invite, join_homi_house, respond_homi_invite
--      (accept), list_open_homi_houses, homi_house_view (non-members),
--      my_homi_invites and search_homi_people.
--   2. City from the server profile: create_homi_house stores
--      private.person_city(me); p_city is used only when the profile has no
--      city. list_open_homi_houses lists houses in the caller's server city
--      (p_city only when the caller has no city).
--   3. Hidden by default: new houses start with is_listed false and
--      homi_set_listed(null) hides. Existing houses keep their setting.
--   4. Blocks against every housemate: a block either way between a person
--      and any member (or the owner) hides the house, refuses join, invite
--      and accept, hides the invite and leaves the person out of search.
--   5. Invite search finds only people the searcher or a housemate has an
--      active match, a like either way, or a chat with. Suspended or
--      deleted accounts and people without an active tenant role are left
--      out. homi_invite enforces the same rule, so the RPC cannot reach a
--      stranger. Anyone can still join with the house code.
--   6. At most 10 invites per inviter per IST day (any status), error
--      'daily_limit' like the other daily limits.
--   7. The invite alert is sent only when the inviter's house is related
--      to the invited person (point 5) and nobody in the house is blocked
--      with them.
-- B. Visible to hosts: private.seeker_hidden_from_hosts(uid) is true when
--    the person has requirement posts and none is discoverable (the app's
--    "Let verified hosts and brokers contact me" switch), or when
--    role_tenant.visible_to_hosts is false. Hidden seekers are left out of
--    host_live_seekers, seeker_fit_for_host, seekers_for_my_listings and
--    the tenant_brief read model (used only for host-side seeker lists).
-- C. Same city (Deep, 19 Dec): hosts, PG owners and brokers see only
--    seekers whose city matches the city of one of their published homes;
--    with no published home, their own server city. This reverses the
--    13 Dec "everyone listed" rule (20261213190000) for host-side lists
--    only. People and flatmate lists (list_roommate_seekers, flatmate_fit)
--    keep their own rules and are not changed here. seekers_for_my_listings
--    matches published homes only (no drafts) in the brief's own city.
--
-- Needs 20261218180000_homi_invite_accepted_alert.sql and
-- 20261218120000_seekers_for_my_listings_user_id.sql.
-- NOT APPLIED. Grok applies this. Test: supabase/tests/S54_launch_safety_city.sql.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Shared helpers
-- ---------------------------------------------------------------------

-- A city's comparable key: first part before a comma, trimmed, lower case.
create or replace function private.city_key(p_city text)
returns text
language sql
immutable
set search_path = ''
as $f$
  select nullif(lower(btrim(split_part(btrim(coalesce(p_city, '')), ',', 1))), '')
$f$;
revoke all on function private.city_key(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- A1. Flatmate gender fit
-- ---------------------------------------------------------------------

-- Does a person with preference p_pref and gender p_self accept p_other?
create or replace function private.homi_gender_accepts(p_pref text, p_self text, p_other text)
returns boolean
language sql
immutable
set search_path = ''
as $f$
  select case coalesce(nullif(btrim(p_pref), ''), 'any')
    when 'any'   then true
    when 'women' then coalesce(p_other = 'woman', false)
    when 'men'   then coalesce(p_other = 'man', false)
    when 'same'  then coalesce(p_self <> 'undisclosed' and p_other = p_self, false)
    else true
  end
$f$;
revoke all on function private.homi_gender_accepts(text, text, text) from public, anon, authenticated;

-- Both people accept each other's gender.
create or replace function private.homi_gender_pair_ok(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select private.homi_gender_accepts(
           (select w.gender from public.role_tenant_flatmate_wants w where w.user_id = p_a),
           (select ai.gender from public.account_identity ai where ai.user_id = p_a),
           (select ai.gender from public.account_identity ai where ai.user_id = p_b))
     and private.homi_gender_accepts(
           (select w.gender from public.role_tenant_flatmate_wants w where w.user_id = p_b),
           (select ai.gender from public.account_identity ai where ai.user_id = p_b),
           (select ai.gender from public.account_identity ai where ai.user_id = p_a))
$f$;
revoke all on function private.homi_gender_pair_ok(uuid, uuid) from public, anon, authenticated;

-- A person fits a house when every other member and they accept each other.
create or replace function private.homi_gender_fits(p_house uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select not exists (
    select 1 from public.homi_house_members m
     where m.house_id = p_house
       and m.user_id <> p_user
       and not private.homi_gender_pair_ok(m.user_id, p_user))
$f$;
revoke all on function private.homi_gender_fits(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- A4. A block either way with any member or the owner
-- ---------------------------------------------------------------------
create or replace function private.homi_blocked_with_house(p_house uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  with people as (
    select m.user_id from public.homi_house_members m where m.house_id = p_house
    union
    select h.owner_user_id from public.homi_houses h where h.id = p_house
  )
  select exists (
    select 1
      from public.blocks b
      join people x
        on (b.blocker_id = p_user and b.blocked_user_id = x.user_id)
        or (b.blocked_user_id = p_user and b.blocker_id = x.user_id))
$f$;
revoke all on function private.homi_blocked_with_house(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- A5. Who counts as known: an active match, a like either way, or a chat
-- ---------------------------------------------------------------------
create or replace function private.homi_related(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select p_a is not null and p_b is not null and p_a <> p_b and (
    exists (
      select 1 from public.matches mt
       where mt.participant_a = least(p_a, p_b)
         and mt.participant_b = greatest(p_a, p_b)
         and mt.status = 'active')
    or public._has_like_toward_user(p_a, p_b)
    or public._has_like_toward_user(p_b, p_a)
    or exists (
      select 1
        from public.conversation_members c1
        join public.conversation_members c2 on c2.conversation_id = c1.conversation_id
       where c1.user_id = p_a and c2.user_id = p_b))
$f$;
revoke all on function private.homi_related(uuid, uuid) from public, anon, authenticated;

-- The searcher, or anyone in the searcher's house, knows the person.
create or replace function private.homi_related_to_house(p_house uuid, p_searcher uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select private.homi_related(p_searcher, p_user)
      or (p_house is not null and exists (
            select 1 from public.homi_house_members m
             where m.house_id = p_house
               and m.user_id <> p_user
               and m.user_id is distinct from p_searcher
               and private.homi_related(m.user_id, p_user)))
$f$;
revoke all on function private.homi_related_to_house(uuid, uuid, uuid) from public, anon, authenticated;

-- An account that can be offered: active, with an active tenant role.
create or replace function private.homi_person_open(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select exists (select 1 from public.users u where u.id = p_user and u.status = 'active')
     and exists (select 1 from public.account_roles ar
                  where ar.user_id = p_user and ar.role = 'tenant' and ar.status = 'active')
$f$;
revoke all on function private.homi_person_open(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- A3. Hidden by default (new houses only)
-- ---------------------------------------------------------------------
alter table public.homi_houses alter column is_listed set default false;

-- ---------------------------------------------------------------------
-- Homi House RPCs (bodies copied from 20261215040000 / 20261215180000)
-- ---------------------------------------------------------------------

-- A2 + A3: the city comes from the server profile; the house starts hidden.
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
  v_city text;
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
  -- The profile's city decides. p_city is kept for older apps and used only
  -- when the profile has no city.
  v_city := btrim(left(coalesce(nullif(btrim(private.person_city(me)), ''),
                                nullif(btrim(coalesce(p_city, '')), ''), ''), 60));
  if char_length(v_city) < 2 then
    raise exception 'Add your city to your profile first.' using errcode = '22023';
  end if;
  insert into public.homi_houses (owner_user_id, name, layout, city, locality, rent_per_bed_inr, join_code, is_listed)
  values (me, btrim(p_name), p_layout, v_city, nullif(btrim(coalesce(p_locality, '')), ''),
          p_rent_per_bed_inr, private.homi_code(), false)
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

-- A1 + A4: the code still works for anyone, but not across a block or a
-- flatmate preference.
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
  if not private.is_homi_member(hid) then
    if private.homi_blocked_with_house(hid, me) then
      raise exception 'You cannot join this Homi House.' using errcode = '42501';
    end if;
    if not private.homi_gender_fits(hid, me) then
      raise exception 'This Homi House is looking for different flatmates, so you cannot join it.' using errcode = '42501';
    end if;
  end if;
  insert into public.homi_house_members (house_id, user_id, role)
  values (hid, me, 'member') on conflict do nothing;
  return private.homi_house_json(hid, true);
end;
$f$;

-- A1 + A4: a non-member sees a listed house only when nobody in it is
-- blocked with them and the flatmate preferences fit.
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
                 where h.id = p_house and public.is_blocked_with(h.owner_user_id))
     or private.homi_blocked_with_house(p_house, me)
     or not private.homi_gender_fits(p_house, me) then
    return null;
  end if;
  return private.homi_house_json(p_house, false);
end;
$f$;

-- A1 + A2 + A4: listed houses with an open bed in the caller's server city
-- (p_city only when the caller has no city), most open beds first.
create or replace function public.list_open_homi_houses(p_city text, p_limit integer default 20)
returns jsonb language sql stable security definer set search_path = '' as $f$
  with viewer as (
    select (select auth.uid()) as uid,
           coalesce(private.city_key(private.person_city((select auth.uid()))),
                    private.city_key(p_city)) as city
  )
  select coalesce(jsonb_agg(private.homi_house_json(x.id, false) order by x.open desc, x.created_at desc), '[]'::jsonb)
    from (
      select h.id, h.created_at,
             (select count(*) from public.homi_house_beds b
               where b.house_id = h.id and b.occupant_user_id is null) open
        from public.homi_houses h
       cross join viewer v
       where h.is_listed
         and v.uid is not null
         and v.city is not null
         and private.city_key(h.city) = v.city
         and not public.is_blocked_with(h.owner_user_id)
         and not private.homi_blocked_with_house(h.id, v.uid)
         and private.homi_gender_fits(h.id, v.uid)
         and not exists (select 1 from public.homi_house_members m
                          where m.house_id = h.id and m.user_id = v.uid)
       order by 3 desc, h.created_at desc
       limit least(greatest(coalesce(p_limit, 20), 1), 50)
    ) x
   where x.open > 0
$f$;

-- A3: a missing value hides the house.
create or replace function public.homi_set_listed(p_house uuid, p_listed boolean)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
begin
  perform private.homi_require_owner(p_house);
  update public.homi_houses set is_listed = coalesce(p_listed, false), updated_at = now()
   where id = p_house;
  return private.homi_house_json(p_house, true);
end;
$f$;

-- A1 + A4 + A5: only people the searcher or a housemate knows, active
-- tenants, nobody blocked with anyone in the house, and only people the
-- house's flatmate preferences fit.
create or replace function public.search_homi_people(p_query text, p_limit integer default 20)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  q text := btrim(coalesce(p_query, ''));
  my_house uuid;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if char_length(q) < 2 then
    return '[]'::jsonb;
  end if;
  q := replace(replace(replace(q, '\', ''), '%', ''), '_', '');
  select m.house_id into my_house
    from public.homi_house_members m
   where m.user_id = me
   order by m.joined_at
   limit 1;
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
           and private.homi_person_open(ai.user_id)
           and (my_house is null or not private.homi_blocked_with_house(my_house, ai.user_id))
           and (my_house is null or private.homi_gender_fits(my_house, ai.user_id))
           and private.homi_related_to_house(my_house, me, ai.user_id)
         order by (lower(ai.public_name) like lower(q) || '%') desc, ai.public_name
         limit least(greatest(coalesce(p_limit, 20), 1), 30)
      ) x), '[]'::jsonb);
end;
$f$;

-- A1 + A4 + A5 + A6: the same rules as the search, and at most 10 invites
-- a day per inviter.
create or replace function public.homi_invite(p_bed uuid, p_user uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  hid uuid;
  taken uuid;
  v_count integer;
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
  if public.is_blocked_with(p_user) or private.homi_blocked_with_house(hid, p_user) then
    raise exception 'You cannot invite this person.' using errcode = '42501';
  end if;
  if not private.homi_person_open(p_user) then
    raise exception 'You cannot invite this person.' using errcode = '42501';
  end if;
  if not private.homi_related_to_house(hid, me, p_user) then
    raise exception 'You can invite people you or a flatmate matched, liked or chatted with. Anyone else can join with the house code.'
      using errcode = '42501';
  end if;
  if not private.homi_gender_fits(hid, p_user) then
    raise exception 'This person does not fit the flatmate preferences of this house.' using errcode = '42501';
  end if;
  if exists (select 1 from public.homi_house_members m where m.user_id = p_user) then
    raise exception 'This person is already in a Homi House.' using errcode = '23505';
  end if;
  if exists (select 1 from public.homi_house_invites i
              where i.bed_id = p_bed and i.status = 'pending') then
    raise exception 'Someone is already invited for this bed.' using errcode = '23505';
  end if;
  -- A6. Moving a pending invite to another bed adds no row, so it is not
  -- counted; every new invite today is, whatever happened to it after.
  if not exists (select 1 from public.homi_house_invites i
                  where i.house_id = hid and i.to_user_id = p_user and i.status = 'pending') then
    select count(*) into v_count
      from public.homi_house_invites i
     where i.from_user_id = me
       and i.created_at >= private.ist_day_start();
    if v_count >= 10 then
      raise exception 'daily_limit'
        using errcode = 'P0001',
              detail = 'homi_invites',
              hint = 'You have sent 10 house invites today. You can send more tomorrow.';
    end if;
  end if;
  insert into public.homi_house_invites (house_id, bed_id, from_user_id, to_user_id)
  values (hid, p_bed, me, p_user)
  on conflict (house_id, to_user_id) where status = 'pending'
  do update set bed_id = excluded.bed_id, from_user_id = excluded.from_user_id, created_at = now();
  return private.homi_house_json(hid, true);
end;
$f$;

-- A1 + A4: an invite from a house the person is blocked with, or whose
-- flatmate preferences no longer fit, is not shown.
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
     and not private.homi_blocked_with_house(i.house_id, (select auth.uid()))
     and private.homi_gender_fits(i.house_id, (select auth.uid()))
$f$;

-- A1 + A4: accepting checks blocks and flatmate preferences again.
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
  if private.homi_blocked_with_house(inv.house_id, me) then
    raise exception 'You cannot join this Homi House.' using errcode = '42501';
  end if;
  if not private.homi_gender_fits(inv.house_id, me) then
    raise exception 'This Homi House is looking for different flatmates, so you cannot join it.' using errcode = '42501';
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

-- A7: the alert goes only to someone the house knows and nobody in it is
-- blocked with (copied from 20261216030000_homi_invite_alerts.sql).
create or replace function private.notify_on_homi_invite()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status <> 'pending' then
    return new;
  end if;
  if not private.homi_related_to_house(new.house_id, new.from_user_id, new.to_user_id)
     or private.homi_blocked_with_house(new.house_id, new.to_user_id) then
    return new;
  end if;
  perform public.enqueue_notification(
    new.to_user_id, 'homi_invite',
    jsonb_build_object('invite_id', new.id));
  return new;
end;
$$;

revoke all on function private.notify_on_homi_invite() from public, anon, authenticated;

revoke all on function public.create_homi_house(text, text, text, text, integer) from public, anon;
revoke all on function public.join_homi_house(text) from public, anon;
revoke all on function public.homi_house_view(uuid) from public, anon;
revoke all on function public.list_open_homi_houses(text, integer) from public, anon;
revoke all on function public.homi_set_listed(uuid, boolean) from public, anon;
revoke all on function public.search_homi_people(text, integer) from public, anon;
revoke all on function public.homi_invite(uuid, uuid) from public, anon;
revoke all on function public.my_homi_invites() from public, anon;
revoke all on function public.respond_homi_invite(uuid, boolean) from public, anon;
grant execute on function public.create_homi_house(text, text, text, text, integer) to authenticated;
grant execute on function public.join_homi_house(text) to authenticated;
grant execute on function public.homi_house_view(uuid) to authenticated;
grant execute on function public.list_open_homi_houses(text, integer) to authenticated;
grant execute on function public.homi_set_listed(uuid, boolean) to authenticated;
grant execute on function public.search_homi_people(text, integer) to authenticated;
grant execute on function public.homi_invite(uuid, uuid) to authenticated;
grant execute on function public.my_homi_invites() to authenticated;
grant execute on function public.respond_homi_invite(uuid, boolean) to authenticated;

-- ---------------------------------------------------------------------
-- B. Hidden from hosts
-- ---------------------------------------------------------------------
create or replace function private.seeker_hidden_from_hosts(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $f$
  select (exists (select 1 from public.listing_requirements r where r.user_id = p_user)
          and not exists (select 1 from public.listing_requirements r
                           where r.user_id = p_user and r.discoverable))
      or exists (select 1 from public.role_tenant t
                  where t.user_id = p_user and t.visible_to_hosts is false)
$f$;
revoke all on function private.seeker_hidden_from_hosts(uuid) from public, anon, authenticated;

-- tenant_brief is read only by host-side seeker lists (host_live_seekers,
-- seeker_fit_for_host and two app screens for hosts), so hidden seekers
-- leave it too. Same columns as 20261128165931_central_registration.sql.
create or replace view private.tenant_brief_src as
select m.user_id, m.public_name, m.avatar_path, m.id_verified, m.occupation_type,
       m.office_area,
       t.looking_for, t.search_city as city, t.preferred_localities as localities,
       t.bhk_preference, t.furnishing_preference,
       t.budget_min_inr, t.budget_max_inr, t.max_deposit_months,
       t.move_in_date, t.move_in_flexibility, t.stay_duration,
       t.household_type, t.occupants_count, t.pets, t.vehicle,
       m.lifestyle -> 'food' as food
  from private.member_profile_src m
  join public.role_tenant t on t.user_id = m.user_id
  join public.account_roles r on r.user_id = m.user_id and r.role = 'tenant' and r.status = 'active'
 where not private.seeker_hidden_from_hosts(m.user_id);

revoke all on private.tenant_brief_src from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- C. Same city for host-side lists
-- ---------------------------------------------------------------------

-- The cities a host sees seekers in: the cities of their published homes,
-- else their own server city. Empty when neither is known.
create or replace function private.host_seeker_cities(p_host uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $f$
  select coalesce(
    (select array_agg(distinct private.city_key(p.city))
       from public.properties p
      where p.host_user_id = p_host
        and p.status = 'published'
        and private.city_key(p.city) is not null),
    case when private.city_key(private.person_city(p_host)) is not null
         then array[private.city_key(private.person_city(p_host))] end,
    '{}'::text[])
$f$;
revoke all on function private.host_seeker_cities(uuid) from public, anon, authenticated;

-- A seeker's city: where they search, else their profile city.
create or replace function private.seeker_city_key(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $f$
  select private.city_key(coalesce(
    (select nullif(btrim(t.search_city), '') from public.role_tenant t where t.user_id = p_user),
    private.person_city(p_user)))
$f$;
revoke all on function private.seeker_city_key(uuid) from public, anon, authenticated;

-- Copied from 20261213190000_everyone_listed_with_score.sql. Now: only the
-- host's cities (C), never a hidden seeker (B), never a blocked pair or a
-- suspended or deleted account.
CREATE OR REPLACE FUNCTION public.host_live_seekers()
 RETURNS TABLE(user_id uuid, display_name text, occupation text, avatar_path text, city text, localities text[], budget_min_inr integer, budget_max_inr integer, property_types text[], room_type text[], move_in_date date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with host as (
    select auth.uid() as uid, private.host_seeker_cities(auth.uid()) as cities
  )
  select b.user_id,
         b.public_name,
         b.occupation_type,
         b.avatar_path,
         coalesce(b.city, ''),
         coalesce(b.localities, '{}'::text[]),
         b.budget_min_inr,
         b.budget_max_inr,
         coalesce(b.looking_for, '{}'::text[]),
         '{}'::text[],
         b.move_in_date
  from public.tenant_brief b
  cross join host h
  where h.uid is not null
    and b.user_id <> h.uid
    and private.seeker_city_key(b.user_id) = any (h.cities)
    and not private.seeker_hidden_from_hosts(b.user_id)
    and not exists (
      select 1 from public.blocks k
       where (k.blocker_id = h.uid and k.blocked_user_id = b.user_id)
          or (k.blocker_id = b.user_id and k.blocked_user_id = h.uid))
    and not exists (
      select 1 from public.users u
       where u.id = b.user_id and u.status <> 'active')
  order by b.public_name;
$function$;

-- Copied from 20261213190000_everyone_listed_with_score.sql. A seeker in a
-- city where the host has no published home gets no row (it was 0%).
CREATE OR REPLACE FUNCTION public.seeker_fit_for_host(p_user_ids uuid[])
 RETURNS TABLE(user_id uuid, score integer, band text, estimated boolean, misses_must boolean, listing_id uuid, listing_title text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  host uuid := auth.uid();
  s    uuid;
  best record;
  v_cities text[];
begin
  if host is null then
    return;
  end if;
  v_cities := private.host_seeker_cities(host);
  -- Only seekers the host can already see in host_live_seekers.
  for s in
    select distinct b.user_id
      from public.tenant_brief b
     where b.user_id = any(p_user_ids)
       and b.user_id <> host
       and not private.seeker_hidden_from_hosts(b.user_id)
       and private.seeker_city_key(b.user_id) = any (v_cities)
       and not exists (
         select 1 from public.blocks k
          where (k.blocker_id = host and k.blocked_user_id = b.user_id)
             or (k.blocker_id = b.user_id and k.blocked_user_id = host))
  loop
    select f.listing_id, f.score, f.band, f.estimated, f.misses_must, p.title
      into best
      from public.properties p
      cross join lateral private.flat_fit_as(s, array[p.id]) f
     where p.host_user_id = host
       and p.status = 'published'
       and private.city_key(p.city) = private.seeker_city_key(s)
     order by f.score desc nulls last, p.id
     limit 1;
    if found then
      user_id := s;
      score := best.score;
      band := best.band;
      estimated := best.estimated;
      misses_must := best.misses_must;
      listing_id := best.listing_id;
      listing_title := best.title;
      return next;
    end if;
  end loop;
end;
$function$;

revoke all on function public.host_live_seekers() from public, anon;
grant execute on function public.host_live_seekers() to authenticated;
revoke all on function public.seeker_fit_for_host(uuid[]) from public, anon;
grant execute on function public.seeker_fit_for_host(uuid[]) to authenticated;

-- Copied from 20261218120000_seekers_for_my_listings_user_id.sql. Same
-- columns. Now security definer (it calls private helpers), so the checks
-- the table policies used to make are written out: a published, opted-in
-- brief, not the caller's own, no block either way. New: published homes
-- only (no drafts), the brief's city must be the home's city, and hidden
-- seekers are left out.
create or replace function public.seekers_for_my_listings()
returns table (
  requirement_id uuid,
  listing_id uuid,
  display_name text,
  city text,
  localities text[],
  budget_min_inr integer,
  budget_max_inr integer,
  room_type text,
  seeker_kind text,
  about_me text,
  profession text,
  match_percent integer,
  seeker_user_id uuid
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select distinct on (r.id)
    r.id,
    p.id,
    pr.display_name,
    r.city,
    r.localities,
    r.budget_min_inr,
    r.budget_max_inr,
    array_to_string(coalesce(r.room_type, '{}'::text[]), ', '),
    r.seeker_kind,
    r.about_me,
    array_to_string(coalesce(r.profession, '{}'::text[]), ', '),
    scored.match_percent,
    r.user_id
  from public.properties as p
  join public.listing_requirements as r
    on r.status = 'published'
   and r.discoverable
   and r.user_id <> (select auth.uid())
   and private.city_key(r.city) = private.city_key(p.city)
  left join public.profiles as pr
    on pr.user_id = r.user_id
  cross join lateral (
    select public.requirement_listing_match(p.id, r.id) as match_percent
  ) as scored
  where (select auth.uid()) is not null
    and p.host_user_id = (select auth.uid())
    and p.status = 'published'
    and not private.seeker_hidden_from_hosts(r.user_id)
    and not exists (
      select 1 from public.blocks k
       where (k.blocker_id = (select auth.uid()) and k.blocked_user_id = r.user_id)
          or (k.blocker_id = r.user_id and k.blocked_user_id = (select auth.uid())))
  order by r.id, scored.match_percent desc, p.id;
$fn$;

comment on function public.seekers_for_my_listings() is
  'Opted-in published briefs in the same city as the caller''s published listings, with the seeker''s user id for a chat. No phone or email.';

revoke all on function public.seekers_for_my_listings() from public, anon;
grant execute on function public.seekers_for_my_listings() to authenticated;

commit;
