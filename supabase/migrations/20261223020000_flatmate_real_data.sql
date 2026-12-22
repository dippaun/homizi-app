-- =====================================================================
-- HOMIZI · Flatmate screens show real, consistent data
-- Migration: 20261223020000_flatmate_real_data.sql
--
-- 1. public.list_roommate_seekers: the "score" on each person is now the
--    flatmate_fit score, the same number the deck card, the profile, the
--    chats and the matches show. It was the older
--    _roommate_compatibility_detail score, so the list order and the
--    Mutual interest line could disagree with the card. A person
--    flatmate_fit does not score (not opted in as a flatmate) has no
--    score (null), never a stand-in. Each row also says whether the
--    signed-in person already passed on them ("passed_by_me"), so the
--    deck never shows a passed person again. Same city, never yourself,
--    never a blocked pair and the opt-in rules are unchanged (including
--    the 19 Dec same-city rule, written out here in full).
-- 2. public.flatmate_habit_compare(p_user): for each habit both people
--    answered, whether the answers are the same, and the signed-in
--    person's own answer. Powers "Same as you" / "You: x" under each habit
--    on a flatmate's profile. Nothing of the other person's is returned
--    that their profile does not already show.
-- 3. public.profile_prompt_catalog: the profile prompt questions live in a
--    table. The key what_i_do_differently is the sign-up prompt
--    "House rule I live by", so that is its label now (it showed
--    "What I do differently").
-- 4. Homi House: rent due day, a reminder switch and house rules
--    (HouseEdit), saved by the house's maker through
--    public.homi_set_house_details, and returned in the house JSON.
-- 5. Homi House chat: public.homi_house_messages, members only.
--    public.homi_send_house_message and public.homi_house_chat.
--
-- Nothing is deleted. NOT APPLIED. Grok applies
-- docs/staging_apply_flatmate_1223.sql. Test: supabase/tests/S62_flatmate.sql
-- =====================================================================

begin;

-- ── 1. Flatmate list: one score per pair ─────────────────────────────

CREATE OR REPLACE FUNCTION public.list_roommate_seekers(p_locality text DEFAULT NULL::text, p_budget_min integer DEFAULT NULL::integer, p_budget_max integer DEFAULT NULL::integer, p_gender text DEFAULT NULL::text, p_move_in_window text DEFAULT NULL::text, p_today date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object(
    'user_id', c.user_id,
    'display_name', c.public_name,
    'age', c.age,
    'profession', c.occupation_type,
    'photo_url', c.avatar_path,
    'city', c.city,
    'localities', c.localities,
    'budget_min_inr', c.budget_min_inr,
    'budget_max_inr', c.budget_max_inr,
    'move_in_date', c.move_in_date,
    'gender', c.gender,
    'about', c.about,
    'bio', c.about,
    -- flatmate_fit: the one score per pair, the same on every screen.
    'score', fit.score,
    'passed_by_me', exists (
      select 1
      from public.interests i
      where i.actor_user_id = auth.uid()
        and i.target_type = 'user'
        and i.target_id = c.user_id
        and i.action = 'pass'
    ),
    'seeking_role', (
      select nullif(btrim(rt.roommate_seeking_role), '')
        from public.role_tenant rt
       where rt.user_id = c.user_id
    ),
    'verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = c.user_id
        and ic.status = 'verified'
    ),
    'aadhaar_verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = c.user_id
        and ic.status = 'verified'
        and ic.method in ('aadhaar_otp', 'digilocker')
    ),
    'face_verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = c.user_id
        and ic.liveness_passed is true
    ),
    'likes_you', exists (
      select 1
      from public.interests i
      where i.actor_user_id = c.user_id
        and i.target_type = 'user'
        and i.target_id = auth.uid()
        and i.action = 'like'
    )
  ) order by coalesce(fit.score, -1) desc, c.public_name), '[]'::jsonb)
  from (
    select card.user_id, card.public_name, card.age, card.occupation_type,
           card.avatar_path, card.city, card.localities, card.budget_min_inr,
           card.budget_max_inr, card.move_in_date, card.gender, card.about
    from public.roommate_card card
    union all
    select rp.user_id, pr.display_name, rp.age, pr.occupation, pr.avatar_path,
           rp.city, rp.localities, rp.budget_min_inr, rp.budget_max_inr,
           rp.move_in_date, rp.gender, pr.public_bio
    from public.roommate_profiles rp
    left join public.profiles pr on pr.user_id = rp.user_id
    where rp.discoverable is true
      and rp.open_to_flatmates is true
      and not exists (
        select 1 from public.roommate_card existing
        where existing.user_id = rp.user_id
      )
  ) c
  cross join lateral (
    select nullif(btrim(coalesce(
      nullif(btrim((select rt.search_city from public.role_tenant rt where rt.user_id = auth.uid())), ''),
      nullif(btrim((select ai.current_city from public.account_identity ai where ai.user_id = auth.uid())), ''),
      nullif(btrim((select pd.city from public.profile_details pd where pd.user_id = auth.uid())), ''),
      nullif(btrim((select tp.city from public.tenant_preferences tp where tp.user_id = auth.uid())), ''),
      nullif(btrim((select rp.city from public.roommate_profiles rp where rp.user_id = auth.uid())), '')
    )), '') as city
  ) viewer
  cross join lateral (
    select (select f.score from public.flatmate_fit(array[c.user_id]) f limit 1) as score
  ) fit
  where auth.uid() is not null
    and c.user_id <> auth.uid()
    -- Deep, 19 Dec 2026: flatmates see only people in their own city.
    and (viewer.city is null
         or private.city_key(c.city) = private.city_key(viewer.city))
    and (
      p_gender is null
      or btrim(p_gender) = ''
      or lower(btrim(p_gender)) = 'any'
      or lower(btrim(coalesce(c.gender, ''))) = lower(btrim(p_gender))
    )
    and not exists (
      select 1
      from public.blocks b
      where (b.blocker_id = auth.uid() and b.blocked_user_id = c.user_id)
         or (b.blocker_id = c.user_id and b.blocked_user_id = auth.uid())
    )
    and not exists (
      select 1
      from public.users u
      where u.id = c.user_id
        and u.status is not null
        and u.status <> 'active'
    )
    and not exists (
      select 1
      from public.roommate_profiles rp
      where rp.user_id = c.user_id
        and (
          rp.discoverable is not true
          or rp.open_to_flatmates is not true
        )
    );
$function$;

revoke all on function public.list_roommate_seekers(text, integer, integer, text, text, date) from public, anon;
grant execute on function public.list_roommate_seekers(text, integer, integer, text, text, date) to authenticated;

-- ── 2. Same as you, per habit ────────────────────────────────────────

-- Habit answers both people gave: { "<key>": { "same": bool, "mine": text } }.
-- Keys match the profile's lifestyle keys (food, smoking, drinking, sleep,
-- social, wfh, cooking, cleanliness). An unanswered or "undisclosed" habit
-- on either side is left out. Never for yourself or a blocked pair.
create or replace function public.flatmate_habit_compare(p_user uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $f$
declare
  me uuid := (select auth.uid());
  a public.role_tenant_lifestyle;
  b public.role_tenant_lifestyle;
  res jsonb := '{}'::jsonb;
  pair record;
begin
  if me is null or p_user is null or p_user = me then
    return '{}'::jsonb;
  end if;
  if exists (
    select 1 from public.blocks bl
     where (bl.blocker_id = me and bl.blocked_user_id = p_user)
        or (bl.blocker_id = p_user and bl.blocked_user_id = me)
  ) then
    return '{}'::jsonb;
  end if;
  select * into a from public.role_tenant_lifestyle where user_id = me;
  select * into b from public.role_tenant_lifestyle where user_id = p_user;
  if a.user_id is null or b.user_id is null then
    return '{}'::jsonb;
  end if;
  for pair in
    select v.k, v.mine, v.theirs from (values
      ('food', a.food, b.food),
      ('smoking', a.smoking, b.smoking),
      ('drinking', a.drinking, b.drinking),
      ('sleep', a.sleep_schedule, b.sleep_schedule),
      ('social', a.social_style, b.social_style),
      ('wfh', a.work_from_home, b.work_from_home),
      ('cooking', a.cooking, b.cooking),
      ('cleanliness', a.cleanliness::text, b.cleanliness::text)
    ) v(k, mine, theirs)
  loop
    continue when nullif(btrim(coalesce(pair.mine, '')), '') is null
               or nullif(btrim(coalesce(pair.theirs, '')), '') is null
               or lower(pair.mine) = 'undisclosed'
               or lower(pair.theirs) = 'undisclosed';
    res := res || jsonb_build_object(pair.k, jsonb_build_object(
      'same', lower(btrim(pair.mine)) = lower(btrim(pair.theirs)),
      'mine', btrim(pair.mine)));
  end loop;
  return res;
end;
$f$;

revoke all on function public.flatmate_habit_compare(uuid) from public, anon;
grant execute on function public.flatmate_habit_compare(uuid) to authenticated;

-- ── 3. Profile prompt catalogue ──────────────────────────────────────

create table if not exists public.profile_prompt_catalog (
  prompt_key text primary key,
  question   text not null,
  sort_order smallint not null default 0,
  updated_at timestamptz not null default now(),
  constraint ppc_key check (prompt_key ~ '^[a-z_]{2,60}$'),
  constraint ppc_question check (char_length(btrim(question)) between 2 and 80)
);

alter table public.profile_prompt_catalog enable row level security;
drop policy if exists profile_prompt_catalog_read on public.profile_prompt_catalog;
create policy profile_prompt_catalog_read on public.profile_prompt_catalog
  for select to authenticated using (true);
grant select on public.profile_prompt_catalog to authenticated;
revoke insert, update, delete on public.profile_prompt_catalog from authenticated, anon;

drop trigger if exists profile_prompt_catalog_updated_at on public.profile_prompt_catalog;
create trigger profile_prompt_catalog_updated_at
  before update on public.profile_prompt_catalog
  for each row execute function public.set_updated_at();

-- The keys stay as stored answers use them. The labels are what sign-up
-- asks ("House rule I live by" is stored as what_i_do_differently).
insert into public.profile_prompt_catalog (prompt_key, question, sort_order) values
  ('sunday_at_home', 'A perfect Sunday at home looks like', 1),
  ('the_flatmate_i_am', 'The flatmate I am', 2),
  ('what_i_do_differently', 'House rule I live by', 3)
on conflict (prompt_key) do update
  set question = excluded.question,
      sort_order = excluded.sort_order;

create or replace function private.profile_prompt_question(p_key text)
returns text
language sql
stable
security definer
set search_path = ''
as $f$
  select c.question from public.profile_prompt_catalog c where c.prompt_key = p_key
$f$;

revoke all on function private.profile_prompt_question(text) from public, anon, authenticated;

-- ── 4. Homi House rent day and house rules ───────────────────────────

alter table public.homi_houses
  add column if not exists rent_due_day smallint,
  add column if not exists rent_remind boolean not null default false,
  add column if not exists house_rules text[] not null default '{}';

alter table public.homi_houses drop constraint if exists hh_rent_due_day;
alter table public.homi_houses add constraint hh_rent_due_day
  check (rent_due_day is null or rent_due_day between 1 and 28);
alter table public.homi_houses drop constraint if exists hh_house_rules;
alter table public.homi_houses add constraint hh_house_rules
  check (cardinality(house_rules) <= 12);

-- The house JSON (20261215180000) plus rent day, reminder and rules.
create or replace function private.homi_house_json(p_house uuid, p_with_code boolean)
returns jsonb language sql stable security definer set search_path = '' as $f$
  select jsonb_build_object(
    'id', h.id,
    'name', h.name,
    'layout', h.layout,
    'city', h.city,
    'locality', h.locality,
    'rent_per_bed_inr', h.rent_per_bed_inr,
    'rent_due_day', h.rent_due_day,
    'rent_remind', h.rent_remind,
    'house_rules', to_jsonb(coalesce(h.house_rules, '{}'::text[])),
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

-- The maker sets the rent day (1 to 28, or null), the reminder and up to
-- 12 house rules of 2 to 60 characters. Blank and repeated rules are
-- dropped. Returns the house.
create or replace function public.homi_set_house_details(
  p_house uuid, p_rent_due_day integer, p_rent_remind boolean, p_rules text[])
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  rules text[];
begin
  perform private.homi_require_owner(p_house);
  if p_rent_due_day is not null and (p_rent_due_day < 1 or p_rent_due_day > 28) then
    raise exception 'Pick a rent day from 1 to 28.' using errcode = '22023';
  end if;
  select coalesce(array_agg(r order by first_at), '{}') into rules
    from (select btrim(x) as r, min(ord) as first_at
            from unnest(coalesce(p_rules, '{}'::text[])) with ordinality u(x, ord)
           where char_length(btrim(coalesce(x, ''))) > 0
           group by btrim(x)) d;
  if cardinality(rules) > 12 then
    raise exception 'Up to 12 house rules.' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(rules) r where char_length(r) < 2 or char_length(r) > 60) then
    raise exception 'Each house rule is 2 to 60 characters.' using errcode = '22023';
  end if;
  update public.homi_houses
     set rent_due_day = p_rent_due_day::smallint,
         rent_remind = coalesce(p_rent_remind, false) and p_rent_due_day is not null,
         house_rules = rules,
         updated_at = now()
   where id = p_house;
  return private.homi_house_json(p_house, true);
end;
$f$;

revoke all on function public.homi_set_house_details(uuid, integer, boolean, text[]) from public, anon;
grant execute on function public.homi_set_house_details(uuid, integer, boolean, text[]) to authenticated;

-- ── 5. Homi House chat ───────────────────────────────────────────────

create table if not exists public.homi_house_messages (
  id             uuid primary key default gen_random_uuid(),
  house_id       uuid not null references public.homi_houses (id) on delete cascade,
  sender_user_id uuid not null references public.users (id) on delete cascade,
  body           text not null,
  created_at     timestamptz not null default now(),
  constraint hhm_body check (char_length(btrim(body)) between 1 and 1000)
);
create index if not exists homi_house_messages_house_idx
  on public.homi_house_messages (house_id, created_at desc);
create index if not exists homi_house_messages_sender_idx
  on public.homi_house_messages (sender_user_id);

alter table public.homi_house_messages enable row level security;
drop policy if exists hhm_member_read on public.homi_house_messages;
create policy hhm_member_read on public.homi_house_messages for select to authenticated
  using (private.is_homi_member(house_id));
grant select on public.homi_house_messages to authenticated;
revoke insert, update, delete on public.homi_house_messages from authenticated, anon;

create or replace function public.homi_send_house_message(p_house uuid, p_body text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $f$
declare
  me uuid := (select auth.uid());
  msg public.homi_house_messages;
begin
  perform private.homi_require_member(p_house);
  if char_length(btrim(coalesce(p_body, ''))) not between 1 and 1000 then
    raise exception 'Write a message of up to 1000 characters.' using errcode = '22023';
  end if;
  insert into public.homi_house_messages (house_id, sender_user_id, body)
  values (p_house, me, btrim(p_body))
  returning * into msg;
  return jsonb_build_object('id', msg.id, 'house_id', msg.house_id,
    'sender_user_id', msg.sender_user_id, 'body', msg.body, 'created_at', msg.created_at);
end;
$f$;

-- The newest p_limit messages (oldest first), with each sender's public
-- name and photo. Members only.
create or replace function public.homi_house_chat(p_house uuid, p_limit integer default 50)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
begin
  perform private.homi_require_member(p_house);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', x.id,
             'sender_user_id', x.sender_user_id,
             'name', x.name,
             'avatar_path', x.avatar_path,
             'body', x.body,
             'created_at', x.created_at) order by x.created_at, x.id)
      from (
        select m.id, m.sender_user_id, m.body, m.created_at,
               coalesce(nullif(btrim(ai.public_name), ''),
                        nullif(btrim(p.display_name), ''), 'Homizi member') as name,
               coalesce(ai.avatar_path, p.avatar_path) as avatar_path
          from public.homi_house_messages m
          left join public.account_identity ai on ai.user_id = m.sender_user_id
          left join public.profiles p on p.user_id = m.sender_user_id
         where m.house_id = p_house
         order by m.created_at desc, m.id desc
         limit greatest(1, least(coalesce(p_limit, 50), 200))
      ) x), '[]'::jsonb);
end;
$f$;

revoke all on function public.homi_send_house_message(uuid, text) from public, anon;
revoke all on function public.homi_house_chat(uuid, integer) from public, anon;
grant execute on function public.homi_send_house_message(uuid, text) to authenticated;
grant execute on function public.homi_house_chat(uuid, integer) to authenticated;

commit;
