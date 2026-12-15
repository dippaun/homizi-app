-- HOM-86: owner-side match reasons. The scores must equal seeker_fit_for_host
-- exactly, and an owner must never receive the seeker's private figures.
-- Approved by Deep (card t49s405, 15 Dec 2026, 3:27 PM IST); covers
-- supabase/migrations/*_host_fit_reasons.sql.
begin;
select no_plan();

select tests.create_supabase_user('s49_host', 's49_host@example.test', '+910000000491');
select tests.create_supabase_user('s49_seeker', 's49_seeker@example.test', '+910000000492');
select tests.create_supabase_user('s49_hidden', 's49_hidden@example.test', '+910000000493');
select tests.create_supabase_user('s49_far', 's49_far@example.test', '+910000000494');
select tests.create_supabase_user('s49_stranger', 's49_stranger@example.test', '+910000000495');

create or replace function tests.s49_signup(p_mobile text, p_city text default 'Ahmedabad')
returns void
language plpgsql
as $$
begin
  perform public.start_role_registration('tenant');
  perform public.save_linked_registration_answer('tenant', 'mobile', to_jsonb(p_mobile));
  perform public.save_linked_registration_answer('tenant', 'consent_terms', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_privacy', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_contact', 'true'::jsonb);
  perform public.save_registration_answer('tenant', 'public_name', to_jsonb('Seeker ' || translate(p_mobile, '0123456789', 'abcdefghij')), false::boolean);
  perform public.save_my_location_city(p_city, 'tenant');
  perform public.save_registration_answer('tenant', 'date_of_birth', to_jsonb('1995-01-15'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'gender', to_jsonb('woman'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'looking_for', '["entire_home"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'preferred_localities', '["Bodakdev"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'bhk_preference', '["2bhk"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'budget_max', to_jsonb(30000), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_date', to_jsonb('2027-01-15'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_flexibility', to_jsonb('flexible'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'pets', to_jsonb('none'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'household_type', to_jsonb('single'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'food', to_jsonb('veg'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'smoking', to_jsonb('no'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'drinking', to_jsonb('no'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'discoverable_as_flatmate', 'true'::jsonb, false::boolean);
  perform public.submit_role_registration('tenant');
end;
$$;

select tests.authenticate_as('s49_seeker');
set local role authenticated;
select tests.s49_signup('9000000482');
reset role;
select tests.authenticate_as('s49_hidden');
set local role authenticated;
select tests.s49_signup('9000000483');
reset role;
select tests.authenticate_as('s49_far');
set local role authenticated;
select tests.s49_signup('9000000484', 'Pune');
reset role;
select tests.clear_authentication();

update public.role_tenant set visible_to_hosts = false
 where user_id = tests.get_supabase_uid('s49_hidden');

-- The host has one home in Ahmedabad and says no pets, no non-veg.
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  status, pets_allowed, non_veg_allowed, available_from
) values
  ('48484848-4848-4848-8848-484848484801', tests.get_supabase_uid('s49_host'),
   'S49 Bodakdev flat', 'Bodakdev', 'Ahmedabad', 'apartment', 'furnished', 20000,
   'published', false, false, '2027-01-09');

create temp table s49_ids as
select tests.get_supabase_uid('s49_seeker') as a,
       tests.get_supabase_uid('s49_hidden') as h,
       tests.get_supabase_uid('s49_far') as f;
grant select on s49_ids to authenticated;
-- The engine's own score, read before the role switch (private is closed to the app).
create temp table s49_flat as
select f.score from private.flat_fit_as(
  tests.get_supabase_uid('s49_seeker'),
  array['48484848-4848-4848-8848-484848484801'::uuid]) f;
grant select on s49_flat to authenticated;

select tests.authenticate_as('s49_host');
set local role authenticated;

-- 1. Same rows, same scores ------------------------------------------------
select is(
  (select count(*) from (
     select user_id, listing_id, listing_title, score, band, estimated, misses_must
       from public.seeker_fit_reasons_for_host(array[(select a from s49_ids), (select h from s49_ids), (select f from s49_ids)])
     except
     select user_id, listing_id, listing_title, score, band, estimated, misses_must
       from public.seeker_fit_for_host(array[(select a from s49_ids), (select h from s49_ids), (select f from s49_ids)])) d),
  0::bigint, 'every score, band, flag and home matches seeker_fit_for_host');
select is(
  (select count(*) from (
     select user_id, listing_id, listing_title, score, band, estimated, misses_must
       from public.seeker_fit_for_host(array[(select a from s49_ids), (select h from s49_ids), (select f from s49_ids)])
     except
     select user_id, listing_id, listing_title, score, band, estimated, misses_must
       from public.seeker_fit_reasons_for_host(array[(select a from s49_ids), (select h from s49_ids), (select f from s49_ids)])) d),
  0::bigint, 'and nothing is missing the other way');
select is(
  (select score from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)])),
  (select score from s49_flat),
  'the score is the seeker''s own flat_fit score for the home');

-- 2. Reasons have the flat_fit factor shape --------------------------------
select is(
  (select jsonb_typeof(factors) from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)])),
  'array', 'factors is a JSON array');
select ok(
  not exists (
    select 1 from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
         jsonb_array_elements(r.factors) e
     where e ->> 'state' not in ('full', 'partial', 'miss', 'gap')),
  'every factor has a known state');
select ok(
  (select bool_and(e ? 'key' and e ? 'state' and e ? 'credit' and e ? 'weight_tier'
                   and e ? 'host_rule' and e ? 'mine' and e ? 'theirs')
     from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
          jsonb_array_elements(r.factors) e),
  'every factor has key, state, credit, weight_tier, host_rule, mine and theirs');

-- 3. Privacy ---------------------------------------------------------------
select ok(
  not exists (
    select 1 from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
         jsonb_array_elements(r.factors) e, jsonb_object_keys(e) k
     where k in ('weight', 'must', 'learned', 'inferred')),
  'no exact weight, must-have flag or learned multiplier leaves the database');
select is(
  (select e -> 'mine' from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
          jsonb_array_elements(r.factors) e where e ->> 'key' = 'budget'),
  'null'::jsonb, 'budget: the seeker''s figures are not sent');
select ok(
  (select r.factors::text from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r) !~ '30000',
  'the seeker''s maximum budget appears nowhere in the reasons');
select is(
  (select e -> 'mine' from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
          jsonb_array_elements(r.factors) e where e ->> 'key' = 'move_in'),
  '"2027-01"'::jsonb, 'move-in: month only, never the day');
select is(
  (select count(*) from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
          jsonb_array_elements(r.factors) e where e ->> 'key' in ('commute', 'verified')),
  0::bigint, 'commute (office not shown on profile) and verified are left out');
select is(
  (select (e ->> 'host_rule')::boolean from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
          jsonb_array_elements(r.factors) e where e ->> 'key' = 'pets'),
  true, 'pets is a host rule when the host said no pets');
select is(
  (select (e ->> 'host_rule')::boolean from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)]) r,
          jsonb_array_elements(r.factors) e where e ->> 'key' = 'budget'),
  false, 'budget is never a host rule');
select is(
  (select factors from public.seeker_fit_reasons_for_host(array[(select h from s49_ids)])),
  '[]'::jsonb, 'a seeker hidden from hosts gets no reasons');
select isnt(
  (select score from public.seeker_fit_reasons_for_host(array[(select h from s49_ids)])), null,
  'but still has the same score row as before');
select is(
  (select count(*) from public.seeker_fit_reasons_for_host(array[(select f from s49_ids)]) r,
          jsonb_array_elements(r.factors) e),
  1::bigint, 'a seeker in another city gets one reason only');
select is(
  (select e ->> 'theirs' from public.seeker_fit_reasons_for_host(array[(select f from s49_ids)]) r,
          jsonb_array_elements(r.factors) e),
  'Ahmedabad', 'and it only names the owner''s own city');
reset role;

-- 4. Access ----------------------------------------------------------------
select tests.authenticate_as('s49_stranger');
set local role authenticated;
select is(
  (select count(*) from public.seeker_fit_reasons_for_host(array[(select a from s49_ids)])),
  0::bigint, 'an account with no homes gets nothing');
reset role;
select is(
  private.host_view_factors((select a from s49_ids), '48484848-4848-4848-8848-484848484801'::uuid),
  '[]'::jsonb, 'someone else''s home never yields reasons');
select ok(not has_function_privilege('anon', 'public.seeker_fit_reasons_for_host(uuid[])', 'execute'),
  'anon cannot call it');
select ok(has_function_privilege('authenticated', 'public.seeker_fit_reasons_for_host(uuid[])', 'execute'),
  'signed-in users can call it');
select ok(not has_function_privilege('authenticated', 'private.host_view_factors(uuid,uuid)', 'execute'),
  'the private helper is not callable from the app');

select * from finish();
rollback;
