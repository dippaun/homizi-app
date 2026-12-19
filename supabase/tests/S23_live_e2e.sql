-- Live E2E: no invented answers, listing viewers, like-back, same-city seekers.
begin;
select no_plan();

select tests.create_supabase_user('e2e_owner', 'e2e_owner@example.test', '+910000000091');
select tests.create_supabase_user('e2e_tenant', 'e2e_tenant@example.test', '+910000000092');
select tests.create_supabase_user('e2e_other', 'e2e_other@example.test', '+910000000093');
select tests.create_supabase_user('e2e_far', 'e2e_far@example.test', '+910000000094');

-- 2. A new account stores nothing the person did not answer.
-- Same call the app makes: signed in, start_role_registration.
select tests.authenticate_as('e2e_owner');
set local role authenticated;
select public.start_role_registration('owner');

reset role;
select is(
  (select food from public.role_tenant_lifestyle where user_id = tests.get_supabase_uid('e2e_owner')),
  null,
  'a new owner has no food answer'
);
select is(
  (select smoking from public.role_tenant_lifestyle where user_id = tests.get_supabase_uid('e2e_owner')),
  null,
  'a new owner has no smoking answer'
);

select tests.authenticate_as('e2e_owner');
set local role authenticated;
select ok(
  position('owner_match' in public.get_registration_plan('owner')::text) = 0,
  'sign-up does not ask accurate matching'
);
select ok(
  jsonb_array_length(public.get_registration_plan('owner') -> 'steps') > 0,
  'the owner sign-up plan has questions'
);
select ok(
  position('"step": "basic"' in public.get_registration_plan('owner')::text) > 0,
  'the owner sign-up plan asks the basic step'
);
select ok(
  jsonb_array_length(public.get_registration_plan('pg_owner') -> 'steps') > 0,
  'the PG owner sign-up plan has questions'
);
select ok(
  jsonb_array_length(public.get_registration_plan('broker') -> 'steps') > 0,
  'the broker sign-up plan has questions'
);
select ok(
  jsonb_array_length(public.get_registration_plan('tenant') -> 'steps') > 0,
  'the tenant sign-up plan has questions'
);
select ok(
  position('"step": "tenant_search"' in public.get_registration_plan('tenant')::text) > 0,
  'the tenant sign-up plan asks the search step'
);
select ok(
  position('owner_accurate_matching' in public.get_registration_plan('owner', true)::text) > 0,
  'accurate matching is asked after a listing is posted'
);
select ok(
  position('"key": "food"' in public.get_registration_plan('owner')::text) = 0,
  'an owner is not asked the tenant food question'
);

reset role;
select tests.authenticate_as('e2e_tenant');
set local role authenticated;
select public.start_role_registration('tenant');
reset role;
update public.role_tenant
set looking_for = array['flatmate']::text[]
where user_id = tests.get_supabase_uid('e2e_tenant');

select tests.authenticate_as('e2e_tenant');
set local role authenticated;

select public.save_registration_answer('tenant', 'food', '"veg"'::jsonb, false);

select is(
  (select food from public.role_tenant_lifestyle where user_id = tests.get_supabase_uid('e2e_tenant')),
  'veg',
  'the food answer the person picked is stored'
);
select is(
  (select smoking from public.role_tenant_lifestyle where user_id = tests.get_supabase_uid('e2e_tenant')),
  null,
  'saving food does not invent a smoking answer'
);
select is(
  (select preferred_localities::text from public.role_tenant where user_id = tests.get_supabase_uid('e2e_tenant')),
  '{}',
  'saving food does not invent a locality'
);
select is(
  (select budget_max_inr from public.role_tenant where user_id = tests.get_supabase_uid('e2e_tenant')),
  null,
  'saving food does not invent a budget'
);

-- 3. listing_viewers reads viewed_on.
reset role;
select tests.authenticate_as('e2e_owner');
set local role authenticated;

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr
) values (
  'e23e23e2-e23e-423e-823e-e23e23e23e01',
  tests.get_supabase_uid('e2e_owner'),
  'Navrangpura flat',
  'Navrangpura',
  'Ahmedabad',
  'apartment',
  'furnished',
  14000
);
insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
values
  ('e23e23e2-e23e-423e-823e-e23e23e23e01', 'e2e/1.jpg', 0, 'living'),
  ('e23e23e2-e23e-423e-823e-e23e23e23e01', 'e2e/2.jpg', 1, 'bedroom'),
  ('e23e23e2-e23e-423e-823e-e23e23e23e01', 'e2e/3.jpg', 2, 'kitchen');
select public.save_listing_verification_docs(
  tests.get_supabase_uid('e2e_owner')::text || '/e2e-id.jpg',
  tests.get_supabase_uid('e2e_owner')::text || '/e2e-own.jpg'
);
select ok(
  (public.publish_listing('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) ->> 'ok')::boolean,
  'the owner publishes the listing'
);

reset role;
insert into public.profiles (user_id, display_name)
values
  (tests.get_supabase_uid('e2e_owner'), 'Arjun Owner Ee'),
  (tests.get_supabase_uid('e2e_tenant'), 'Meera Tenant Ee')
on conflict (user_id) do update set display_name = excluded.display_name;
update public.account_identity
set public_name = 'Arjun Owner Ee', current_city = 'Ahmedabad'
where user_id = tests.get_supabase_uid('e2e_owner');
update public.account_identity
set public_name = 'Meera Tenant Ee', current_city = 'Ahmedabad'
where user_id = tests.get_supabase_uid('e2e_tenant');

select tests.authenticate_as('e2e_tenant');
set local role authenticated;

select is(
  (public.record_listing_view('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) ->> 'recorded')::boolean,
  true,
  'the tenant view is recorded'
);

reset role;
select tests.authenticate_as('e2e_owner');
set local role authenticated;

select is(
  (public.listing_viewers('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) ->> 'ok')::boolean,
  true,
  'listing viewers does not ask for created_at'
);
select is(
  (
    select item ->> 'display_name'
    from jsonb_array_elements(
      public.listing_viewers('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) -> 'viewers'
    ) item
    where item ->> 'user_id' = tests.get_supabase_uid('e2e_tenant')::text
  ),
  'Meera Tenant Ee',
  'the owner sees the viewer name'
);

reset role;
select tests.authenticate_as('e2e_other');
set local role authenticated;
select is(
  public.listing_viewers('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) ->> 'error',
  'not_owner',
  'another person cannot list the viewers'
);

-- 4. A property like shows on the owner's list, and like-back opens a match.
reset role;
select tests.authenticate_as('e2e_tenant');
set local role authenticated;

insert into public.listing_requirements (
  id, user_id, city, localities, budget_min_inr, budget_max_inr
) values (
  'e23e23e2-e23e-423e-823e-e23e23e23e02',
  tests.get_supabase_uid('e2e_tenant'),
  'Ahmedabad',
  array['Navrangpura'],
  10000,
  18000
);
select ok(
  (public.publish_requirement('e23e23e2-e23e-423e-823e-e23e23e23e02'::uuid) ->> 'ok')::boolean,
  'the tenant publishes a brief'
);
select is(
  (public.create_interest(
    'property',
    'e23e23e2-e23e-423e-823e-e23e23e23e01',
    'like'
  ) -> 'match' ->> 'error'),
  'no_reciprocal',
  'liking the listing does not match yet'
);

reset role;
select tests.authenticate_as('e2e_owner');
set local role authenticated;

select is(
  (
    select item ->> 'display_name'
    from jsonb_array_elements(
      public.list_property_interests('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) -> 'tenants'
    ) item
    where item ->> 'user_id' = tests.get_supabase_uid('e2e_tenant')::text
  ),
  'Meera Tenant Ee',
  'the owner sees the interested tenant full name'
);
select is(
  (public.create_interest(
    'user',
    tests.get_supabase_uid('e2e_tenant'),
    'like'
  ) -> 'match' ->> 'ok')::boolean,
  true,
  'like-back creates the match'
);

-- 6. Hosts see seekers in the city of their published homes only
-- (Deep, 19 Dec 2026; 20261219120000 reverses HOM-92 for host lists).
reset role;
select tests.clear_authentication();
update public.account_roles
set status = 'active'
where user_id in (
  tests.get_supabase_uid('e2e_tenant'),
  tests.get_supabase_uid('e2e_far')
)
and role = 'tenant';

select tests.authenticate_as('e2e_far');
set local role authenticated;
select public.start_role_registration('tenant');
reset role;
select tests.clear_authentication();
update public.account_roles
set status = 'active'
where user_id = tests.get_supabase_uid('e2e_far') and role = 'tenant';
update public.account_identity
set public_name = 'Far Seeker', current_city = 'Bengaluru'
where user_id = tests.get_supabase_uid('e2e_far');
update public.role_tenant
set search_city = 'Bengaluru', looking_for = array['entire_home']::text[]
where user_id = tests.get_supabase_uid('e2e_far');
update public.role_tenant
set search_city = 'Ahmedabad'
where user_id = tests.get_supabase_uid('e2e_tenant');

select tests.authenticate_as('e2e_owner');
set local role authenticated;

select is(
  (
    select count(*)::int from public.host_live_seekers()
    where user_id = tests.get_supabase_uid('e2e_far')
  ),
  0,
  'an Ahmedabad host does not see a Bengaluru seeker'
);
select is(
  (
    select count(*)::int from public.host_live_seekers()
    where user_id = tests.get_supabase_uid('e2e_tenant')
  ),
  1,
  'an Ahmedabad host sees the Ahmedabad seeker'
);

select * from finish();
rollback;
