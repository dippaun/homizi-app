-- Deep's sign-up edits: city from location, WhatsApp for everyone,
-- "Rent up to", and no flat questions for a flatmate-only seeker.
begin;
select no_plan();

select tests.create_supabase_user('s34_home', 's34_home@example.test', '+910000000341');
select tests.create_supabase_user('s34_mate', 's34_mate@example.test', '+910000000342');
select tests.create_supabase_user('s34_owner', 's34_owner@example.test', '+910000000343');

create or replace function tests.s34_keys(p_role public.registration_role)
returns text[]
language sql
as $$
  select coalesce(array_agg(f ->> 'key'), '{}')
    from jsonb_array_elements(public.get_registration_plan(p_role) -> 'steps') s,
         jsonb_array_elements(s -> 'fields') f;
$$;

-- City comes from the location: saved for the account and the search.
select tests.authenticate_as('s34_home');
set local role authenticated;
select lives_ok(
  $$ select public.save_my_location_city('Ahmedabad', 'tenant') $$,
  'the city from the location saves'
);
select is(
  (select current_city from public.account_identity where user_id = auth.uid()),
  'Ahmedabad',
  'the account city is set'
);
select is(
  (select search_city from public.role_tenant where user_id = auth.uid()),
  'Ahmedabad',
  'the tenant search city is set'
);
select throws_ok(
  $$ select public.save_my_location_city('  ', 'tenant') $$,
  '22023',
  null,
  'an empty city is refused'
);
select ok(
  not (tests.s34_keys('tenant') && array['current_city', 'search_city']),
  'no city question is asked'
);
select ok(
  'whatsapp_opt_in' = any (tests.s34_keys('tenant')),
  'WhatsApp updates are asked of a tenant'
);
select throws_ok(
  $$ select public.save_registration_answer('tenant', 'budget_min', to_jsonb(10000), false) $$,
  '22023',
  null,
  'the minimum rent is no longer asked'
);

-- A home seeker still gets the flat questions, with one rent question.
select public.save_registration_answer('tenant', 'looking_for', '["entire_home"]'::jsonb, false);
select ok(
  tests.s34_keys('tenant') @> array['preferred_localities', 'budget_max', 'move_in_date',
    'household_type', 'pets', 'office', 'wanted_amenities', 'parking_pref'],
  'a home seeker is asked the flat questions'
);
select is(
  (select label from public.registration_fields where field_key = 'budget_max'),
  'Rent up to (₹)',
  'one rent question: Rent up to'
);
reset role;

-- A flatmate-only seeker skips every flat question.
select tests.authenticate_as('s34_mate');
set local role authenticated;
select public.save_my_location_city('Pune', 'tenant');
select public.save_registration_answer('tenant', 'looking_for', '["flatmate"]'::jsonb, false);
select ok(
  not (tests.s34_keys('tenant') && array['looking_for', 'preferred_localities', 'wanted_amenities',
    'parking_pref', 'budget_max', 'move_in_date', 'move_in_flexibility', 'household_type',
    'pets', 'office', 'commute_mode', 'commute_max_minutes', 'mate_age_min', 'mate_age_max',
    'agreement_permits_sharing']),
  'a flatmate is not asked flat questions'
);
select ok(
  tests.s34_keys('tenant') @> array['has_place_to_share', 'food', 'discoverable_as_flatmate', 'mate_gender'],
  'a flatmate still gets the lifestyle and flatmate questions'
);
select throws_ok(
  $$ select public.save_registration_answer('tenant', 'budget_max', to_jsonb(20000), false) $$,
  '22023',
  null,
  'a flatmate cannot be made to answer the rent'
);
reset role;

-- Owners are asked WhatsApp updates too.
select tests.authenticate_as('s34_owner');
set local role authenticated;
select ok(
  'whatsapp_opt_in' = any (tests.s34_keys('owner')),
  'WhatsApp updates are asked of an owner'
);
reset role;

-- Nobody signed out can set a city.
set local role anon;
select throws_ok(
  $$ select public.save_my_location_city('Ahmedabad', null) $$,
  '42501',
  null,
  'signed-out callers cannot save a city'
);
reset role;

select * from finish();
rollback;
