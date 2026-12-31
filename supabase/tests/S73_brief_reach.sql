-- The home brief's "owners and brokers match" count.
-- Migration: 20261231120000_brief_reach.sql
begin;
select plan(6);

select tests.create_supabase_user('s73_host', 's73_host@example.test', '+910000000731');
select tests.create_supabase_user('s73_broker', 's73_broker@example.test', '+910000000732');
select tests.create_supabase_user('s73_tenant', 's73_tenant@example.test', '+910000000733');

-- A live flat in a made-up locality (real ones get their city fixed) at ₹26,000, added before anyone signs in (the
-- publish guard runs for signed-in roles).
insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status, address_visibility)
values
  ('73737373-7373-4373-8373-737373737301', tests.get_supabase_uid('s73_host'),
   'Testpur flat', 'Testpur Nagar', 'Testpur', 'apartment', 'furnished', 26000,
   'published', 'locality_only');

-- An active broker who works in Testpur Nagar, Testpur (a city only this test uses).
insert into public.role_broker (user_id, operating_cities, operating_localities)
values (tests.get_supabase_uid('s73_broker'), array['Testpur'], array['Testpur Nagar'])
on conflict (user_id) do update
  set operating_cities = excluded.operating_cities,
      operating_localities = excluded.operating_localities;
insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('s73_broker'), 'broker'::public.registration_role,
        'active'::public.role_registration_status)
on conflict (user_id, role) do update set status = excluded.status;

select has_function('public', 'brief_reach',
  array['text', 'text[]', 'text[]', 'integer', 'integer'],
  'brief_reach exists');

select tests.authenticate_as('s73_tenant');
set local role authenticated;
select results_eq(
  $$ select matching, total from public.brief_reach('Testpur', array['Testpur Nagar'], array['apartment'], 10000, 30000) $$,
  $$ values (2, 2) $$,
  'the owner and the broker both match a Testpur Nagar flat brief');
select results_eq(
  $$ select matching, total from public.brief_reach('testpur', array['Testpur Nagar'], array['apartment'], 10000, 20000) $$,
  $$ values (1, 2) $$,
  'a home over the budget does not match; the broker still does');
select results_eq(
  $$ select matching, total from public.brief_reach('Testpur', array['Testpur Baug'], '{}'::text[], null, null) $$,
  $$ values (0, 2) $$,
  'nobody matches an area they do not cover');
select results_eq(
  $$ select matching, total from public.brief_reach('Elsewhere', '{}'::text[], '{}'::text[], null, null) $$,
  $$ values (0, 0) $$,
  'no owners or brokers in another city');
reset role;

select tests.authenticate_as('s73_host');
set local role authenticated;
select results_eq(
  $$ select matching, total from public.brief_reach('Testpur', array['Testpur Nagar'], '{}'::text[], null, null) $$,
  $$ values (1, 1) $$,
  'a person''s own home is not counted');
reset role;

select * from finish();
rollback;
