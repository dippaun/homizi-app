-- Listing real data: bathrooms and PG room/bed counts follow the wizard's
-- feature rows, views are counted per day, and the owner's stats carry
-- daily saves and interests and last week's views.
begin;
select plan(14);

select tests.create_supabase_user('s63_owner', 's63_owner@example.test', '+910000000631');
select tests.create_supabase_user('s63_tenant', 's63_tenant@example.test', '+910000000632');
select tests.create_supabase_user('s63_other', 's63_other@example.test', '+910000000633');

select has_column('public', 'properties', 'bathrooms', 'properties has bathrooms');
select has_column('public', 'properties', 'pg_room_count', 'properties has pg_room_count');
select has_column('public', 'properties', 'pg_beds_per_room', 'properties has pg_beds_per_room');
select has_table('public', 'listing_view_daily', 'listing_view_daily exists');

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing,
  rent_inr, status, published_at
) values (
  '63636363-6363-4636-8636-636363636301', tests.get_supabase_uid('s63_owner'),
  '2 BHK in Kharadi', 'Kharadi', 'Pune', 'apartment', 'semi_furnished',
  26000, 'published', now()
), (
  '63636363-6363-4636-8636-636363636302', tests.get_supabase_uid('s63_owner'),
  'Sai Comfort PG 2', 'Kharadi', 'Pune', 'pg', 'furnished',
  9000, 'draft', null
);

select tests.authenticate_as('s63_owner');
set local role authenticated;

insert into public.property_features (property_id, feature_key, value) values
  ('63636363-6363-4636-8636-636363636301', 'wizard:baths', '2'),
  ('63636363-6363-4636-8636-636363636302', 'wizard:pg',
   '{"single":"12000","rooms":"6","beds_per_room":"3"}');

reset role;

select is(
  (select bathrooms::int from public.properties where id = '63636363-6363-4636-8636-636363636301'),
  2, 'the wizard''s bathrooms answer fills the column');
select is(
  (select pg_room_count::int from public.properties where id = '63636363-6363-4636-8636-636363636302'),
  6, 'the PG room count fills the column');
select is(
  (select pg_beds_per_room::int from public.properties where id = '63636363-6363-4636-8636-636363636302'),
  3, 'the PG beds per room fill the column');

update public.property_features set value = 'not json'
 where property_id = '63636363-6363-4636-8636-636363636302' and feature_key = 'wizard:pg';
select is(
  (select pg_room_count from public.properties where id = '63636363-6363-4636-8636-636363636302'),
  null, 'broken PG JSON clears the count instead of failing');

-- Two opens by one tenant on one day: one viewer, two opens.
select tests.authenticate_as('s63_tenant');
set local role authenticated;
select public.record_listing_view('63636363-6363-4636-8636-636363636301');
select public.record_listing_view('63636363-6363-4636-8636-636363636301');
select is((select count(*)::int from public.listing_view_daily), 0,
  'a viewer cannot read the daily counts');
reset role;
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s63_tenant'), 'property', '63636363-6363-4636-8636-636363636301', 'like');

select is(
  (select viewers || '/' || opens from public.listing_view_daily
    where property_id = '63636363-6363-4636-8636-636363636301' and viewed_on = current_date),
  '1/2', 'the day counts one viewer and two opens');

select tests.authenticate_as('s63_owner');
set local role authenticated;
select is((select count(*)::int from public.listing_view_daily), 1,
  'the owner reads their daily counts');
select is(
  ((public.get_my_listing_stats('63636363-6363-4636-8636-636363636301') -> 'days') -> 29 ->> 'interests')::int,
  1, 'today''s row carries the new interest');
select ok(
  (public.get_my_listing_stats('63636363-6363-4636-8636-636363636301')) ? 'prev_views_7',
  'stats carry last week''s views');
reset role;

select tests.authenticate_as('s63_other');
set local role authenticated;
select is(
  (public.get_my_listing_stats('63636363-6363-4636-8636-636363636301')) ->> 'error',
  'not_owner', 'another account gets no stats');
reset role;

select * from finish();
rollback;
