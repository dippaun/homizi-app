-- PENDING. NOT APPLIED. Needs Deep's yes for this exact file.
--
-- Quality gate: the profile photo check counts the photo the app shows.
--
-- The app saves a person's profile photo in account_identity.avatar_path (the
-- Profile page and the "Profile strength" card read it first, then
-- profiles.avatar_path, then profile_photos). private.person_missing only
-- looked at profile_photos and profiles.avatar_path, so a person whose only
-- photo is account_identity.avatar_path was told "Add a profile photo" and
-- was kept out of decks. Checked read-only on 14 Dec 2026: 1 of 70 people is
-- hit (the owner "Mr. D"). Name and prompt rules are unchanged.

create or replace function private.person_missing(p_user uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array_remove(array[
           case when coalesce(
                  (select nullif(btrim(ai.public_name), '')
                     from public.account_identity ai where ai.user_id = p_user),
                  (select nullif(btrim(coalesce(nullif(btrim(p.first_name), ''), p.display_name)), '')
                     from public.profiles p where p.user_id = p_user),
                  (select nullif(btrim(p.nickname), '')
                     from public.profiles p where p.user_id = p_user),
                  (select nullif(btrim(ai.first_name), '')
                     from public.account_identity ai where ai.user_id = p_user),
                  (select nullif(btrim(concat_ws(' ', ai.first_name, ai.surname)), '')
                     from public.account_identity ai where ai.user_id = p_user)) is null
                then 'name' end,
           case when not exists (select 1 from public.profile_photos f where f.user_id = p_user)
                 and not exists (select 1 from public.profiles p
                                 where p.user_id = p_user and nullif(btrim(p.avatar_path), '') is not null)
                 and not exists (select 1 from public.account_identity ai
                                 where ai.user_id = p_user and nullif(btrim(ai.avatar_path), '') is not null)
                then 'photo' end,
           case when not exists (select 1 from public.profile_prompts r
                                 where r.user_id = p_user and nullif(btrim(r.answer), '') is not null)
                then 'prompt' end
         ], null);
$$;

revoke all on function private.person_missing(uuid) from public, anon, authenticated;
