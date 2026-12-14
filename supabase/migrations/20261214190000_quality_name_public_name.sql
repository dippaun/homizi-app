-- HOM-68 follow-up: the quality gate counts every name the app shows.
--
-- Profile shows account_identity.public_name first, then a display name, then
-- first name + surname. The gate only looked at profiles.first_name,
-- profiles.display_name and account_identity.first_name, so people whose name
-- is saved only as public_name were told "Add your name" and kept out of decks.
-- Photo and prompt rules are unchanged.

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
                then 'photo' end,
           case when not exists (select 1 from public.profile_prompts r
                                 where r.user_id = p_user and nullif(btrim(r.answer), '') is not null)
                then 'prompt' end
         ], null);
$$;

revoke all on function private.person_missing(uuid) from public, anon, authenticated;
