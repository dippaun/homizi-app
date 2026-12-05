-- Roommate Finder lists every opted-in tenant. Hosts get the rules-engine
-- score for each seeker against their own published homes.
begin;
select no_plan();

select tests.create_supabase_user('s27_host', 's27_host@example.test', '+910000000271');
select tests.create_supabase_user('s27_viewer', 's27_viewer@example.test', '+910000000272');
select tests.create_supabase_user('s27_whole', 's27_whole@example.test', '+910000000273');
select tests.create_supabase_user('s27_hidden', 's27_hidden@example.test', '+910000000274');
select tests.create_supabase_user('s27_pg', 's27_pg@example.test', '+910000000275');
select tests.create_supabase_user('s27_far', 's27_far@example.test', '+910000000276');
select tests.create_supabase_user('s27_stranger', 's27_stranger@example.test', '+910000000277');

create or replace function tests.s27_signup(
  p_mobile text, p_looking jsonb, p_optin boolean, p_city text default 'Ahmedabad'
) returns void
language plpgsql
as $$
begin
  perform public.start_role_registration('tenant');
  perform public.save_linked_registration_answer('tenant', 'mobile', to_jsonb(p_mobile));
  perform public.save_linked_registration_answer('tenant', 'consent_terms', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_privacy', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_contact', 'true'::jsonb);
  perform public.save_registration_answer('tenant', 'public_name', to_jsonb('S27 ' || p_mobile), false::boolean);
  perform public.save_registration_answer('tenant', 'current_city', to_jsonb(p_city), false::boolean);
  perform public.save_registration_answer('tenant', 'date_of_birth', to_jsonb('1995-01-15'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'gender', to_jsonb('woman'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'looking_for', p_looking, false::boolean);
  perform public.save_registration_answer('tenant', 'preferred_localities', '["Bodakdev"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'search_city', to_jsonb(p_city), false::boolean);
  perform public.save_registration_answer('tenant', 'bhk_preference', '["2bhk"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'budget_max', to_jsonb(30000), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_date', to_jsonb('2027-01-15'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_flexibility', to_jsonb('flexible'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'pets', to_jsonb('none'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'household_type', to_jsonb('single'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'food', to_jsonb('veg'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'smoking', to_jsonb('no'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'drinking', to_jsonb('no'::text), false::boolean);
  if p_optin is not null then
    perform public.save_registration_answer('tenant', 'discoverable_as_flatmate', to_jsonb(p_optin), false::boolean);
  end if;
  perform public.submit_role_registration('tenant');
end;
$$;

-- Seekers. The viewer is not discoverable. "whole" wants a
-- whole home and opted in. "hidden" wants a whole home and said no. "pg" opted
-- in too but also holds an active PG owner role. "far" is in another city.
select tests.authenticate_as('s27_viewer');
set local role authenticated;
select tests.s27_signup('9000000272', '["entire_home"]'::jsonb, false);
reset role;
select tests.authenticate_as('s27_whole');
set local role authenticated;
select tests.s27_signup('9000000273', '["entire_home"]'::jsonb, true);
reset role;
select tests.authenticate_as('s27_hidden');
set local role authenticated;
select tests.s27_signup('9000000274', '["entire_home"]'::jsonb, false);
reset role;
select tests.authenticate_as('s27_pg');
set local role authenticated;
select tests.s27_signup('9000000275', '["entire_home"]'::jsonb, true);
reset role;
select tests.authenticate_as('s27_far');
set local role authenticated;
select tests.s27_signup('9000000276', '["entire_home"]'::jsonb, true, 'Pune');
reset role;

select tests.clear_authentication();
insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('s27_pg'), 'pg_owner', 'active');

-- ── 1. Roommate Finder ──────────────────────────────────────────────

select tests.authenticate_as('s27_viewer');
set local role authenticated;
select ok(
  exists (
    select 1 from jsonb_array_elements(public.list_roommate_seekers_in_city('Ahmedabad')) e
     where e ->> 'user_id' = tests.get_supabase_uid('s27_whole')::text),
  'a whole-home tenant who opted in is listed, whatever they are looking for'
);
select ok(
  not exists (
    select 1 from jsonb_array_elements(public.list_roommate_seekers_in_city('Ahmedabad')) e
     where e ->> 'user_id' = tests.get_supabase_uid('s27_hidden')::text),
  'a tenant who said no is not listed'
);
select ok(
  not exists (
    select 1 from jsonb_array_elements(public.list_roommate_seekers_in_city('Ahmedabad')) e
     where e ->> 'user_id' = tests.get_supabase_uid('s27_pg')::text),
  'a person with an active PG owner role is never listed'
);
select ok(
  not exists (
    select 1 from jsonb_array_elements(public.list_roommate_seekers_in_city('Ahmedabad')) e
     where e ->> 'user_id' = tests.get_supabase_uid('s27_far')::text),
  'a tenant in another city is not listed in this city'
);
select ok(
  not exists (
    select 1 from jsonb_array_elements(public.list_roommate_seekers_in_city('Ahmedabad')) e
     where e ->> 'user_id' = tests.get_supabase_uid('s27_viewer')::text),
  'nobody sees themselves in the finder'
);
reset role;

select tests.authenticate_as('s27_whole');
set local role authenticated;
select ok(
  not exists (
    select 1 from jsonb_array_elements(public.list_roommate_seekers_in_city('Ahmedabad')) e
     where e ->> 'user_id' = tests.get_supabase_uid('s27_whole')::text),
  'an opted-in tenant does not see themselves either'
);
reset role;

-- ── 2. Host-side score ──────────────────────────────────────────────

select tests.clear_authentication();
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status
) values
  ('27272727-2727-4727-8727-272727272701', tests.get_supabase_uid('s27_host'),
   'Bodakdev two bedroom', 'Bodakdev', 'Ahmedabad', 'apartment', 'furnished', 20000, 'published'),
  ('27272727-2727-4727-8727-272727272702', tests.get_supabase_uid('s27_host'),
   'Satellite flat', 'Satellite', 'Ahmedabad', 'apartment', 'unfurnished', 55000, 'published'),
  ('27272727-2727-4727-8727-272727272703', tests.get_supabase_uid('s27_host'),
   'Pune flat', 'Baner', 'Pune', 'apartment', 'furnished', 20000, 'published');

-- What the seeker's own flat_fit says about each home.
create temp table s27_own as
select p.id as listing_id, f.score
  from public.properties p
  cross join lateral private.flat_fit_as(
    tests.get_supabase_uid('s27_whole'), array[p.id]) f
 where p.host_user_id = tests.get_supabase_uid('s27_host');
grant select on s27_own to authenticated;

select tests.authenticate_as('s27_host');
set local role authenticated;

select is(
  (select count(*) from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_whole')])),
  1::bigint,
  'a seeker gets one row: the best of the host''s homes'
);
select is(
  (select score from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_whole')])),
  (select max(score) from s27_own
    where listing_id <> '27272727-2727-4727-8727-272727272703'),
  'the host score is the engine''s own score for the seeker''s best home'
);
select is(
  (select listing_id from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_whole')])),
  (select listing_id from s27_own
    where listing_id <> '27272727-2727-4727-8727-272727272703'
    order by score desc nulls last, listing_id limit 1),
  'the row names which home is the best match'
);
select isnt(
  (select listing_id from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_whole')])),
  '27272727-2727-4727-8727-272727272703'::uuid,
  'a home in another city than the seeker is never the match'
);
select is(
  (select listing_id from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_far')])),
  '27272727-2727-4727-8727-272727272703'::uuid,
  'a seeker in another city is scored only against the host''s homes in that city'
);
select is(
  (select count(*) from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_host')])),
  0::bigint,
  'the host is not scored against themselves'
);
select is(
  (select count(*) from public.seeker_fit_for_host(array[gen_random_uuid()])),
  0::bigint,
  'an unknown user returns nothing'
);
select is(
  (select count(*) from jsonb_object_keys(
     (select to_jsonb(s) from public.seeker_fit_for_host(
        array[tests.get_supabase_uid('s27_whole')]) s) )
    where jsonb_object_keys <> all (array[
      'user_id','score','band','estimated','misses_must','listing_id','listing_title'])),
  0::bigint,
  'the result carries no answers, only score, band and listing'
);
reset role;

-- A host with no published homes gets nothing.
select tests.authenticate_as('s27_stranger');
set local role authenticated;
select is(
  (select count(*) from public.seeker_fit_for_host(
     array[tests.get_supabase_uid('s27_whole')])),
  0::bigint,
  'a user with no published home gets no seeker scores'
);
reset role;

-- Signed out.
set local role anon;
select throws_ok(
  $$select * from public.seeker_fit_for_host(array[gen_random_uuid()])$$,
  '42501',
  NULL,
  'a signed-out caller cannot score seekers'
);
reset role;

-- flat_fit still works for the tenant: same numbers as the engine.
select tests.authenticate_as('s27_whole');
set local role authenticated;
select is(
  (select score from public.flat_fit(
     array['27272727-2727-4727-8727-272727272701']::uuid[])),
  (select score from s27_own
    where listing_id = '27272727-2727-4727-8727-272727272701'),
  'public.flat_fit gives the tenant the same score as before'
);
reset role;

select * from finish();
rollback;
