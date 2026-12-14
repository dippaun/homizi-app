-- The photo check counts account_identity.avatar_path, the photo the app shows.
-- Tests pending/20261214210000_quality_photo_account_avatar.sql.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

select tests.create_supabase_user('s45_ai', 's45_ai@example.test', '+910000000451');
select tests.create_supabase_user('s45_none', 's45_none@example.test', '+910000000452');
select tests.create_supabase_user('s45_blank', 's45_blank@example.test', '+910000000453');
select tests.create_supabase_user('s45_pp', 's45_pp@example.test', '+910000000454');

insert into public.profiles (user_id, display_name, avatar_path)
select tests.get_supabase_uid(h), 'Test Person', null
from unnest(array['s45_ai', 's45_none', 's45_blank', 's45_pp']) h
on conflict (user_id) do update set display_name = 'Test Person', avatar_path = null;

insert into public.account_identity (user_id, public_name, current_city, avatar_path)
values
  (tests.get_supabase_uid('s45_ai'), 'Photo In Identity', 'Pune', tests.get_supabase_uid('s45_ai')::text || '/avatar.jpg'),
  (tests.get_supabase_uid('s45_none'), 'No Photo', 'Pune', null),
  (tests.get_supabase_uid('s45_blank'), 'Blank Photo', 'Pune', '   '),
  (tests.get_supabase_uid('s45_pp'), 'Gallery Photo', 'Pune', null)
on conflict (user_id) do update set public_name = excluded.public_name,
  avatar_path = excluded.avatar_path;

insert into public.profile_photos (user_id, position, storage_path)
values (tests.get_supabase_uid('s45_pp'), 1, tests.get_supabase_uid('s45_pp')::text || '/portrait.jpg')
on conflict do nothing;

insert into public.profile_prompts (user_id, prompt_key, answer)
select tests.get_supabase_uid(h), 'sunday_at_home', 'Chai and a long walk.'
from unnest(array['s45_ai', 's45_none', 's45_blank', 's45_pp']) h
on conflict do nothing;

select is(private.person_missing(tests.get_supabase_uid('s45_ai')), '{}'::text[],
  'a photo saved only as account_identity.avatar_path counts');
select ok(private.person_quality_ok(tests.get_supabase_uid('s45_ai')),
  'that person passes the gate');
select is(private.person_missing(tests.get_supabase_uid('s45_none')), array['photo'],
  'no photo anywhere is still missing');
select is(private.person_missing(tests.get_supabase_uid('s45_blank')), array['photo'],
  'a blank avatar path does not count');
select is(private.person_missing(tests.get_supabase_uid('s45_pp')), '{}'::text[],
  'a profile_photos row still counts');

select tests.authenticate_as('s45_ai');
set local role authenticated;
select is(public.my_quality() -> 'profile', '[]'::jsonb,
  'Profile no longer asks for a photo that is already shown');
reset role;

select * from finish();
rollback;
