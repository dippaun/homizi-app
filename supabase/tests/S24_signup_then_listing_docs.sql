-- Sign-up can finish with only the plan's questions. Listings go live only
-- after ID and ownership documents, except the four trial emails.
begin;
select no_plan();

select tests.create_supabase_user('s24_owner', 's24_owner@example.test', '+910000000241');
select tests.create_supabase_user('s24_pg', 's24_pg@example.test', '+910000000242');
select tests.create_supabase_user('s24_broker', 's24_broker@example.test', '+910000000243');
select tests.create_supabase_user('s24_tenant', 's24_tenant@example.test', '+910000000244');
select tests.create_supabase_user('s24_trial', 'qa+harish@homizi.in', '+910000000245');

create or replace function tests.s24_common(p_role public.registration_role, p_name text, p_mobile text)
returns void
language plpgsql
as $$
begin
  perform public.start_role_registration(p_role);
  perform public.save_linked_registration_answer(p_role, 'mobile', to_jsonb(p_mobile));
  perform public.save_linked_registration_answer(p_role, 'consent_terms', 'true'::jsonb);
  perform public.save_linked_registration_answer(p_role, 'consent_privacy', 'true'::jsonb);
  perform public.save_linked_registration_answer(p_role, 'consent_contact', 'true'::jsonb);
  perform public.save_registration_answer(p_role, 'public_name', to_jsonb(p_name), false::boolean);
  perform public.save_registration_answer(p_role, 'current_city', to_jsonb('Ahmedabad'::text), false::boolean);
end;
$$;

-- Owner finishes without KYC, mobile OTP, documents or accurate matching.
select tests.authenticate_as('s24_owner');
set local role authenticated;
select tests.s24_common('owner', 'S24 Owner', '9000000241');
select ok(
  position('"step": "verify"' in public.get_registration_plan('owner')::text) = 0,
  'the owner sign-up plan does not include the verify step'
);
select ok(
  position('owner_accurate_matching' in public.get_registration_plan('owner')::text) = 0,
  'the owner sign-up plan does not ask accurate matching'
);
select is(
  public.submit_role_registration('owner') ->> 'ok',
  'true',
  'an owner finishes sign-up from the plan questions only'
);
select is(
  (select status::text from public.account_roles
    where user_id = tests.get_supabase_uid('s24_owner') and role = 'owner'),
  'active',
  'the owner is active after sign-up'
);
reset role;

-- PG owner.
select tests.authenticate_as('s24_pg');
set local role authenticated;
select tests.s24_common('pg_owner', 'S24 PG', '9000000242');
select is(
  public.submit_role_registration('pg_owner') ->> 'ok',
  'true',
  'a PG owner finishes sign-up from the plan questions only'
);
reset role;

-- Broker, including the listing-kind question the plan asks.
select tests.authenticate_as('s24_broker');
set local role authenticated;
select tests.s24_common('broker', 'S24 Broker', '9000000243');
select public.save_registration_answer('broker', 'broker_listing_kind', to_jsonb('full_flat'::text), false::boolean);
select is(
  public.submit_role_registration('broker') ->> 'ok',
  'true',
  'a broker finishes sign-up from the plan questions only'
);
reset role;

-- Tenant, every required plan question, no KYC.
select tests.authenticate_as('s24_tenant');
set local role authenticated;
select tests.s24_common('tenant', 'S24 Tenant', '9000000244');
select public.save_registration_answer('tenant', 'date_of_birth', to_jsonb('1995-01-15'::text), false::boolean);
select public.save_registration_answer('tenant', 'gender', to_jsonb('woman'::text), false::boolean);
select public.save_registration_answer('tenant', 'looking_for', '["entire_home"]'::jsonb, false::boolean);
select public.save_registration_answer('tenant', 'preferred_localities', '["Navrangpura"]'::jsonb, false::boolean);
select public.save_registration_answer('tenant', 'search_city', to_jsonb('Ahmedabad'::text), false::boolean);
select public.save_registration_answer('tenant', 'bhk_preference', '["2bhk"]'::jsonb, false::boolean);
select public.save_registration_answer('tenant', 'budget_max', to_jsonb(15000), false::boolean);
select public.save_registration_answer('tenant', 'move_in_date', to_jsonb('2027-01-15'::text), false::boolean);
select public.save_registration_answer('tenant', 'move_in_flexibility', to_jsonb('flexible'::text), false::boolean);
select public.save_registration_answer('tenant', 'pets', to_jsonb('none'::text), false::boolean);
select public.save_registration_answer('tenant', 'household_type', to_jsonb('single'::text), false::boolean);
select public.save_registration_answer('tenant', 'food', to_jsonb('veg'::text), false::boolean);
select public.save_registration_answer('tenant', 'smoking', to_jsonb('no'::text), false::boolean);
select public.save_registration_answer('tenant', 'drinking', to_jsonb('no'::text), false::boolean);
select public.save_registration_answer('tenant', 'discoverable_as_flatmate', 'false'::jsonb, false::boolean);
select is(
  public.submit_role_registration('tenant') ->> 'ok',
  'true',
  'a tenant finishes sign-up from the plan questions only'
);
reset role;

-- A normal owner cannot publish until both documents are stored.
select tests.authenticate_as('s24_owner');
set local role authenticated;
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr
) values (
  'e24e24e2-e24e-424e-824e-e24e24e24e01',
  tests.get_supabase_uid('s24_owner'),
  'Navrangpura trial block',
  'Navrangpura',
  'Ahmedabad',
  'apartment',
  'furnished',
  14000
);
insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
values
  ('e24e24e2-e24e-424e-824e-e24e24e24e01', 's24/1.jpg', 0, 'living'),
  ('e24e24e2-e24e-424e-824e-e24e24e24e01', 's24/2.jpg', 1, 'bedroom'),
  ('e24e24e2-e24e-424e-824e-e24e24e24e01', 's24/3.jpg', 2, 'kitchen');
select is(
  public.publish_listing('e24e24e2-e24e-424e-824e-e24e24e24e01'::uuid) ->> 'error',
  'id_document',
  'a listing stays off the feed without an ID document'
);
select public.save_listing_verification_docs(
  tests.get_supabase_uid('s24_owner')::text || '/s24-id.jpg',
  null
);
select is(
  public.publish_listing('e24e24e2-e24e-424e-824e-e24e24e24e01'::uuid) ->> 'error',
  'ownership_document',
  'a listing stays off the feed without an ownership document'
);
select public.save_listing_verification_docs(
  null,
  tests.get_supabase_uid('s24_owner')::text || '/s24-own.jpg'
);
select ok(
  (public.publish_listing('e24e24e2-e24e-424e-824e-e24e24e24e01'::uuid) ->> 'ok')::boolean,
  'the listing goes live after both documents are uploaded'
);
reset role;

-- The Harish trial email can publish without those uploads.
select tests.authenticate_as('s24_trial');
set local role authenticated;
select tests.s24_common('broker', 'Trial Harish', '9000000245');
select public.save_registration_answer('broker', 'broker_listing_kind', to_jsonb('full_flat'::text), false::boolean);
select public.submit_role_registration('broker');
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr
) values (
  'e24e24e2-e24e-424e-824e-e24e24e24e02',
  tests.get_supabase_uid('s24_trial'),
  'Trial Harish flat',
  'Navrangpura',
  'Ahmedabad',
  'apartment',
  'furnished',
  16000
);
insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
values
  ('e24e24e2-e24e-424e-824e-e24e24e24e02', 's24t/1.jpg', 0, 'living'),
  ('e24e24e2-e24e-424e-824e-e24e24e24e02', 's24t/2.jpg', 1, 'bedroom'),
  ('e24e24e2-e24e-424e-824e-e24e24e24e02', 's24t/3.jpg', 2, 'kitchen');
select ok(
  public.is_trial_account(tests.get_supabase_uid('s24_trial')),
  'the Harish trial email is flagged trial-exempt'
);
select ok(
  (public.publish_listing('e24e24e2-e24e-424e-824e-e24e24e24e02'::uuid) ->> 'ok')::boolean,
  'a trial account can publish without ID or ownership documents'
);

select * from finish();
rollback;
