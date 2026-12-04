-- A roommate (user-to-user) match needs both people to have liked each
-- other's profile (interests.target_type = 'user').
--
-- Before: public._has_like_toward_user also counted a like on a published
-- listing hosted by the other person, and a like on their published listing
-- requirement. So liking someone's room could create a roommate match, and
-- the Matches tab then filed that pair under Flats.
--
-- After: only user-to-user likes count toward a match.
--
-- Existing rows in public.matches are not rewritten. A like / unlike after
-- this change re-checks the pair with the new rule
-- (private.interests_try_mutual_match).

create or replace function public._has_like_toward_user(p_actor uuid, p_owner uuid)
 returns boolean
 language sql
 stable security definer
 set search_path to 'public'
as $function$
  select exists (
    select 1
    from public.interests i
    where i.actor_user_id = p_actor
      and i.action = 'like'
      and i.target_type = 'user'
      and i.target_id = p_owner
  );
$function$;
