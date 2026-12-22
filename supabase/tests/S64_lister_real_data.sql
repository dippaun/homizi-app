-- Real seeker data for owners, PG owners and brokers.
-- Tests supabase/migrations/20261223040000_lister_real_data.sql.
begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

select tests.create_supabase_user('s64_host', 's64_host@example.test', '+919800006401');
select tests.create_supabase_user('s64_seek', 's64_seek@example.test', '+919800006402');
select tests.create_supabase_user('s64_pg', 's64_pg@example.test', '+919800006403');
select tests.create_supabase_user('s64_far', 's64_far@example.test', '+919800006404');
select tests.create_supabase_user('s64_hidden', 's64_hidden@example.test', '+919800006405');
select tests.create_supabase_user('s64_other', 's64_other@example.test', '+919800006406');
select tests.create_supabase_user('s64_agey', 's64_agey@example.test', '+919800006407');
select tests.clear_authentication();

-- Fictional people.
create temp table s64_people (k text, n text, c text, show_age boolean);
insert into s64_people values
  ('s64_host',   'Orvika Daleth',  'Pune',   true),
  ('s64_seek',   'Tarini Quell',   'Pune',   true),
  ('s64_pg',     'Mishka Arland',  'Pune',   true),
  ('s64_far',    'Ilesha Farwick', 'Mumbai', true),
  ('s64_hidden', 'Navya Hollin',   'Pune',   true),
  ('s64_other',  'Prem Outram',    'Pune',   true),
  ('s64_agey',   'Saanvi Agrell',  'Pune',   false);

insert into public.account_identity (user_id, public_name, current_city, date_of_birth, show_age)
select tests.get_supabase_uid(p.k), p.n, p.c, date '1999-01-15', p.show_age from s64_people p
on conflict (user_id) do update
  set public_name = excluded.public_name, current_city = excluded.current_city,
      date_of_birth = excluded.date_of_birth, show_age = excluded.show_age;

insert into public.role_tenant (user_id, search_city, looking_for, budget_min_inr, budget_max_inr, pets)
select tests.get_supabase_uid(p.k), p.c,
       case when p.k = 's64_pg' then array['pg'] else array['entire_home'] end,
       18000, 26000, 'none'
  from s64_people p where p.k not in ('s64_host', 's64_other')
on conflict (user_id) do update
  set search_city = excluded.search_city, looking_for = excluded.looking_for,
      budget_min_inr = excluded.budget_min_inr, budget_max_inr = excluded.budget_max_inr,
      pets = excluded.pets;
insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(p.k), 'tenant'::public.registration_role,
       'active'::public.role_registration_status
  from s64_people p where p.k not in ('s64_host', 's64_other')
on conflict (user_id, role) do update set status = excluded.status;
update public.role_tenant set visible_to_hosts = false
 where user_id = tests.get_supabase_uid('s64_hidden');

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status
) values
  ('64646464-6464-4646-8646-646464646401', tests.get_supabase_uid('s64_host'),
   'Kharadi two bedroom', 'Kharadi', 'Pune', 'apartment', 'furnished', 24000, 'published'),
  ('64646464-6464-4646-8646-646464646402', tests.get_supabase_uid('s64_host'),
   'Baner one bedroom', 'Baner', 'Pune', 'apartment', 'semi_furnished', 40000, 'published');

-- The hidden seeker liked the host's home: a lead, not a listed seeker.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s64_hidden'), 'property',
        '64646464-6464-4646-8646-646464646401', 'like');

-- The seeker liked the home, matched, wrote twice and asked for a visit.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s64_seek'), 'property',
        '64646464-6464-4646-8646-646464646401', 'like');
insert into public.matches (id, participant_a, participant_b)
values ('64646464-6464-4646-8646-646464646411',
        least(tests.get_supabase_uid('s64_host'), tests.get_supabase_uid('s64_seek')),
        greatest(tests.get_supabase_uid('s64_host'), tests.get_supabase_uid('s64_seek')));
-- A match opens its conversation; make sure there is one.
insert into public.conversations (match_id)
values ('64646464-6464-4646-8646-646464646411')
on conflict (match_id) do nothing;
insert into public.messages (conversation_id, sender_id, body, created_at) values
  ((select c.id from public.conversations c where c.match_id = '64646464-6464-4646-8646-646464646411'), tests.get_supabase_uid('s64_seek'),
   'Is there space for a scooter?', now() - interval '2 hours'),
  ((select c.id from public.conversations c where c.match_id = '64646464-6464-4646-8646-646464646411'), tests.get_supabase_uid('s64_host'),
   'Yes, one spot.', now() - interval '1 hour');
insert into public.visit_requests (match_id, requester_id, proposed_slots, property_id)
values ('64646464-6464-4646-8646-646464646411', tests.get_supabase_uid('s64_seek'),
        '[{"starts_at": "2027-01-09T11:00:00+05:30"}, {"starts_at": "2027-01-08T17:00:00+05:30"}]'::jsonb,
        '64646464-6464-4646-8646-646464646401');

-- ── 1. Cards ──────────────────────────────────────────────────────────
select tests.authenticate_as('s64_host');

select is(
  (select count(*)::int from public.host_seeker_cards(array[
     tests.get_supabase_uid('s64_seek'), tests.get_supabase_uid('s64_pg'),
     tests.get_supabase_uid('s64_agey')])),
  3, 'a host gets cards for listed same-city seekers');
select is(
  (select age from public.host_seeker_cards(array[tests.get_supabase_uid('s64_seek')])),
  extract(year from age(date '1999-01-15'))::int,
  'the card carries the age the seeker shows');
select is(
  (select age from public.host_seeker_cards(array[tests.get_supabase_uid('s64_agey')])),
  null::int, 'no age when the seeker hides it');
select is(
  (select budget_max_inr from public.host_seeker_cards(array[tests.get_supabase_uid('s64_seek')])),
  26000, 'a listed seeker card carries the brief budget');
select is(
  (select display_name from public.host_seeker_cards(array[tests.get_supabase_uid('s64_seek')])),
  'Tarini Quell', 'the card carries the public name');
select is(
  (select count(*)::int from public.host_seeker_cards(array[tests.get_supabase_uid('s64_far')])),
  0, 'a seeker in another city gets no card');
select is(
  (select count(*)::int from public.host_seeker_cards(array[tests.get_supabase_uid('s64_hidden')])),
  1, 'a person who liked the home gets a card');
select is(
  (select budget_max_inr from public.host_seeker_cards(array[tests.get_supabase_uid('s64_hidden')])),
  null::int, 'a hidden lead''s card has no brief fields');
select ok(
  not exists (
    select 1 from information_schema.routines r
      join information_schema.parameters p
        on p.specific_name = r.specific_name
     where r.routine_schema = 'public'
       and r.routine_name in ('host_seeker_cards', 'host_lead_extras', 'host_seeker_demand')
       and p.parameter_name ~* '(phone|email|mobile|birth)'),
  'no phone, email or date of birth column');

-- ── 2. Demand counts ─────────────────────────────────────────────────
select is(
  (select seekers from public.host_seeker_demand()),
  (select count(distinct user_id)::int from public.host_live_seekers()),
  'the count is the people host_live_seekers lists');
select is(
  (select pg_seekers from public.host_seeker_demand()),
  (select count(distinct user_id)::int from public.host_live_seekers()
    where property_types && array['pg', 'shared_room']),
  'the PG count is the listed people who want a PG or shared room');
select ok(
  (select new_this_week >= 3 from public.host_seeker_demand()),
  'the three new seekers count as new this week');

-- ── 3. Lead extras ───────────────────────────────────────────────────
select is(
  (select e.message from public.host_lead_extras(array(
     select l.id from public.owner_leads l
      where l.person_user_id = tests.get_supabase_uid('s64_seek')
        and l.kind = 'interest')) e),
  'Is there space for a scooter?', 'the lead carries the seeker''s latest message');
select is(
  (select e.visit_slots[1] from public.host_lead_extras(array(
     select l.id from public.owner_leads l
      where l.person_user_id = tests.get_supabase_uid('s64_seek')
        and l.kind = 'visit')) e),
  '2027-01-08T17:00:00+05:30'::timestamptz, 'the visit lead carries the earliest asked-for time');
select is(
  (select e.visit_status from public.host_lead_extras(array(
     select l.id from public.owner_leads l
      where l.person_user_id = tests.get_supabase_uid('s64_seek')
        and l.kind = 'visit')) e),
  'requested', 'the visit lead carries the request status');
select is(
  (select e.message from public.host_lead_extras(array(
     select l.id from public.owner_leads l
      where l.person_user_id = tests.get_supabase_uid('s64_hidden'))) e),
  null, 'no message when the person has not written');

-- A hidden message is not shown; the one before it is.
select tests.clear_authentication();
insert into public.messages (conversation_id, sender_id, body, status)
values ((select c.id from public.conversations c where c.match_id = '64646464-6464-4646-8646-646464646411'), tests.get_supabase_uid('s64_seek'),
        'Removed by moderation', 'hidden');
select tests.authenticate_as('s64_host');
select is(
  (select e.message from public.host_lead_extras(array(
     select l.id from public.owner_leads l
      where l.person_user_id = tests.get_supabase_uid('s64_seek')
        and l.kind = 'interest')) e),
  'Is there space for a scooter?', 'a hidden message is never shown');

-- ── 4. Someone else gets nothing ─────────────────────────────────────
select tests.authenticate_as('s64_other');
select is(
  (select count(*)::int from public.host_lead_extras(array(
     select l.id from public.owner_leads l
      where l.property_id = '64646464-6464-4646-8646-646464646401'))),
  0, 'another account gets no lead extras');
select is(
  (select count(*)::int from public.host_seeker_cards(array[tests.get_supabase_uid('s64_hidden')])),
  0, 'another account gets no card for a hidden person');

-- ── 6. A score for each home ─────────────────────────────────────────
select tests.authenticate_as('s64_host');
select is(
  (select count(*)::int from public.seeker_fit_by_home_for_host(
     array[tests.get_supabase_uid('s64_seek'), tests.get_supabase_uid('s64_far')])),
  2, 'one row per home in the seeker''s city, none for another city');
select is(
  (select max(score) from public.seeker_fit_by_home_for_host(
     array[tests.get_supabase_uid('s64_seek')])),
  (select score from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s64_seek')])),
  'the best home''s score is seeker_fit_for_host''s score');

-- ── 5. Weekly views ──────────────────────────────────────────────────
select tests.clear_authentication();
insert into public.listing_views (viewer_id, property_id, viewed_on) values
  (tests.get_supabase_uid('s64_seek'), '64646464-6464-4646-8646-646464646401',
   (now() at time zone 'Asia/Kolkata')::date),
  (tests.get_supabase_uid('s64_pg'), '64646464-6464-4646-8646-646464646401',
   (now() at time zone 'Asia/Kolkata')::date - 2),
  (tests.get_supabase_uid('s64_far'), '64646464-6464-4646-8646-646464646401',
   (now() at time zone 'Asia/Kolkata')::date - 9)
on conflict do nothing;
select tests.authenticate_as('s64_host');
select is(
  (select array[views_this_week, views_last_week] from public.my_listing_view_weeks()
    where property_id = '64646464-6464-4646-8646-646464646401'),
  array[2, 1], 'the owner sees views this week and last week');
select tests.authenticate_as('s64_other');
select is(
  (select count(*)::int from public.my_listing_view_weeks()), 0,
  'another account sees no view counts');

select tests.clear_authentication();
select is(
  (select count(*)::int from public.host_seeker_demand()), 0,
  'signed out gets no counts');

select * from finish();
rollback;
