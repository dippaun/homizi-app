-- Roommate finder list: same city only, and unanswered filters do not hide posts.
--
-- This file is NOT applied to the live database. It needs the owner's approval
-- before it is run. Until then the app already avoids the live bug by sending
-- no gender when the account has not chosen one, and by keeping same-city
-- cards the current function drops.
--
-- The live function treats p_gender = 'any' as an exact gender match, so the
-- finder (which sends "any" when gender was not answered) gets nobody.
-- A blank account city was compared with the empty string, which also matches
-- nobody. Budget, locality, and move-in arguments are still accepted so the
-- app signature stays the same. They do not remove rows. They only affect the
-- score, which still comes from _roommate_compatibility_detail for this
-- auth.uid() and that candidate's own row.
--
-- The city is read only from the signed-in user's own rows. A one- or
-- two-letter typo such as "ahmedbad" is matched in the app against the city
-- catalogue. This function matches case, surrounding spaces, and a trailing
-- ", Region" suffix.

create or replace function public.list_roommate_seekers(
  p_locality text default null,
  p_budget_min integer default null,
  p_budget_max integer default null,
  p_gender text default null,
  p_move_in_window text default null,
  p_today date default null
)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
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
    'score', (public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer,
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
  ) order by (public._roommate_compatibility_detail(auth.uid(), c.user_id) ->> 'score')::integer desc nulls last), '[]'::jsonb)
  from public.roommate_card c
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
    and viewer.city is not null
    and c.user_id <> auth.uid()
    and btrim(coalesce(c.city, '')) <> ''
    and (
      lower(btrim(c.city)) = lower(viewer.city)
      or lower(split_part(btrim(c.city), ',', 1)) = lower(viewer.city)
      or lower(btrim(c.city)) = lower(split_part(viewer.city, ',', 1))
    )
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
$$;

revoke all on function public.list_roommate_seekers(text, integer, integer, text, text, date) from public, anon;
grant execute on function public.list_roommate_seekers(text, integer, integer, text, text, date) to authenticated;

comment on function public.list_roommate_seekers(text, integer, integer, text, text, date) is
  'Same-city roommate posts for auth.uid(). Unanswered budget, gender, locality, and move-in do not remove rows. Hidden, closed, blocked, and suspended accounts stay out. Score compares this user''s row with each candidate''s row.';
