-- HOM-92: every role sees every other profile, with a real match %.
-- Approved by Deep (13 Dec 2026): "every user should be able to see every
-- other profile with even 0 matching ratio ... If it doesn't have matching
-- ratio it should show 0 but it should show."
--
-- 1. list_roommate_seekers no longer drops people in another city; it lists
--    everyone discoverable (never the caller), highest score first, and a
--    missing score is 0.
-- 2. host_live_seekers lists every seeker, the host's city first.
-- 3. flatmate_fit: a person in another city scores 0 (nothing comparable),
--    and a missing score is 0. The formula itself is unchanged.
-- 4. seeker_fit_for_host returns a row for every seeker: the best home in the
--    seeker's city as before, or 0% against the host's latest home.
-- Nothing is deleted.

begin;

create or replace function private.same_search_city(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $$
  -- true when both cities are known and equal (first part, case-insensitive),
  -- or when either city is unknown (the engine decides then).
  with c as (
    select (select lower(split_part(btrim(coalesce(nullif(btrim(t.search_city), ''), nullif(btrim(ai.current_city), ''), '')), ',', 1))
              from (select p_a as u) x
              left join public.role_tenant t on t.user_id = x.u
              left join public.account_identity ai on ai.user_id = x.u) a,
           (select lower(split_part(btrim(coalesce(nullif(btrim(t.search_city), ''), nullif(btrim(ai.current_city), ''), '')), ',', 1))
              from (select p_b as u) x
              left join public.role_tenant t on t.user_id = x.u
              left join public.account_identity ai on ai.user_id = x.u) b
  )
  select a = '' or b = '' or a = b from c;
$$;
revoke all on function private.same_search_city(uuid, uuid) from public, anon, authenticated;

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
    'score', coalesce((public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer, 0),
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
  ) order by coalesce((public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer, 0) desc, c.public_name), '[]'::jsonb)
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
  where auth.uid() is not null
    and c.user_id <> auth.uid()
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

CREATE OR REPLACE FUNCTION public.host_live_seekers()
 RETURNS TABLE(user_id uuid, display_name text, occupation text, avatar_path text, city text, localities text[], budget_min_inr integer, budget_max_inr integer, property_types text[], room_type text[], move_in_date date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with caller as (
    select lower(split_part(btrim(coalesce(
      nullif(btrim(rt.search_city), ''),
      nullif(btrim(ai.current_city), ''),
      ''
    )), ',', 1)) as city
    from (select auth.uid() as uid) me
    left join public.role_tenant rt on rt.user_id = me.uid
    left join public.account_identity ai on ai.user_id = me.uid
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
  cross join caller c
  where auth.uid() is not null
    and b.user_id <> auth.uid()
  order by (lower(split_part(btrim(coalesce(b.city, '')), ',', 1)) = c.city) desc, b.public_name;
$function$;

CREATE OR REPLACE FUNCTION public.flatmate_fit(p_user_ids uuid[])
 RETURNS TABLE(user_id uuid, score integer, band text, estimated boolean, misses_must boolean, my_side integer, their_side integer, factors jsonb)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  other uuid;
  mine jsonb; theirs jsonb;
  s1 int; s2 int; m int;
begin
  if me is null then return; end if;
  foreach other in array coalesce(p_user_ids, '{}') loop
    continue when other = me;
    -- only people who chose to be found as a flatmate, never a blocked pair
    continue when not exists (select 1 from public.role_tenant t
                               where t.user_id = other
                                 and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false));
    continue when exists (select 1 from public.blocks bl
                           where (bl.blocker_id = me and bl.blocked_user_id = other)
                              or (bl.blocker_id = other and bl.blocked_user_id = me));
    mine   := private.mate_direction(me, other);
    theirs := private.mate_direction(other, me);
    s1 := (mine->>'score')::int;
    s2 := (theirs->>'score')::int;
    m := case when s1 is null then s2 when s2 is null then s1
              else round(sqrt(s1::numeric * s2))::int end;
    user_id     := other;
    my_side     := s1;
    their_side  := s2;
    misses_must := coalesce((mine->>'misses_must')::boolean, false)
                or coalesce((theirs->>'misses_must')::boolean, false);
    score       := case when misses_must then least(m, 49) else m end;
    -- Everyone is listed. Another city, or nothing comparable, shows 0%.
    if not private.same_search_city(me, other) then
      score := 0;
      misses_must := false;
    end if;
    score       := coalesce(score, 0);
    band        := case when score is null then 'unknown'
                        when score = 0 then 'low'
                        when misses_must then 'misses_must'
                        when score >= 85 then 'great' when score >= 70 then 'good'
                        when score >= 50 then 'partial' else 'low' end;
    estimated   := coalesce((mine->>'estimated')::boolean, true)
                or coalesce((theirs->>'estimated')::boolean, true)
                or s1 is null or s2 is null;
    -- Only MY side's factor detail is returned: what I want vs who they
    -- are. Their wants stay private.
    factors     := mine->'factors';
    return next;
  end loop;
end;
$function$;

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
begin
  if host is null then
    return;
  end if;
  -- Only seekers the host can already see in host_live_seekers.
  for s in
    select distinct b.user_id
      from public.tenant_brief b
     where b.user_id = any(p_user_ids)
       and b.user_id <> host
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
       and lower(btrim(p.city)) = (
         select lower(split_part(btrim(coalesce(t.search_city, '')), ',', 1))
           from public.role_tenant t where t.user_id = s)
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
    else
      -- No home of this host in the seeker's city: still listed, at 0%.
      select p.id, p.title into best
        from public.properties p
       where p.host_user_id = host and p.status = 'published'
       order by p.published_at desc nulls last, p.id
       limit 1;
      if found then
        user_id := s;
        score := 0;
        band := 'low';
        estimated := false;
        misses_must := false;
        listing_id := best.id;
        listing_title := best.title;
        return next;
      end if;
    end if;
  end loop;
end;
$function$;

commit;
