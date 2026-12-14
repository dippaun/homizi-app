-- PENDING: needs Deep's explicit yes before it is applied.
--
-- Find Roomie: rank roommate seekers by the rules engine.
--
-- list_roommate_seekers used to sort (and fill "score") with the older
-- _roommate_compatibility_detail(). That score is not the engine: it ignores
-- match_preferences (the person's saved order and must-haves),
-- role_tenant_flatmate_wants and the learned weights.
--
-- Now:
--   * "score" is flatmate_fit (the same % the card badge shows).
--   * the list is ordered by private.mutual_fit(viewer, seeker, 'flatmate')
--     (two-way: the lower of the two directions, capped at 49 on a must-have
--     miss, 0 in another city), then by the card %, then by name.
--   * "mutual_score" is added so the app can show why one card is first.
-- Who is listed, the filters, and every other field are unchanged.
create or replace function public.list_roommate_seekers(
  p_locality text default null::text,
  p_budget_min integer default null::integer,
  p_budget_max integer default null::integer,
  p_gender text default null::text,
  p_move_in_window text default null::text,
  p_today date default null::date
)
returns jsonb
language sql
stable
security definer
set search_path to 'public'
as $function$
  with cand as (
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
  ),
  shown as (
    select c.*
    from cand c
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
      )
  ),
  -- The match % on each card: flatmate_fit, the same number the app shows.
  fit as (
    select f.user_id, f.score
    from public.flatmate_fit(array(select s.user_id from shown s)) f
  ),
  ranked as (
    select s.*,
           coalesce(fit.score, 0) as fit_score,
           -- Order: two-way fit (the lower of the two directions), then the
           -- card %. Both come from the rules engine with learned weights.
           private.mutual_fit(auth.uid(), s.user_id, 'flatmate') as mutual_score
    from shown s
    left join fit on fit.user_id = s.user_id
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'user_id', r.user_id,
    'display_name', r.public_name,
    'age', r.age,
    'profession', r.occupation_type,
    'photo_url', r.avatar_path,
    'city', r.city,
    'localities', r.localities,
    'budget_min_inr', r.budget_min_inr,
    'budget_max_inr', r.budget_max_inr,
    'move_in_date', r.move_in_date,
    'gender', r.gender,
    'about', r.about,
    'bio', r.about,
    'score', r.fit_score,
    'mutual_score', r.mutual_score,
    'seeking_role', (
      select nullif(btrim(rt.roommate_seeking_role), '')
        from public.role_tenant rt
       where rt.user_id = r.user_id
    ),
    'verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = r.user_id
        and ic.status = 'verified'
    ),
    'aadhaar_verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = r.user_id
        and ic.status = 'verified'
        and ic.method in ('aadhaar_otp', 'digilocker')
    ),
    'face_verified', exists (
      select 1
      from public.identity_checks ic
      where ic.user_id = r.user_id
        and ic.liveness_passed is true
    ),
    'likes_you', exists (
      select 1
      from public.interests i
      where i.actor_user_id = r.user_id
        and i.target_type = 'user'
        and i.target_id = auth.uid()
        and i.action = 'like'
    )
  ) order by r.mutual_score desc nulls last, r.fit_score desc, r.public_name), '[]'::jsonb)
  from ranked r;
$function$;

revoke all on function public.list_roommate_seekers(text, integer, integer, text, text, date) from public, anon;
grant execute on function public.list_roommate_seekers(text, integer, integer, text, text, date) to authenticated, service_role;
