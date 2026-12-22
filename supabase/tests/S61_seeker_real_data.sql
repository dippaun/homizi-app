-- Seeker screens read real numbers: profile views, likes, next visit and
-- the saved deposit reminder (22 Dec 2026).
begin;
select plan(11);

select tests.create_supabase_user('s61_me', 's61_me@example.test', '+910000000611');
select tests.create_supabase_user('s61_fan', 's61_fan@example.test', '+910000000612');
select tests.create_supabase_user('s61_host', 's61_host@example.test', '+910000000613');

create temp view s61_ids as
select v.name, tests.get_supabase_uid(v.name) as id
  from (values ('s61_me'), ('s61_fan'), ('s61_host')) v(name);
grant select on s61_ids to authenticated;

select has_table('public', 'profile_views', 'profile_views exists');
select ok(
  (select relrowsecurity from pg_class where oid = 'public.profile_views'::regclass),
  'profile_views has row level security'
);
select has_column('public', 'deposit_trackers', 'reminder_set_at', 'deposit trackers keep the reminder');

-- A liked-you row and a visit with one past and one future time.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s61_fan'), 'user', tests.get_supabase_uid('s61_me'), 'like');

insert into public.matches (id, participant_a, participant_b)
select '61616161-6161-4161-8161-616161616101',
  least(tests.get_supabase_uid('s61_me'), tests.get_supabase_uid('s61_host')),
  greatest(tests.get_supabase_uid('s61_me'), tests.get_supabase_uid('s61_host'));

insert into public.visit_requests (match_id, requester_id, proposed_slots)
values (
  '61616161-6161-4161-8161-616161616101',
  tests.get_supabase_uid('s61_me'),
  jsonb_build_array(
    jsonb_build_object('starts_at', '2020-01-05T05:30:00Z'),
    jsonb_build_object('starts_at', '2099-01-04T05:30:00Z')
  )
);

-- The fan opens my page twice today: one view. My own page never counts.
select tests.authenticate_as('s61_fan');
set local role authenticated;
select ok(public.record_profile_view((select id from s61_ids where name = 's61_me')), 'a view of another person is recorded');
select ok(public.record_profile_view((select id from s61_ids where name = 's61_me')), 'a second view the same day is accepted');
select is((select count(*)::int from public.profile_views), 1, 'the viewer sees one row: one per day');
reset role;

select tests.authenticate_as('s61_me');
set local role authenticated;
select ok(not public.record_profile_view((select id from s61_ids where name = 's61_me')), 'your own page is not counted');
select is((public.profile_tile_lines() ->> 'views_week')::int, 1, 'views this week counts the one viewer');
select is((public.profile_tile_lines() ->> 'liked_you')::int, 1, 'liked you counts the one like');
select is(
  (public.profile_tile_lines() ->> 'next_visit_at')::timestamptz,
  '2099-01-04T05:30:00Z'::timestamptz,
  'the next visit is the earliest time still ahead'
);
select is((select count(*)::int from public.profile_views), 0, 'nobody reads who viewed them');
reset role;

select * from finish();
rollback;
