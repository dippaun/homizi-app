-- HOM-68 part 5: 100 likes and 20 first messages per day (error 'daily_limit'),
-- and only complete people and homes show in other people's decks.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

select tests.create_supabase_user('s41_asha', 's41_asha@example.test', '+910000000411');
select tests.create_supabase_user('s41_owner', 's41_owner@example.test', '+910000000412');
select tests.create_supabase_user('s41_bare', 's41_bare@example.test', '+910000000413');
select tests.create_supabase_user('s41_p' || g, 's41_p' || g || '@example.test', '+9100000042' || lpad(g::text, 2, '0'))
from generate_series(1, 21) g;

update public.users set status = 'active'
where id in (select u.id from auth.users u where u.email like 's41\_%@example.test');

insert into public.profiles (user_id, display_name, first_name)
select u.id, 'Asha', 'Asha' from auth.users u
where u.email like 's41\_%@example.test' and u.email <> 's41_bare@example.test'
on conflict (user_id) do update set first_name = excluded.first_name;
insert into public.profiles (user_id, display_name)
values (tests.get_supabase_uid('s41_bare'), 'Bare')
on conflict (user_id) do update set display_name = excluded.display_name;
insert into public.profile_photos (user_id, position, storage_path)
select u.id, 1, u.id::text || '/portrait.jpg' from auth.users u
where u.email like 's41\_%@example.test' and u.email <> 's41_bare@example.test'
on conflict do nothing;
insert into public.profile_prompts (user_id, prompt_key, answer)
select u.id, 'the_flatmate_i_am', 'Tidy, early riser, I cook dal on Sundays.' from auth.users u
where u.email like 's41\_%@example.test' and u.email <> 's41_bare@example.test'
on conflict do nothing;

-- 201 complete homes in Kothrud, Pune to like.
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  maintenance_inr, status, published_at, published_until
)
select ('41000000-0000-4000-8000-' || lpad(g::text, 12, '0'))::uuid,
       tests.get_supabase_uid('s41_owner'), '2 BHK near Karve Road ' || g, 'Kothrud', 'Pune',
       'apartment', 'semi_furnished', 22000, 0, 'published', now(), now() + interval '30 days'
from generate_series(1, 201) g;
insert into public.property_photos (property_id, storage_path, sort_order, photo_type, moderation_status)
select p.id, p.id::text || '/' || g || '.jpg', g, 'living', 'approved'
from public.properties p cross join generate_series(0, 2) g
where p.host_user_id = tests.get_supabase_uid('s41_owner');

-- Two incomplete homes: 2 photos; a locality that is not on the list.
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  maintenance_inr, status, published_at, published_until
) values
  ('41000000-0000-4000-8000-100000000001', tests.get_supabase_uid('s41_owner'), '1 BHK in Baner',
   'Baner', 'Pune', 'apartment', 'furnished', 18000, 0, 'published', now(), now() + interval '30 days'),
  ('41000000-0000-4000-8000-100000000002', tests.get_supabase_uid('s41_owner'), '1 RK near the lake',
   'Somewhere Nagar', 'Pune', 'apartment', 'furnished', 12000, 0, 'published', now(), now() + interval '30 days');
insert into public.property_photos (property_id, storage_path, sort_order, photo_type, moderation_status)
select '41000000-0000-4000-8000-100000000001'::uuid, '41000000-0000-4000-8000-100000000001/' || g || '.jpg', g, 'living', 'approved'
from generate_series(0, 1) g;
insert into public.property_photos (property_id, storage_path, sort_order, photo_type, moderation_status)
select '41000000-0000-4000-8000-100000000002'::uuid, '41000000-0000-4000-8000-100000000002/' || g || '.jpg', g, 'living', 'approved'
from generate_series(0, 2) g;

-- 100 likes yesterday (never count) and 99 today, written by the server.
insert into public.interests (actor_user_id, target_type, target_id, action, created_at, updated_at)
select tests.get_supabase_uid('s41_asha'), 'property',
       ('41000000-0000-4000-8000-' || lpad(g::text, 12, '0'))::uuid, 'like',
       private.ist_day_start() - interval '2 hours', private.ist_day_start() - interval '2 hours'
from generate_series(101, 200) g;
insert into public.interests (actor_user_id, target_type, target_id, action)
select tests.get_supabase_uid('s41_asha'), 'property',
       ('41000000-0000-4000-8000-' || lpad(g::text, 12, '0'))::uuid, 'like'
from generate_series(1, 99) g;

-- 1-5) Likes
select tests.authenticate_as('s41_asha');
set local role authenticated;
select is(
  public.create_interest('property', '41000000-0000-4000-8000-000000000100', 'like') ->> 'ok',
  'true', 'the 100th like today goes through (yesterday''s likes do not count)');
select throws_ok(
  $$select public.create_interest('property', '41000000-0000-4000-8000-000000000201', 'like')$$,
  'P0001', 'daily_limit', 'the 101st like today is refused with daily_limit');
select is(
  public.create_interest('property', '41000000-0000-4000-8000-000000000201', 'pass') ->> 'ok',
  'true', 'a pass still works after the like limit');
select throws_ok(
  $$select public.create_interest('property', '41000000-0000-4000-8000-000000000201', 'like')$$,
  'P0001', 'daily_limit', 'turning a pass into a like counts too');
reset role;
select lives_ok(
  $$insert into public.interests (actor_user_id, target_type, target_id, action)
    values (tests.get_supabase_uid('s41_asha'), 'property', '41000000-0000-4000-8000-100000000001', 'like')$$,
  'the server itself is never limited');

-- 6-8) First messages: 20 conversations already started today.
insert into public.matches (participant_a, participant_b, status)
select least(tests.get_supabase_uid('s41_asha'), tests.get_supabase_uid('s41_p' || g)),
       greatest(tests.get_supabase_uid('s41_asha'), tests.get_supabase_uid('s41_p' || g)), 'active'
from generate_series(1, 21) g;
insert into public.conversations (match_id)
select m.id from public.matches m
where tests.get_supabase_uid('s41_asha') in (m.participant_a, m.participant_b)
on conflict (match_id) do nothing;
create temp view s41_convs as
select c.id, substring(u.email from 's41_p(\d+)@')::int as n
from public.conversations c
join public.matches m on m.id = c.match_id
join auth.users u on u.id = case when m.participant_a = tests.get_supabase_uid('s41_asha')
                                 then m.participant_b else m.participant_a end
where tests.get_supabase_uid('s41_asha') in (m.participant_a, m.participant_b);
grant select on s41_convs to public;
insert into public.messages (conversation_id, sender_id, body)
select id, tests.get_supabase_uid('s41_asha'), 'Hi! Is the room still available?'
from s41_convs where n <= 20;

select tests.authenticate_as('s41_asha');
set local role authenticated;
select throws_ok(
  $$select public.send_message((select id from s41_convs where n = 21), 'Hi! Is the room still available?')$$,
  'P0001', 'daily_limit', 'the 21st new chat today is refused with daily_limit');
select is(
  public.send_message((select id from s41_convs where n = 1), 'Can I visit on Saturday?') ->> 'ok',
  'true', 'replies in a chat you started are never limited');
reset role;
select tests.authenticate_as('s41_p21');
set local role authenticated;
select is(
  public.send_message((select id from s41_convs where n = 21), 'Namaste! Yes, it is.') ->> 'ok',
  'true', 'the other person can still write first');
reset role;

-- 9-14) Quality gate for homes
select is(private.listing_missing('41000000-0000-4000-8000-000000000001'), '{}'::text[],
  'a home with a name, 3 photos, city and a listed locality is complete');
select is(private.listing_missing('41000000-0000-4000-8000-100000000001'), array['photos'],
  'a home with 2 photos needs more photos');
select is(private.listing_missing('41000000-0000-4000-8000-100000000002'), array['locality'],
  'a locality that is not on the list is missing');
select tests.authenticate_as('s41_asha');
set local role authenticated;
select is(
  (select count(*)::int from public.public_listings()
   where id in ('41000000-0000-4000-8000-100000000001', '41000000-0000-4000-8000-100000000002')),
  0, 'incomplete homes are not in other people''s feeds');
select is(
  (select visible from public.deck_rank('listing', array['41000000-0000-4000-8000-100000000001'::uuid])),
  false, 'deck_rank marks an incomplete home hidden');
reset role;
select tests.authenticate_as('s41_owner');
set local role authenticated;
select is(
  (select count(*)::int from public.public_listings() where id = '41000000-0000-4000-8000-100000000001'),
  1, 'the owner still sees their own incomplete home');
select is(
  (select jsonb_array_length(public.my_quality() -> 'listings')),
  2, 'My Listings gets both incomplete homes with what is missing');
reset role;

-- 15-19) People
select is(private.person_missing(tests.get_supabase_uid('s41_asha')), '{}'::text[],
  'a person with a name, a photo and a prompt answer is complete');
select is(private.person_missing(tests.get_supabase_uid('s41_bare')), array['photo', 'prompt'],
  'a person without photo or prompt answer sees both missing');
select tests.authenticate_as('s41_asha');
set local role authenticated;
select is(
  (select visible from public.deck_rank('flatmate', array[tests.get_supabase_uid('s41_bare')])),
  false, 'an incomplete person is hidden from decks');
reset role;
select tests.authenticate_as('s41_bare');
set local role authenticated;
select is(public.my_quality() -> 'profile', '["photo", "prompt"]'::jsonb,
  'Profile gets the missing items');
reset role;
select throws_ok($$select public.my_quality()$$, '42501', null, 'my_quality needs a signed-in member');

select * from finish();
rollback;
