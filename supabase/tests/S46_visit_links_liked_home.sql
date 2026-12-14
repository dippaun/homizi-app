-- A visit request links to the liked home, so the lead moves to Visit booked.
-- Tests migrations/20261214185620_visit_links_liked_home.sql.
begin;
create extension if not exists pgtap;
select plan(5);

select tests.create_supabase_user('s46_host');
select tests.create_supabase_user('s46_tenant');

-- Two published homes that show the locality only (the default).
insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status, address_visibility)
values
  ('46464646-4646-4646-8646-464646464601', tests.get_supabase_uid('s46_host'),
   'Kothrud flat', 'Kothrud', 'Pune', 'apartment', 'furnished', 18000,
   'published', 'locality_only'),
  ('46464646-4646-4646-8646-464646464602', tests.get_supabase_uid('s46_host'),
   'Baner flat', 'Baner', 'Pune', 'apartment', 'furnished', 21000,
   'published', 'locality_only');

-- The tenant likes the second home: a new lead on it.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s46_tenant'), 'property',
        '46464646-4646-4646-8646-464646464602', 'like');
select is(
  (select status::text from public.owner_leads
   where person_user_id = tests.get_supabase_uid('s46_tenant')
     and property_id = '46464646-4646-4646-8646-464646464602'
     and kind = 'interest'),
  'new', 'the like made a new lead on the liked home');

-- The owner likes back: a match.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s46_host'), 'user',
        tests.get_supabase_uid('s46_tenant'), 'like');
select is(
  (select count(*)::int from public.matches m
   where tests.get_supabase_uid('s46_tenant') in (m.participant_a, m.participant_b)
     and m.status = 'active'),
  1, 'the like back made a match');

-- The tenant requests a visit through the match.
select tests.authenticate_as('s46_tenant');
set local role authenticated;
select is(
  (public.request_visit(
     (select m.id from public.matches m
      where tests.get_supabase_uid('s46_tenant') in (m.participant_a, m.participant_b)
      limit 1),
     '[{"starts_at":"2027-01-10T10:00:00Z"}]'::jsonb) ->> 'ok'),
  'true', 'the tenant can request a visit');
reset role;

select is(
  (select property_id::text from public.visit_requests
   where requester_id = tests.get_supabase_uid('s46_tenant')),
  '46464646-4646-4646-8646-464646464602',
  'the request is linked to the home the tenant liked, not the other one');
select is(
  (select status::text from public.owner_leads
   where person_user_id = tests.get_supabase_uid('s46_tenant')
     and property_id = '46464646-4646-4646-8646-464646464602'
     and kind = 'interest'),
  'visit_booked', 'the lead moved to visit_booked');

select * from finish();
rollback;
