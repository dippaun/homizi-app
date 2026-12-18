-- seekers_for_my_listings also returns the seeker's user id.
--
-- The broker briefs screen opened "Message" with the requirement id as if it
-- were a person, so the chat never reached the seeker. The chat needs the
-- seeker's account id. Same body, security and grants as
-- 20261212140000_reciprocal_matches.sql; one more column at the end.
-- The return type changes, so the function is dropped and created again.
-- No phone or email is returned.

drop function if exists public.seekers_for_my_listings();

create function public.seekers_for_my_listings()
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
security invoker
set search_path = public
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
   and r.user_id <> auth.uid()
  left join public.profiles as pr
    on pr.user_id = r.user_id
  cross join lateral (
    select public.requirement_listing_match(p.id, r.id) as match_percent
  ) as scored
  where p.host_user_id = auth.uid()
    and p.status in ('published', 'draft')
  order by r.id, scored.match_percent desc, p.id;
$fn$;

comment on function public.seekers_for_my_listings() is
  'Opted-in published briefs against the caller''s own listings, with the seeker''s user id for a chat. No phone or email.';

revoke all on function public.seekers_for_my_listings() from public, anon;
grant execute on function public.seekers_for_my_listings() to authenticated;
