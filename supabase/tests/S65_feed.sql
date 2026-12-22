-- Recently viewed keeps the time of the last open and how many opens.
-- Migration: 20261223050000_feed_viewed_times.sql
begin;
select plan(11);

select tests.create_supabase_user('s65_host', 's65_host@example.test', '+910000000651');
select tests.create_supabase_user('s65_tenant', 's65_tenant@example.test', '+910000000652');
select tests.create_supabase_user('s65_other', 's65_other@example.test', '+910000000653');

insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status, address_visibility)
values
  ('65656565-6565-4565-8565-656565656501', tests.get_supabase_uid('s65_host'),
   'Kharadi flat', 'Kharadi', 'Pune', 'apartment', 'furnished', 26000,
   'published', 'locality_only'),
  ('65656565-6565-4565-8565-656565656502', tests.get_supabase_uid('s65_host'),
   'Baner flat', 'Baner', 'Pune', 'apartment', 'furnished', 21000,
   'published', 'locality_only');

-- Homes for the saved search check below, added before anyone signs in
-- (the publish guard runs for signed-in roles).
insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status, address_visibility,
                               published_at, published_until)
values
  ('65656565-6565-4565-8565-656565656511', tests.get_supabase_uid('s65_host'),
   'Viman flat', 'Viman Nagar', 'Pune', 'apartment', 'furnished', 20000,
   'published', 'locality_only', now(), null),
  ('65656565-6565-4565-8565-656565656512', tests.get_supabase_uid('s65_host'),
   'Viman old flat', 'Viman Nagar', 'Pune', 'apartment', 'furnished', 20000,
   'published', 'locality_only', now(), now() - interval '1 hour'),
  ('65656565-6565-4565-8565-656565656513', tests.get_supabase_uid('s65_tenant'),
   'My own Viman flat', 'Viman Nagar', 'Pune', 'apartment', 'furnished', 20000,
   'published', 'locality_only', now(), null);
insert into public.saved_searches (id, user_id, label, city, locality, filters, last_checked_at)
values ('65656565-6565-4565-8565-656565656521', tests.get_supabase_uid('s65_tenant'),
        'Viman Nagar', 'Pune', 'Viman Nagar', '{}'::jsonb, now() - interval '1 day');

select has_column('public', 'listing_views', 'last_viewed_at', 'listing_views has last_viewed_at');
select has_column('public', 'listing_views', 'view_count', 'listing_views has view_count');

-- A view from before the migration: a day with no known time.
insert into public.listing_views (viewer_id, property_id, viewed_on, last_viewed_at, view_count)
values (tests.get_supabase_uid('s65_tenant'), '65656565-6565-4565-8565-656565656502',
        current_date - 3, null, 1);

select tests.authenticate_as('s65_tenant');
set local role authenticated;
select is(
  public.record_listing_view('65656565-6565-4565-8565-656565656501') ->> 'recorded',
  'true', 'the first open is recorded');
select public.record_listing_view('65656565-6565-4565-8565-656565656501');
select is(
  (select views from public.my_recently_viewed()
   where property_id = '65656565-6565-4565-8565-656565656501'),
  2, 'two opens the same day count as 2 views');
select ok(
  (select last_viewed_at is not null from public.my_recently_viewed()
   where property_id = '65656565-6565-4565-8565-656565656501'),
  'a new open keeps its time');
select ok(
  (select last_viewed_at is null from public.my_recently_viewed()
   where property_id = '65656565-6565-4565-8565-656565656502'),
  'an old row with no time stays without a time');
select is(
  (select property_id::text from public.my_recently_viewed() limit 1),
  '65656565-6565-4565-8565-656565656501', 'the newest view comes first');
reset role;

select is(
  (select count(*)::integer from public.listing_views
   where viewer_id = tests.get_supabase_uid('s65_tenant')
     and property_id = '65656565-6565-4565-8565-656565656501'),
  1, 'still one row per home per day');

select tests.authenticate_as('s65_other');
set local role authenticated;
select is(
  (select count(*)::integer from public.my_recently_viewed()),
  0, 'another person sees none of the tenant''s views');
reset role;

select tests.authenticate_as('s65_host');
set local role authenticated;
select is(
  public.record_listing_view('65656565-6565-4565-8565-656565656501') ->> 'recorded',
  'false', 'a host opening their own home is not recorded');
reset role;

-- Saved search "new homes": own and expired homes do not count.
select tests.authenticate_as('s65_tenant');
set local role authenticated;
select is(
  public.saved_search_new_count('65656565-6565-4565-8565-656565656521'),
  1, 'only the live home of someone else counts as new');
reset role;

select * from finish();
rollback;
