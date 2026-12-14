-- HOM-68 part 1: push alerts. Likes leave a notice, push copy has no
-- phone number or message text, active receivers get no message push,
-- preferences are respected, and members cannot read push copy.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

select tests.create_supabase_user('s37_priya', 's37_priya@example.test', '+910000000371');
select tests.create_supabase_user('s37_rohan', 's37_rohan@example.test', '+910000000372');
select tests.create_supabase_user('s37_kabir', 's37_kabir@example.test', '+910000000373');

update public.users set status = 'active'
where id in (
  tests.get_supabase_uid('s37_priya'),
  tests.get_supabase_uid('s37_rohan'),
  tests.get_supabase_uid('s37_kabir')
);

insert into public.account_identity (user_id, first_name, public_name)
values
  (tests.get_supabase_uid('s37_priya'), 'Priya', 'Priya Sharma'),
  (tests.get_supabase_uid('s37_rohan'), 'Rohan', 'Rohan Kulkarni'),
  (tests.get_supabase_uid('s37_kabir'), 'Kabir', 'Kabir Mehta')
on conflict (user_id) do update
  set first_name = excluded.first_name, public_name = excluded.public_name;

-- 1. Rohan likes Priya: Priya gets one 'like' notice with only the interest id.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s37_rohan'), 'user', tests.get_supabase_uid('s37_priya'), 'like');

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s37_priya') and type = 'like'),
  1, 'a like on a person leaves one like notice');

select is(
  (select array(select jsonb_object_keys(payload_minimal)) from public.notifications
   where user_id = tests.get_supabase_uid('s37_priya') and type = 'like'),
  array['interest_id'], 'the like notice carries only the interest id');

select is(
  public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s37_priya') and type = 'like')) ->> 'title',
  'Someone liked your profile', 'like push copy names nobody');

-- 2. Priya likes back: a match, and no like notice for Rohan.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s37_priya'), 'user', tests.get_supabase_uid('s37_rohan'), 'like');

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s37_rohan') and type = 'like'),
  0, 'a like that makes a match is not also sent as a like');

select ok(
  exists (select 1 from public.notifications
          where user_id = tests.get_supabase_uid('s37_rohan') and type = 'match'),
  'both people get the match notice');

select is(
  public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s37_rohan') and type = 'match' limit 1)) ->> 'title',
  'New match with Priya', 'match push uses the first name only');

-- 3. Rohan sends Priya a message; the push says who, never what.
insert into public.messages (conversation_id, sender_id, body)
select c.id, tests.get_supabase_uid('s37_rohan'), 'Kal shaam 7 baje flat dekhne aa sakte hain?'
from public.conversations c
join public.matches m on m.id = c.match_id
where tests.get_supabase_uid('s37_priya') in (m.participant_a, m.participant_b)
  and tests.get_supabase_uid('s37_rohan') in (m.participant_a, m.participant_b)
limit 1;

select is(
  public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s37_priya') and type = 'message' limit 1)) ->> 'title',
  'New message from Rohan', 'message push names the sender');

select ok(
  (public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s37_priya') and type = 'message' limit 1))::text
   not like '%7 baje%'),
  'message push never carries the message text');

-- 4. A name that is a phone number is dropped.
update public.account_identity set public_name = null, first_name = null
where user_id = tests.get_supabase_uid('s37_rohan');
update public.profiles set display_name = '9876543210'
where user_id = tests.get_supabase_uid('s37_rohan');
select is(
  public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s37_priya') and type = 'message' limit 1)) ->> 'title',
  'New message on HOMIZI', 'a phone number is never used as a name');

-- 5. Active receiver: no message push. Rohan just sent, so he is active.
select is(public.push_allowed(tests.get_supabase_uid('s37_rohan'), 'message'), false,
  'no message push while the receiver was active in the last 2 minutes');
select is(public.push_allowed(tests.get_supabase_uid('s37_kabir'), 'like'), true,
  'an idle member gets like pushes');

-- 6. Preferences decide.
insert into public.notification_preferences (user_id, matches, visits, chat, listings, system)
values (tests.get_supabase_uid('s37_kabir'), false, true, true, true, true)
on conflict (user_id) do update set matches = false;
select is(public.push_allowed(tests.get_supabase_uid('s37_kabir'), 'like'), false,
  'turning off match alerts turns off like pushes');

-- 7. The payload check refuses extra keys on a like notice.
select throws_ok(
  $$insert into public.notifications (user_id, type, payload_minimal)
    values (tests.get_supabase_uid('s37_kabir'), 'like',
      jsonb_build_object('interest_id', gen_random_uuid(), 'phone', '9876543210'))$$,
  '23514', null, 'a like notice cannot carry a phone number');

-- 8. Members cannot read push copy.
select tests.authenticate_as('s37_priya');
set local role authenticated;
select throws_ok(
  $$select public.push_payload(gen_random_uuid())$$,
  '42501', null, 'members cannot call push_payload');
reset role;

select * from finish();
rollback;
