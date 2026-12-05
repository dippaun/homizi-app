-- Live E2E: no invented answers, listing viewers, like-back, same-city seekers.
begin;
select no_plan();

select tests.create_supabase_user('e2e_owner', 'e2e_owner@example.test', '+910000000091');
select tests.create_supabase_user('e2e_tenant', 'e2e_tenant@example.test', '+910000000092');
select tests.create_supabase_user('e2e_other', 'e2e_other@example.test', '+910000000093');
select tests.create_supabase_user('e2e_far', 'e2e_far@example.test', '+910000000094');

-- 2. A new account stores nothing the person did not answer.
-- Rows are created as the table owner. start_role_registration is invoker
-- and authenticated has no insert on account_identity.
insert into public.account_identity (user_id)
values (tests.get_supabase_uid('e2e_owner'))
on conflict do nothing;
insert into public.account_roles (user_id, role)
values (tests.get_supabase_uid('e2e_owner'), 'owner')
on conflict do nothing;
insert into public.role_owner (user_id)
values (tests.get_supabase_uid('e2e_owner'))
on conflict do nothing;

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
  position('owner_accurate_matching' in public.get_registration_plan('owner', true)::text) > 0,
  'accurate matching is asked after a listing is posted'
);
select ok(
  position('"key": "food"' in public.get_registration_plan('owner')::text) = 0,
  'an owner is not asked the tenant food question'
);

reset role;
insert into public.account_identity (user_id)
values (tests.get_supabase_uid('e2e_tenant'))
on conflict do nothing;
insert into public.account_roles (user_id, role)
values (tests.get_supabase_uid('e2e_tenant'), 'tenant')
on conflict do nothing;
insert into public.role_tenant (user_id, looking_for)
values (tests.get_supabase_uid('e2e_tenant'), array['flatmate']::text[])
on conflict (user_id) do update set looking_for = excluded.looking_for;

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
select ok(
  (public.publish_listing('e23e23e2-e23e-423e-823e-e23e23e23e01'::uuid) ->> 'ok')::boolean,
  'the owner publishes the listing'
);

reset role;
insert into public.profiles (user_id, display_name)
values
  (tests.get_supabase_uid('e2e_owner'), 'Arjun Owner E2E'),
  (tests.get_supabase_uid('e2e_tenant'), 'Meera Tenant E2E')
on conflict (user_id) do update set display_name = excluded.display_name;
update public.account_identity
set public_name = 'Arjun Owner E2E', current_city = 'Ahmedabad'
where user_id = tests.get_supabase_uid('e2e_owner');
update public.account_identity
set public_name = 'Meera Tenant E2E', current_city = 'Ahmedabad'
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
  'Meera Tenant E2E',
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
  'Meera Tenant E2E',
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

-- 6. Seekers from another city stay off this broker's list.
reset role;
update public.account_roles
set status = 'active'
where user_id in (
  tests.get_supabase_uid('e2e_tenant'),
  tests.get_supabase_uid('e2e_far')
)
and role = 'tenant';

insert into public.account_identity (user_id, public_name, current_city)
values (tests.get_supabase_uid('e2e_far'), 'Far Seeker', 'Bengaluru')
on conflict (user_id) do update
  set public_name = excluded.public_name, current_city = excluded.current_city;
insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('e2e_far'), 'tenant', 'active')
on conflict (user_id, role) do update set status = 'active';
insert into public.role_tenant (user_id, search_city, looking_for)
values (
  tests.get_supabase_uid('e2e_far'),
  'Bengaluru',
  array['entire_home']::text[]
)
on conflict (user_id) do update
  set search_city = excluded.search_city, looking_for = excluded.looking_for;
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
