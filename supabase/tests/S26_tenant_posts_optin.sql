-- Tenant "looking for a place" posts and the flatmate opt-in question.
begin;
select no_plan();

select tests.create_supabase_user('s26_tenant', 's26_tenant@example.test', '+910000000261');
select tests.create_supabase_user('s26_other', 's26_other@example.test', '+910000000262');
select tests.create_supabase_user('s26_owner', 's26_owner@example.test', '+910000000263');
select tests.create_supabase_user('s26_whole', 's26_whole@example.test', '+910000000264');
select tests.create_supabase_user('s26_room', 's26_room@example.test', '+910000000265');

create or replace function tests.s26_post(p_extra jsonb default '{}'::jsonb)
returns jsonb
language sql
as $$
  select jsonb_build_object(
    'city', 'Ahmedabad',
    'localities', jsonb_build_array('Bodakdev', 'Thaltej'),
    'budget_min_inr', 15000,
    'budget_max_inr', 30000,
    'occupancy', 1,
    'lease_months', 11,
    'cleanliness', 4,
    'room_type', jsonb_build_array('2bhk', '3bhk'),
    'property_types', jsonb_build_array('apartment'),
    'furnishing', jsonb_build_array('semi_furnished', 'furnished'),
    'food_habit', jsonb_build_array('veg'),
    'smoking', jsonb_build_array('no'),
    'drinking', jsonb_build_array('occasionally'),
    'discoverable', true,
    'wizard_step', 12
  ) || p_extra;
$$;

-- ── Tenant posts ────────────────────────────────────────────────────

-- A person without the tenant role cannot post.
select tests.authenticate_as('s26_owner');
set local role authenticated;
select public.start_role_registration('owner');
select is(
  public.save_my_requirement(null, tests.s26_post()) ->> 'error',
  'not_tenant',
  'only a tenant can create a looking-for-a-place post'
);
reset role;

-- The tenant saves a search city, then posts.
select tests.authenticate_as('s26_tenant');
set local role authenticated;
select public.start_role_registration('tenant');
select public.save_registration_answer('tenant', 'search_city', to_jsonb('Ahmedabad'::text), false::boolean);

select is(
  public.save_my_requirement(null, tests.s26_post() - 'lease_months') ->> 'error',
  'missing_answer',
  'a post without a lease length is refused, nothing is filled in'
);
select is(
  public.save_my_requirement(null, tests.s26_post() - 'cleanliness') ->> 'field',
  'cleanliness',
  'a post without cleanliness names the missing answer'
);
select is(
  public.save_my_requirement(null, tests.s26_post('{"localities": []}')) ->> 'error',
  'incomplete',
  'a post needs at least one locality'
);
select is(
  public.save_my_requirement(null, tests.s26_post('{"city": "Pune"}')) ->> 'error',
  'other_city',
  'a post for another city than the saved search city is refused'
);
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  0::bigint,
  'refused posts leave nothing behind'
);

select is(
  public.save_my_requirement(null, tests.s26_post()) ->> 'ok',
  'true',
  'a tenant creates their own post'
);
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')
      and status = 'draft'
      and city = 'Ahmedabad'
      and localities = array['Bodakdev', 'Thaltej']
      and budget_min_inr = 15000 and budget_max_inr = 30000),
  1::bigint,
  'the post is saved as a draft with exactly the answers sent'
);

-- A second save updates the same post, with or without the id.
select is(
  public.save_my_requirement(null, tests.s26_post('{"budget_max_inr": 32000}')) ->> 'ok',
  'true',
  'saving again updates the tenant''s post'
);
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  1::bigint,
  'a tenant keeps one post'
);
select is(
  (select budget_max_inr from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  32000,
  'the update changed the budget'
);

-- The payload cannot publish or hand the post to someone else.
select public.save_my_requirement(
  null,
  tests.s26_post(jsonb_build_object(
    'status', 'published',
    'user_id', tests.get_supabase_uid('s26_other')
  ))
);
select is(
  (select status::text from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  'draft',
  'the payload cannot set the status'
);
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_other')),
  0::bigint,
  'the payload cannot set the owner'
);

-- Publishing uses the existing function.
select is(
  public.publish_requirement(
    (select id from public.listing_requirements
      where user_id = tests.get_supabase_uid('s26_tenant'))
  ) ->> 'ok',
  'true',
  'the tenant publishes their post'
);
reset role;

-- Another user: can read the published post, cannot edit or delete it.
select tests.authenticate_as('s26_other');
set local role authenticated;
select public.start_role_registration('tenant');
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  1::bigint,
  'another user can read a published post'
);
select is(
  public.save_my_requirement(
    (select id from public.listing_requirements
      where user_id = tests.get_supabase_uid('s26_tenant')),
    tests.s26_post('{"budget_max_inr": 99999}')
  ) ->> 'error',
  'not_owner',
  'another user cannot edit the post'
);
select is(
  (select budget_max_inr from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  30000,
  'the post is unchanged after the refused edit'
);
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_other')),
  0::bigint,
  'the refused edit did not create a post for the caller'
);
select is(
  public.delete_my_requirement(
    (select id from public.listing_requirements
      where user_id = tests.get_supabase_uid('s26_tenant'))
  ) ->> 'error',
  'not_owner',
  'another user cannot delete the post'
);
reset role;
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  1::bigint,
  'the post is still there after the refused delete'
);

-- The owner deletes their own post.
select tests.authenticate_as('s26_tenant');
set local role authenticated;
select is(
  public.delete_my_requirement(null) ->> 'deleted',
  '1',
  'the tenant deletes their own post'
);
select is(
  (select count(*) from public.listing_requirements
    where user_id = tests.get_supabase_uid('s26_tenant')),
  0::bigint,
  'the post is gone'
);
reset role;

-- Signed out.
set local role anon;
select throws_ok(
  $$select public.save_my_requirement(null, '{}'::jsonb)$$,
  '42501',
  NULL,
  'a signed-out caller cannot call the post function'
);
reset role;

-- ── Flatmate opt-in question ────────────────────────────────────────

create or replace function tests.s26_has_optin(p_plan jsonb)
returns boolean
language sql
as $$
  select exists (
    select 1
      from jsonb_array_elements(p_plan -> 'steps') s,
           jsonb_array_elements(s -> 'fields') f
     where f ->> 'key' = 'discoverable_as_flatmate'
  );
$$;

create or replace function tests.s26_signup(p_looking jsonb)
returns void
language plpgsql
as $$
begin
  perform public.start_role_registration('tenant');
  perform public.save_linked_registration_answer('tenant', 'mobile', to_jsonb('9000000264'::text));
  perform public.save_linked_registration_answer('tenant', 'consent_terms', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_privacy', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_contact', 'true'::jsonb);
  perform public.save_registration_answer('tenant', 'public_name', to_jsonb('S26 Tenant'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'current_city', to_jsonb('Ahmedabad'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'date_of_birth', to_jsonb('1995-01-15'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'gender', to_jsonb('woman'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'looking_for', p_looking, false::boolean);
  perform public.save_registration_answer('tenant', 'preferred_localities', '["Navrangpura"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'search_city', to_jsonb('Ahmedabad'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'bhk_preference', '["2bhk"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'budget_max', to_jsonb(15000), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_date', to_jsonb('2027-01-15'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_flexibility', to_jsonb('flexible'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'pets', to_jsonb('none'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'household_type', to_jsonb('single'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'food', to_jsonb('veg'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'smoking', to_jsonb('no'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'drinking', to_jsonb('no'::text), false::boolean);
end;
$$;

-- Whole-home tenant: the plan asks the opt-in, with no default, and sign-up
-- cannot finish until it is answered.
select tests.authenticate_as('s26_whole');
set local role authenticated;
select tests.s26_signup('["entire_home"]'::jsonb);
select ok(
  tests.s26_has_optin(public.get_registration_plan('tenant')),
  'a whole-home tenant is asked to be found as a flatmate'
);
select is(
  (select f ->> 'state'
     from jsonb_array_elements(public.get_registration_plan('tenant') -> 'steps') s,
          jsonb_array_elements(s -> 'fields') f
    where f ->> 'key' = 'discoverable_as_flatmate'),
  'empty',
  'the opt-in starts unanswered'
);
select ok(
  (public.submit_role_registration('tenant') -> 'missing') ? 'discoverable_as_flatmate',
  'sign-up cannot finish without the opt-in answer'
);
select public.save_registration_answer('tenant', 'discoverable_as_flatmate', 'false'::jsonb, false::boolean);
select is(
  public.submit_role_registration('tenant') ->> 'ok',
  'true',
  'sign-up finishes once the opt-in is answered, a no is accepted'
);
reset role;
select is(
  (select discoverable_as_flatmate from public.role_tenant
    where user_id = tests.get_supabase_uid('s26_whole')),
  false,
  'the answer is stored exactly as given'
);

-- A tenant who wants only a room is not asked.
select tests.authenticate_as('s26_room');
set local role authenticated;
select public.start_role_registration('tenant');
select public.save_registration_answer('tenant', 'looking_for', '["private_room"]'::jsonb, false::boolean);
select ok(
  not tests.s26_has_optin(public.get_registration_plan('tenant')),
  'a tenant looking for a private room is not asked the opt-in'
);
reset role;

select * from finish();
rollback;
