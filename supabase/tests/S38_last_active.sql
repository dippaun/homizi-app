-- HOM-68 part 2: last active. touch_activity stamps and throttles, members
-- cannot write the column, labels come from real activity, decks hide people
-- not seen for 30 days and rank recently active people first.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

select tests.create_supabase_user('s38_priya', 's38_priya@example.test', '+910000000381');
select tests.create_supabase_user('s38_kabir', 's38_kabir@example.test', '+910000000382');
select tests.create_supabase_user('s38_meera', 's38_meera@example.test', '+910000000383');
select tests.create_supabase_user('s38_ananya', 's38_ananya@example.test', '+910000000384');

insert into public.profiles (user_id, display_name)
select tests.get_supabase_uid(n), initcap(replace(n, 's38_', ''))
from unnest(array['s38_priya', 's38_kabir', 's38_meera', 's38_ananya']) n
on conflict (user_id) do nothing;

-- Part 5 quality gate: fixture people and homes are complete.
insert into public.profiles (user_id, display_name)
select u.id, 'Asha' from auth.users u where u.email like 's38\_%@example.test'
on conflict (user_id) do nothing;
update public.profiles
   set first_name = coalesce(nullif(btrim(first_name), ''), nullif(btrim(display_name), ''), 'Asha')
 where user_id in (select u.id from auth.users u where u.email like 's38\_%@example.test');
insert into public.profile_photos (user_id, position, storage_path)
select u.id, 1, u.id::text || '/portrait.jpg' from auth.users u where u.email like 's38\_%@example.test'
on conflict do nothing;
insert into public.profile_prompts (user_id, prompt_key, answer)
select u.id, 'sunday_at_home', 'Chai, a long walk by the river and home-cooked poha.'
from auth.users u where u.email like 's38\_%@example.test'
on conflict do nothing;
insert into public.property_photos (property_id, storage_path, sort_order, photo_type, moderation_status)
select p.id, p.id::text || '/' || g || '.jpg', g, 'living', 'approved'
from public.properties p cross join generate_series(0, 2) g
where p.host_user_id in (select u.id from auth.users u where u.email like 's38\_%@example.test')
on conflict do nothing;

select has_column('public', 'profiles', 'last_active_at', 'profiles has last_active_at');

-- 1. A member cannot write the column directly.
select tests.authenticate_as('s38_priya');
set local role authenticated;
select throws_ok(
  $$update public.profiles set last_active_at = '2030-01-01' where user_id = auth.uid()$$,
  '42501', null, 'a member cannot set last_active_at by hand');
reset role;

-- 2. touch_activity stamps it.
select tests.authenticate_as('s38_priya');
set local role authenticated;
select ok(public.touch_activity() > now() - interval '1 minute', 'touch_activity stamps now');
reset role;

-- 3. A second touch within 5 minutes keeps the earlier stamp.
update public.profiles set last_active_at = now() - interval '2 minutes'
where user_id = tests.get_supabase_uid('s38_priya');
select tests.authenticate_as('s38_priya');
set local role authenticated;
select ok(public.touch_activity() < now() - interval '1 minute', 'touches are throttled to one per 5 minutes');
reset role;

-- 4. Signed-out callers are refused.
set local role anon;
select throws_ok($$select public.touch_activity()$$, '42501', null, 'anon cannot touch activity');
reset role;

-- Activity fixtures (service role).
update public.profiles set last_active_at = now() - interval '3 days'
where user_id = tests.get_supabase_uid('s38_kabir');
update public.profiles set last_active_at = now() - interval '10 days'
where user_id = tests.get_supabase_uid('s38_meera');
update public.profiles set last_active_at = now() - interval '40 days'
where user_id = tests.get_supabase_uid('s38_ananya');

select tests.authenticate_as('s38_meera');
set local role authenticated;

-- 5. Labels come from real activity only.
select is(
  (select label from public.activity_labels(array[tests.get_supabase_uid('s38_priya')])),
  'today', 'Priya shows Active today');
select is(
  (select label from public.activity_labels(array[tests.get_supabase_uid('s38_kabir')])),
  'week', 'Kabir shows Active this week');

-- 6. Decks: people not seen for 30 days are hidden, recent ones first.
select is(
  (select visible from public.deck_rank('flatmate', array[tests.get_supabase_uid('s38_ananya')])),
  false, 'a person inactive for 40 days is hidden from decks');
select is(
  (select visible from public.deck_rank('flatmate', array[tests.get_supabase_uid('s38_kabir')])),
  true, 'a person active this week stays in decks');
select ok(
  (select rank_key from public.deck_rank('flatmate', array[tests.get_supabase_uid('s38_priya'), tests.get_supabase_uid('s38_kabir')])
   where id = tests.get_supabase_uid('s38_priya'))
  >
  (select rank_key from public.deck_rank('flatmate', array[tests.get_supabase_uid('s38_priya'), tests.get_supabase_uid('s38_kabir')])
   where id = tests.get_supabase_uid('s38_kabir')),
  'with the same match score, active today ranks above active this week');
select throws_ok($$select * from public.deck_rank('pets', '{}'::uuid[])$$, '22023', null,
  'an unknown deck kind is refused');
reset role;

-- 7. Message pushes wait while the receiver is in the app.
update public.profiles set last_active_at = now()
where user_id = tests.get_supabase_uid('s38_priya');
select is(public.push_allowed(tests.get_supabase_uid('s38_priya'), 'message'), false,
  'no message push for someone active in the last 2 minutes');
select is(public.push_allowed(tests.get_supabase_uid('s38_kabir'), 'message'), true,
  'a message push goes to someone away for 3 days');

select * from finish();
rollback;
