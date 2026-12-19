-- Virtual Homi House: create with a code, join, beds, pins, listing.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

select tests.create_supabase_user('s48_owner', 's48_owner@example.test', '+910000000481');
select tests.create_supabase_user('s48_mate', 's48_mate@example.test', '+910000000482');
select tests.create_supabase_user('s48_seeker', 's48_seeker@example.test', '+910000000483');
select tests.create_supabase_user('s48_far', 's48_far@example.test', '+910000000484');

select tests.authenticate_as('s48_owner');
create temp table s48 as
select public.create_homi_house('Kothrud flat', '2bhk', 'Pune', 'Kothrud', 9000) h;
grant select on s48 to authenticated, anon;
-- New houses start hidden (20261219120000); the owner shows this one.
select public.homi_set_listed((select (h ->> 'id')::uuid from s48), true);

select is((select jsonb_array_length(h -> 'rooms') from s48), 5, '2 BHK plan: 2 bedrooms, hall, kitchen, bathroom');
select is((select (h ->> 'beds_total')::int from s48), 2, 'one bed per bedroom to start');
select is((select (h ->> 'beds_open')::int from s48), 1, 'the maker takes the first bed');
select matches((select h ->> 'join_code' from s48), '^[A-HJ-NP-Z2-9]{6}$', 'a 6-character code is made');
select is((select h -> 'rooms' -> 0 -> 'beds' -> 0 -> 'occupant' ->> 'user_id' from s48),
  tests.get_supabase_uid('s48_owner')::text, 'the maker''s pin is on Bedroom 1');
select throws_ok($$select public.create_homi_house('Second', '1bhk', 'Pune')$$,
  '23505', 'You are already in a Homi House. Leave it first.', 'one house per person');

-- Owner adds a second bed to Bedroom 1.
select ok((select (public.homi_add_bed((select (h -> 'rooms' -> 0 ->> 'id')::uuid from s48)) ->> 'beds_total')::int = 3),
  'the owner adds a bed to a bedroom');
select throws_ok(format('select public.homi_add_bed(%L::uuid)', (select h -> 'rooms' -> 3 ->> 'id' from s48)),
  '22023', 'Beds go in a bedroom or the hall.', 'no beds in the kitchen');

-- A flatmate joins with the code and takes a bed.
select tests.authenticate_as('s48_mate');
select throws_ok($$select public.join_homi_house('ZZZZZZ')$$, 'P0002', null, 'a wrong code is refused');
select ok((select public.join_homi_house(lower((select h ->> 'join_code' from s48))) ->> 'id' is not null),
  'the code works in lower case too');
create temp table s48_beds as
select (b ->> 'id')::uuid id, (r ->> 'position')::int room, (b ->> 'position')::int pos
  from jsonb_array_elements(public.my_homi_house() -> 'rooms') r, jsonb_array_elements(r -> 'beds') b;
grant select on s48_beds to authenticated;
select throws_ok(format('select public.homi_take_bed(%L::uuid)', (select id from s48_beds where room = 1 and pos = 1)),
  '23505', 'This bed is taken.', 'a taken bed cannot be taken');
select is((public.homi_take_bed((select id from s48_beds where room = 1 and pos = 2)) ->> 'beds_open')::int, 1,
  'the flatmate takes the second bed in Bedroom 1');
select throws_ok(format('select public.homi_add_bed(%L::uuid)', (select (h -> 'rooms' -> 1 ->> 'id') from s48)),
  '42501', null, 'only the owner changes the beds');

-- Someone looking for a room in Pune sees the house, its pins, no code.
select tests.authenticate_as('s48_seeker');
select is(jsonb_array_length(public.list_open_homi_houses('pune')), 1, 'a Pune seeker sees the house with an open bed');
select is(public.list_open_homi_houses('Pune') -> 0 ->> 'join_code', null, 'the code is never shown outside the house');
select is((public.list_open_homi_houses('Pune') -> 0 ->> 'beds_open')::int, 1, 'one bed is open');
select is(jsonb_array_length(public.list_open_homi_houses('Mumbai')), 0, 'another city does not see it');
set local role authenticated;
select is((select count(*)::int from public.homi_houses), 0, 'tables are not readable outside the house');
reset role;

-- The owner hides it; leaving deletes the house.
select tests.authenticate_as('s48_owner');
select is(public.homi_set_listed((select (h ->> 'id')::uuid from s48), false) ->> 'is_listed', 'false', 'the owner can hide the house');
select public.leave_homi_house((select (h ->> 'id')::uuid from s48));
select is(public.my_homi_house(), null, 'the owner leaving removes the house');

select * from finish();
rollback;
