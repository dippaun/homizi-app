-- Sign-up edits (12 Dec 2026): the city comes from the phone's location,
-- one rent question, WhatsApp asked of every role, and the flat questions
-- hidden for someone who only looks for a flatmate.
begin;
select no_plan();

select tests.create_supabase_user('s34_tenant', 's34_tenant@example.test', '+910000000341');
select tests.create_supabase_user('s34_mate', 's34_mate@example.test', '+910000000342');
select tests.create_supabase_user('s34_both', 's34_both@example.test', '+910000000343');
select tests.create_supabase_user('s34_owner', 's34_owner@example.test', '+910000000344');

create or replace function tests.s34_keys(p_role public.registration_role)
returns text[]
language sql
as $$
  select coalesce(array_agg(f ->> 'key'), '{}')
    from jsonb_array_elements(public.get_registration_plan(p_role) -> 'steps') s,
         jsonb_array_elements(s -> 'fields') f;
$$;

-- Not signed in and anon callers cannot save a city.
select ok(
  not has_function_privilege('anon', 'public.save_my_location_city(text, public.registration_role)', 'execute'),
  'anon cannot call save_my_location_city'
);
select ok(
  has_function_privilege('authenticated', 'public.save_my_location_city(text, public.registration_role)', 'execute'),
  'a signed-in account can call save_my_location_city'
);

-- Tenant who has not answered "looking for": every flat question is asked,
-- the two city questions and the dropped ones are not.
select tests.authenticate_as('s34_tenant');
set local role authenticated;
select public.start_role_registration('tenant');
select ok(
  not (tests.s34_keys('tenant') && array['current_city', 'search_city', 'budget_min', 'agreement_permits_sharing']),
  'the tenant plan no longer asks the two cities, minimum rent or the agreement question'
);
select ok(
  tests.s34_keys('tenant') @> array['looking_for', 'preferred_localities', 'budget_max', 'move_in_date',
                                    'household_type', 'pets', 'parking_pref', 'wanted_amenities'],
  'a tenant who has not said what they look for still sees every flat question'
);
select is(
  (select f ->> 'label'
     from jsonb_array_elements(public.get_registration_plan('tenant') -> 'steps') s,
          jsonb_array_elements(s -> 'fields') f
    where f ->> 'key' = 'budget_max'),
  'Rent up to (₹)',
  'the one rent question reads "Rent up to (₹)"'
);
select throws_ok(
  $q$select public.save_registration_answer('tenant', 'current_city', to_jsonb('Pune'::text), false::boolean)$q$,
  '22023', 'This question is not asked for tenant',
  'the city you live in can no longer be answered as a question'
);
select throws_ok(
  $q$select public.save_my_location_city('   ', 'tenant')$q$,
  '22023', 'A city name is needed',
  'a blank city is refused'
);

-- The location saves the city for the account, once, for the tenant search city too.
select public.save_my_location_city('Ahmedabad', 'tenant');
select is(
  (select current_city from public.account_identity where user_id = tests.get_supabase_uid('s34_tenant')),
  'Ahmedabad',
  'the location city is saved as the city they live in'
);
select is(
  (select search_city from public.role_tenant where user_id = tests.get_supabase_uid('s34_tenant')),
  'Ahmedabad',
  'an empty search city takes the location city'
);
select public.save_my_location_city('Surat', 'tenant');
select is(
  (select current_city from public.account_identity where user_id = tests.get_supabase_uid('s34_tenant')),
  'Surat',
  'a new location replaces the city they live in'
);
select is(
  (select search_city from public.role_tenant where user_id = tests.get_supabase_uid('s34_tenant')),
  'Ahmedabad',
  'a search city that is already set is not overwritten'
);

-- Looking for a home keeps the flat questions.
select public.save_registration_answer('tenant', 'looking_for', '["entire_home"]'::jsonb, false::boolean);
select ok(
  tests.s34_keys('tenant') @> array['preferred_localities', 'budget_max', 'move_in_date', 'household_type', 'pets'],
  'looking for a home keeps the flat questions'
);
select public.save_registration_answer('tenant', 'looking_for', '["flatmate", "entire_home"]'::jsonb, false::boolean);
select ok(
  tests.s34_keys('tenant') @> array['looking_for', 'preferred_localities', 'budget_max', 'pets'],
  'a flatmate plus a home keeps the flat questions'
);
reset role;

-- Flatmate only: the flat questions are hidden, the flatmate ones stay.
select tests.authenticate_as('s34_mate');
set local role authenticated;
select public.start_role_registration('tenant');
select public.save_registration_answer('tenant', 'looking_for', '["flatmate"]'::jsonb, false::boolean);
select ok(
  not (tests.s34_keys('tenant') && array[
    'looking_for', 'preferred_localities', 'wanted_amenities', 'parking_pref', 'budget_max',
    'move_in_date', 'move_in_flexibility', 'household_type', 'pets',
    'office', 'commute_mode', 'commute_max_minutes', 'mate_age_min', 'mate_age_max']),
  'a flatmate-only seeker is not asked any of the flat questions'
);
select ok(
  tests.s34_keys('tenant') @> array['mobile', 'whatsapp_opt_in', 'public_name', 'food', 'smoking', 'mate_gender', 'has_place_to_share'],
  'a flatmate-only seeker still answers account, lifestyle and flatmate questions'
);
select throws_ok(
  $q$select public.save_registration_answer('tenant', 'budget_max', to_jsonb(15000), false::boolean)$q$,
  '22023', 'This question does not apply to your answers',
  'a hidden flat question cannot be answered'
);
reset role;

-- Flatmate plus a pg or room is still a home search.
select tests.authenticate_as('s34_both');
set local role authenticated;
select public.start_role_registration('tenant');
select public.save_registration_answer('tenant', 'looking_for', '["flatmate", "pg"]'::jsonb, false::boolean);
select ok(
  tests.s34_keys('tenant') @> array['looking_for', 'budget_max', 'pets'],
  'a flatmate plus a PG is not flatmate-only'
);
reset role;

-- WhatsApp updates are optional and asked of every role.
select tests.authenticate_as('s34_owner');
set local role authenticated;
select ok(
  tests.s34_keys('owner') @> array['whatsapp_opt_in']
    and tests.s34_keys('pg_owner') @> array['whatsapp_opt_in']
    and tests.s34_keys('broker') @> array['whatsapp_opt_in']
    and tests.s34_keys('tenant') @> array['whatsapp_opt_in'],
  'the WhatsApp question is asked of every role'
);
select ok(
  not (tests.s34_keys('owner') && array['current_city', 'search_city']),
  'no role is asked for a city'
);
select is(
  (select count(*)::int from public.registration_fields
    where field_key = 'whatsapp_opt_in' and required_for = '{}'),
  1,
  'the WhatsApp question is optional'
);
reset role;

select * from finish();
rollback;
