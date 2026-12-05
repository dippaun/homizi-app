-- A new account is empty, and one person cannot read another's private rows.
begin;
select no_plan();

select tests.create_supabase_user('iso_owner', 'iso_owner@example.test', '+910000000081');
select tests.create_supabase_user('iso_guest', 'iso_guest@example.test', '+910000000082');
select tests.create_supabase_user('iso_other', 'iso_other@example.test', '+910000000083');

select tests.authenticate_as('iso_guest');
set local role authenticated;

select is(
  (public.profile_activity() ->> 'match_count')::int,
  0,
  'a new account has no matches'
);
select is(
  (public.profile_activity() ->> 'saved_count')::int,
  0,
  'a new account has no saved homes'
);
select is(
  (public.profile_activity() ->> 'request_count')::int,
  0,
  'a new account has no inquiries'
);
select is(
  coalesce((public.profile_activity() ->> 'viewed_count')::int, 0),
  0,
  'a new account has no profile views'
);

reset role;
select tests.authenticate_as('iso_owner');
set local role authenticated;

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr
) values (
  'a22a22a2-a22a-422a-822a-a22a22a22a01',
  tests.get_supabase_uid('iso_owner'),
  'Isolation flat',
  'Navrangpura',
  'Ahmedabad',
  'apartment',
  'furnished',
  12000
);
insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
values
  ('a22a22a2-a22a-422a-822a-a22a22a22a01', 'iso/1.jpg', 0, 'living'),
  ('a22a22a2-a22a-422a-822a-a22a22a22a01', 'iso/2.jpg', 1, 'bedroom'),
  ('a22a22a2-a22a-422a-822a-a22a22a22a01', 'iso/3.jpg', 2, 'kitchen');
select ok(
select public.save_listing_verification_docs(
  auth.uid()::text || '/testdoc-id.jpg',
  auth.uid()::text || '/testdoc-own.jpg'
);
  (public.publish_listing('a22a22a2-a22a-422a-822a-a22a22a22a01'::uuid) ->> 'ok')::boolean,
  'the owner publishes their own listing'
);

update public.profiles
set display_name = 'Owner Nair'
where user_id = tests.get_supabase_uid('iso_owner');

reset role;
select tests.authenticate_as('iso_guest');
set local role authenticated;

update public.profiles
set display_name = 'Guest Shah'
where user_id = tests.get_supabase_uid('iso_guest');

select is(
  (public.record_listing_view('a22a22a2-a22a-422a-822a-a22a22a22a01'::uuid) ->> 'recorded')::boolean,
  true,
  'another person viewing the listing is recorded'
);

insert into public.listing_requirements (
  id, user_id, city, localities, budget_min_inr, budget_max_inr
) values (
  'a22a22a2-a22a-422a-822a-a22a22a22a02',
  tests.get_supabase_uid('iso_guest'),
  'Ahmedabad',
  array['Navrangpura'],
  8000,
  15000
);
select ok(
  (public.publish_requirement('a22a22a2-a22a-422a-822a-a22a22a22a02'::uuid) ->> 'ok')::boolean,
  'the guest publishes their own brief'
);

select is(
  (public.create_interest(
    'property',
    'a22a22a2-a22a-422a-822a-a22a22a22a01',
    'like'
  ) -> 'match' ->> 'error'),
  'no_reciprocal',
  'one like does not create a match'
);

reset role;
select tests.authenticate_as('iso_owner');
set local role authenticated;

select is(
  (
    select (item ->> 'views')::int
    from jsonb_array_elements(public.list_my_listings() -> 'listings') item
    where item ->> 'id' = 'a22a22a2-a22a-422a-822a-a22a22a22a01'
  ),
  1,
  'the owner sees one real view'
);
select is(
  (
    select count(*)::int
    from jsonb_array_elements(public.listing_viewers('a22a22a2-a22a-422a-822a-a22a22a22a01'::uuid) -> 'viewers') v
    where v ->> 'user_id' = tests.get_supabase_uid('iso_guest')::text
      and v ->> 'display_name' = 'Guest Shah'
  ),
  1,
  'the owner sees the real viewer'
);
select is(
  (
    select count(*)::int
    from jsonb_array_elements(
      public.list_property_interests('a22a22a2-a22a-422a-822a-a22a22a22a01'::uuid) -> 'tenants'
    ) t
    where t ->> 'user_id' = tests.get_supabase_uid('iso_guest')::text
  ),
  1,
  'the owner sees the incoming like'
);

select is(
  (public.create_interest(
    'user',
    tests.get_supabase_uid('iso_guest'),
    'like'
  ) -> 'match' ->> 'ok')::boolean,
  true,
  'the return like creates one match'
);

select is(
  (public.profile_activity() ->> 'match_count')::int,
  1,
  'the owner match count is only their own match'
);
select is(
  (public.profile_activity() ->> 'request_count')::int,
  1,
  'the owner inquiry count is the one incoming like'
);

reset role;
select tests.authenticate_as('iso_guest');
set local role authenticated;
select is(
  (public.profile_activity() ->> 'match_count')::int,
  1,
  'the guest match count is the same pair'
);

reset role;
select tests.authenticate_as('iso_owner');
set local role authenticated;
select ok(
  (public.open_conversation((
    select id from public.matches
    where participant_a = least(tests.get_supabase_uid('iso_owner'), tests.get_supabase_uid('iso_guest'))
      and participant_b = greatest(tests.get_supabase_uid('iso_owner'), tests.get_supabase_uid('iso_guest'))
  )) ->> 'ok')::boolean,
  'the owner opens the thread'
);

create temp table iso_thread (id uuid);
insert into iso_thread (id)
select (public.open_conversation((
  select id from public.matches
  where participant_a = least(tests.get_supabase_uid('iso_owner'), tests.get_supabase_uid('iso_guest'))
    and participant_b = greatest(tests.get_supabase_uid('iso_owner'), tests.get_supabase_uid('iso_guest'))
)) ->> 'conversation_id')::uuid;

select is(
  (public.send_message((select id from iso_thread), 'Hello from the owner') ->> 'ok')::boolean,
  true,
  'the owner sends a message'
);

reset role;
select tests.authenticate_as('iso_guest');
set local role authenticated;

select is(
  (
    select body
    from public.messages
    where conversation_id = (select id from iso_thread)
  ),
  'Hello from the owner',
  'the guest receives the message'
);
select is(
  (public.send_message((select id from iso_thread), 'Hello from the guest') ->> 'ok')::boolean,
  true,
  'the guest replies'
);

reset role;
select tests.authenticate_as('iso_owner');
set local role authenticated;
select is(
  (
    select count(*)::int
    from public.messages
    where conversation_id = (select id from iso_thread)
      and body = 'Hello from the guest'
  ),
  1,
  'the owner receives the reply'
);

reset role;
select tests.authenticate_as('iso_other');
set local role authenticated;

select is(
  (select count(*)::int from public.messages),
  0,
  'a third account cannot read the thread'
);
select is(
  (select count(*)::int from public.matches),
  0,
  'a third account cannot read the match'
);
select is(
  (select count(*)::int from public.listing_views),
  0,
  'a third account cannot read the view row'
);
select is(
  (public.listing_viewers('a22a22a2-a22a-422a-822a-a22a22a22a01'::uuid) ->> 'error'),
  'not_owner',
  'a third account cannot list the viewers'
);
select is(
  (public.profile_activity() ->> 'match_count')::int,
  0,
  'a third account still has no matches'
);

select is(
  (select count(*)::int from public.role_tenant),
  0,
  'role rows are not readable across accounts'
);

select * from finish();
rollback;
