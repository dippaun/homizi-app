-- seekers_for_my_listings returns the seeker's user id:
-- tests supabase/migrations/20261218120000_seekers_for_my_listings_user_id.sql.
-- The broker's "Message" opens a chat with that person. Still no phone or
-- email, and still not callable by anon.
begin;
create extension if not exists pgtap;
select plan(6);

select tests.create_supabase_user(
  's52_seeker',
  's52_seeker@example.test',
  '+919800005201'
);
select tests.create_supabase_user(
  's52_broker',
  's52_broker@example.test',
  '+919800005202'
);

select tests.authenticate_as('s52_seeker');
set local role authenticated;

update public.profiles
set display_name = 'Kavya Reddy'
where user_id = auth.uid();

insert into public.listing_requirements (
  id,
  user_id,
  city,
  localities,
  budget_min_inr,
  budget_max_inr,
  room_type,
  furnishing,
  about_me,
  discoverable,
  seeker_kind
) values (
  'b5252301-0000-4000-8000-000000000001',
  auth.uid(),
  'Bengaluru',
  array['HSR Layout'],
  18000,
  30000,
  array['2bhk'],
  array['semi_furnished'],
  'Working at a startup near HSR. Looking for a 2 BHK.',
  true,
  'tenant'
);

select is(
  public.publish_requirement('b5252301-0000-4000-8000-000000000001') ->> 'ok',
  'true',
  'the seeker publishes their brief'
);

reset role;
select tests.authenticate_as('s52_broker');
set local role authenticated;

insert into public.properties (
  id,
  host_user_id,
  title,
  locality,
  city,
  property_type,
  furnishing,
  rent_inr,
  listed_by,
  brokerage_terms
) values (
  'b5252101-0000-4000-8000-000000000001',
  auth.uid(),
  '2 BHK in HSR Layout',
  'HSR Layout',
  'Bengaluru',
  'apartment',
  'semi_furnished',
  26000,
  'broker',
  'One month rent, paid when the agreement is signed'
);

-- Only published homes are matched (20261219120000), so the home goes live.
reset role;
select tests.clear_authentication();
update public.properties set status = 'published'
where id = 'b5252101-0000-4000-8000-000000000001';
select tests.authenticate_as('s52_broker');
set local role authenticated;

select is(
  (
    select count(*)
    from public.seekers_for_my_listings()
    where requirement_id = 'b5252301-0000-4000-8000-000000000001'
  ),
  1::bigint,
  'the broker sees the opted-in brief'
);

select is(
  (
    select seeker_user_id
    from public.seekers_for_my_listings()
    where requirement_id = 'b5252301-0000-4000-8000-000000000001'
  ),
  tests.get_supabase_uid('s52_seeker'),
  'the brief carries the seeker''s user id, not the requirement id'
);

reset role;

select ok(
  not exists (
    select 1
    from pg_proc as proc
    join pg_namespace as ns on ns.oid = proc.pronamespace
    where ns.nspname = 'public'
      and proc.proname = 'seekers_for_my_listings'
      and pg_get_function_result(proc.oid) ~* 'email|phone'
  ),
  'seekers_for_my_listings still returns no email or phone'
);

select ok(
  not has_function_privilege(
    'anon',
    'public.seekers_for_my_listings()',
    'execute'
  ),
  'anon cannot call seekers_for_my_listings'
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.seekers_for_my_listings()',
    'execute'
  ),
  'signed-in people can call seekers_for_my_listings'
);

select * from finish();
rollback;
