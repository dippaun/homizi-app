-- HOM-68 part 3: the hourly loop. Expired homes leave feeds and owners get
-- one notice; silent matches get one reminder, can be extended once, then
-- close; saved searches push at most once a day; tomorrow's Best pick is
-- built; a second run changes nothing; every run is logged.
begin;
create extension if not exists pgtap with schema extensions;
select plan(22);

select tests.create_supabase_user('s39_owner', 's39_owner@example.test', '+910000000391');
select tests.create_supabase_user('s39_tenant', 's39_tenant@example.test', '+910000000392');
select tests.create_supabase_user('s39_mate', 's39_mate@example.test', '+910000000393');

update public.users set status = 'active'
where id in (tests.get_supabase_uid('s39_owner'), tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_mate'));

insert into public.account_identity (user_id, first_name, public_name, current_city)
values
  (tests.get_supabase_uid('s39_owner'), 'Suresh', 'Suresh Patil', 'Pune'),
  (tests.get_supabase_uid('s39_tenant'), 'Priya', 'Priya Sharma', 'Pune'),
  (tests.get_supabase_uid('s39_mate'), 'Rohan', 'Rohan Kulkarni', 'Pune')
on conflict (user_id) do update
  set first_name = excluded.first_name, public_name = excluded.public_name,
      current_city = excluded.current_city;

insert into public.profiles (user_id, display_name)
values (tests.get_supabase_uid('s39_tenant'), 'Priya')
on conflict (user_id) do nothing;
update public.profiles set last_active_at = now()
where user_id = tests.get_supabase_uid('s39_tenant');

insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('s39_tenant'), 'tenant', 'active')
on conflict do nothing;
update public.account_roles set status = 'active'
where user_id = tests.get_supabase_uid('s39_tenant') and role = 'tenant';

insert into public.role_tenant (
  user_id, looking_for, search_city, preferred_localities, bhk_preference,
  furnishing_preference, budget_min_inr, budget_max_inr
) values (
  tests.get_supabase_uid('s39_tenant'), array['entire_home'], 'Pune',
  array['Kothrud', 'Baner'], '{}', '{}', 15000, 30000
) on conflict (user_id) do update
  set search_city = excluded.search_city,
      preferred_localities = excluded.preferred_localities,
      budget_max_inr = excluded.budget_max_inr;

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  status, published_at, published_until
) values (
  '39000000-0000-4000-8000-000000000001', tests.get_supabase_uid('s39_owner'),
  '2 BHK near Karve Road', 'Kothrud', 'Pune', 'apartment', 'semi_furnished', 24000,
  'published', now() - interval '31 days', now() - interval '1 hour'
), (
  '39000000-0000-4000-8000-000000000002', tests.get_supabase_uid('s39_owner'),
  '1 BHK in Baner', 'Baner', 'Pune', 'apartment', 'furnished', 18000,
  'published', now() - interval '2 days', now() + interval '28 days'
);

-- Part 5 quality gate: fixture people and homes are complete.
insert into public.profiles (user_id, display_name)
select u.id, 'Asha' from auth.users u where u.email like 's39\_%@example.test'
on conflict (user_id) do nothing;
update public.profiles
   set first_name = coalesce(nullif(btrim(first_name), ''), nullif(btrim(display_name), ''), 'Asha')
 where user_id in (select u.id from auth.users u where u.email like 's39\_%@example.test');
insert into public.profile_photos (user_id, position, storage_path)
select u.id, 1, u.id::text || '/portrait.jpg' from auth.users u where u.email like 's39\_%@example.test'
on conflict do nothing;
insert into public.profile_prompts (user_id, prompt_key, answer)
select u.id, 'sunday_at_home', 'Chai, a long walk by the river and home-cooked poha.'
from auth.users u where u.email like 's39\_%@example.test'
on conflict do nothing;
insert into public.property_photos (property_id, storage_path, sort_order, photo_type, moderation_status)
select p.id, p.id::text || '/' || g || '.jpg', g, 'living', 'approved'
from public.properties p cross join generate_series(0, 2) g
where p.host_user_id in (select u.id from auth.users u where u.email like 's39\_%@example.test')
on conflict do nothing;

select is(
  (select count(*)::int from cron.job where jobname = 'homizi-hourly-upkeep'),
  1, 'one hourly job is scheduled');

-- a) Feeds ignore the expired home even before the job runs.
select is(
  (select count(*)::int from public.public_listings() where id = '39000000-0000-4000-8000-000000000001'),
  0, 'a home past published_until is not in the feed');
select is(
  (select count(*)::int from public.public_listings() where id = '39000000-0000-4000-8000-000000000002'),
  1, 'a live home stays in the feed');

-- b) Match fixtures: one silent, one with a message.
insert into public.matches (participant_a, participant_b, status)
values (
  least(tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_owner')),
  greatest(tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_owner')),
  'active');
insert into public.matches (participant_a, participant_b, status)
values (
  least(tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_mate')),
  greatest(tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_mate')),
  'active');
create temp view s39_silent as
  select * from public.matches
  where tests.get_supabase_uid('s39_owner') in (participant_a, participant_b)
    and tests.get_supabase_uid('s39_tenant') in (participant_a, participant_b);
create temp view s39_talking as
  select * from public.matches
  where tests.get_supabase_uid('s39_mate') in (participant_a, participant_b)
    and tests.get_supabase_uid('s39_tenant') in (participant_a, participant_b);
grant select on s39_silent, s39_talking to authenticated;

select ok(
  (select expires_at from s39_silent) between now() + interval '71 hours' and now() + interval '73 hours',
  'a new match closes 72 hours after it is made');

insert into public.messages (conversation_id, sender_id, body)
select c.id, tests.get_supabase_uid('s39_mate'), 'Namaste Priya, flat abhi bhi available hai?'
from public.conversations c
join s39_talking m on m.id = c.match_id
limit 1;

update public.matches set expires_at = now() + interval '20 hours'
where tests.get_supabase_uid('s39_tenant') in (participant_a, participant_b);

-- c) A saved search and a new home that fits it.
insert into public.saved_searches (user_id, label, city, last_checked_at)
values (tests.get_supabase_uid('s39_tenant'), 'Pune homes', 'Pune', now() - interval '1 day');
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  status, published_at, published_until
) values (
  '39000000-0000-4000-8000-000000000003', tests.get_supabase_uid('s39_owner'),
  '3 BHK in Kothrud', 'Kothrud', 'Pune', 'apartment', 'unfurnished', 32000,
  'published', now(), now() + interval '30 days'
);

-- First run.
select lives_ok($$select private.hourly_upkeep()$$, 'the hourly job runs');

select is(
  (select status::text from public.properties where id = '39000000-0000-4000-8000-000000000001'),
  'expired', 'the expired home is unpublished');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s39_owner') and type = 'listing_expired'),
  1, 'the owner gets one expiry notice');
select is(
  public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s39_owner') and type = 'listing_expired')) ->> 'title',
  'Your listing in Kothrud expired — renew?', 'the expiry push names the locality');
select is(
  public.push_payload((select id from public.notifications
    where user_id = tests.get_supabase_uid('s39_owner') and type = 'listing_expired')) ->> 'action_label',
  'Renew', 'the expiry push has a Renew button');
select is(
  (select count(*)::int from public.notifications where type = 'match_reminder'
   and user_id in (tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_owner'))),
  2, 'both people get one reminder 24 hours before a silent match closes');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s39_tenant') and type = 'saved_search_digest'),
  1, 'a new home for a saved search sends one push');
select is(
  (select kind from public.daily_picks
   where user_id = tests.get_supabase_uid('s39_tenant') and for_date = private.ist_today() + 1),
  'listing', 'tomorrow''s Best pick is built for an active seeker');
select ok(
  (select target from public.daily_picks
   where user_id = tests.get_supabase_uid('s39_tenant') and for_date = private.ist_today() + 1)
  <> '39000000-0000-4000-8000-000000000001',
  'an expired home is never the Best pick');

-- Second run in the same hour changes nothing.
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  status, published_at, published_until
) values (
  '39000000-0000-4000-8000-000000000004', tests.get_supabase_uid('s39_owner'),
  '2 BHK in Baner', 'Baner', 'Pune', 'apartment', 'furnished', 26000,
  'published', now(), now() + interval '30 days'
);
select lives_ok($$select private.hourly_upkeep()$$, 'the job runs again');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s39_owner') and type = 'listing_expired'),
  1, 'no second expiry notice');
select is(
  (select count(*)::int from public.notifications where type = 'match_reminder'
   and user_id in (tests.get_supabase_uid('s39_tenant'), tests.get_supabase_uid('s39_owner'))),
  2, 'no second reminder');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s39_tenant') and type = 'saved_search_digest'),
  1, 'at most one saved-search push a day');
select is(
  (select count(*)::int from public.audit_events where action = 'hourly_upkeep'),
  2, 'every run logs one audit row');

-- Extend once, then close.
select tests.authenticate_as('s39_tenant');
set local role authenticated;
select is(
  public.extend_match((select id from s39_silent)) ->> 'ok',
  'true', 'a participant can extend a match');
select is(
  public.extend_match((select id from s39_silent)) ->> 'error',
  'already_extended', 'a match can be extended only once');
reset role;

update public.matches set expires_at = now() - interval '1 minute'
where tests.get_supabase_uid('s39_tenant') in (participant_a, participant_b);
select private.hourly_upkeep();
select is(
  (select status::text || '/' || closed_reason from s39_silent),
  'unmatched/expired', 'a silent match closes when time is up');
select is(
  (select status::text from s39_talking),
  'active', 'a match with a message never closes');

select * from finish();
rollback;
