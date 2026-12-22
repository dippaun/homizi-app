-- Match accuracy: the % an owner, PG owner or broker sees for a seeker.
-- Hand-computed fixtures; covers 20261223150000_match_accuracy_seekerfit.sql.
--
-- Seeker: woman, student, single, veg, no pets, wants an entire home in
-- Bodakdev (Ahmedabad), max budget 30000, move-in 2027-01-15 (flexible),
-- no office, no saved ranking (default order), no learned weights.
-- Default weights: budget 26, location 22, commute 18, move_in 14,
-- property_type 10, furnishing 6, bhk 4, food 4, pets 4; unranked keys
-- (household, amenities, parking, verified, gender, occupation) 3.
--
-- H1 apartment, 20000, available 2027-01-09, no rules:
--    budget 26 + location 22 + move_in 14 + type 10 + food 4 + pets 4 = 80/80
--    -> 100 (estimated: 80 < 0.7 * 120)
-- H2 as H1 + "Open for: male"   -> gender miss (must): 80/83 = 96 -> capped 49
-- H3 as H1 + "Open for: female" + occupation working_professional:
--    gender 3/3, occupation 0/3 -> 83/86 = 96.5 -> 97
-- H4 PG, gender boys            -> type 0/10, gender miss: 70/83 -> capped 49
-- H5 PG, gender girls, occupation student,working_professional:
--    type 0/10, gender 3, occupation 3 -> 76/86 = 88.4 -> 88
begin;
select no_plan();

select tests.create_supabase_user('s72_host', 's72_host@example.test', '+910000000721');
select tests.create_supabase_user('s72_seeker', 's72_seeker@example.test', '+910000000722');
select tests.create_supabase_user('s72_gone', 's72_gone@example.test', '+910000000723');

create or replace function tests.s72_signup(p_mobile text)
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
  perform public.save_my_location_city('Ahmedabad', 'tenant');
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

select tests.authenticate_as('s72_seeker');
set local role authenticated;
select tests.s72_signup('9000000722');
reset role;
select tests.authenticate_as('s72_gone');
set local role authenticated;
select tests.s72_signup('9000000723');
reset role;
select tests.clear_authentication();

-- Pin every answer the expected numbers depend on.
update public.account_roles set status = 'active'
 where role = 'tenant'
   and user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));
update public.role_tenant t
   set search_city = 'Ahmedabad', looking_for = array['entire_home'],
       preferred_localities = array['Bodakdev'], bhk_preference = array['2bhk'],
       furnishing_preference = '{}', wanted_amenities = '{}', parking_pref = null,
       budget_min_inr = null, budget_max_inr = 30000,
       move_in_date = '2027-01-15', move_in_flexibility = 'flexible',
       pets = 'none', household_type = 'single', occupation_type = 'student',
       visible_to_hosts = true
 where t.user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));
update public.role_tenant_lifestyle set food = 'veg'
 where user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));
update public.account_identity set gender = 'woman', current_city = 'Ahmedabad'
 where user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));
delete from public.match_preferences
 where user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));
delete from public.learned_weights
 where user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));
delete from public.account_offices
 where user_id in (tests.get_supabase_uid('s72_seeker'), tests.get_supabase_uid('s72_gone'));

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  status, pets_allowed, non_veg_allowed, available_from
) values
  ('72727272-7272-4727-8727-727272727201', tests.get_supabase_uid('s72_host'),
   'S72 H1 no rules', 'Bodakdev', 'Ahmedabad', 'apartment', 'furnished', 20000,
   'published', false, false, '2027-01-09'),
  ('72727272-7272-4727-8727-727272727202', tests.get_supabase_uid('s72_host'),
   'S72 H2 men only', 'Bodakdev', 'Ahmedabad', 'apartment', 'furnished', 20000,
   'published', false, false, '2027-01-09'),
  ('72727272-7272-4727-8727-727272727203', tests.get_supabase_uid('s72_host'),
   'S72 H3 women, professionals', 'Bodakdev', 'Ahmedabad', 'apartment', 'furnished', 20000,
   'published', false, false, '2027-01-09'),
  ('72727272-7272-4727-8727-727272727204', tests.get_supabase_uid('s72_host'),
   'S72 H4 boys PG', 'Bodakdev', 'Ahmedabad', 'pg', 'furnished', 20000,
   'published', false, false, '2027-01-09'),
  ('72727272-7272-4727-8727-727272727205', tests.get_supabase_uid('s72_host'),
   'S72 H5 girls PG', 'Bodakdev', 'Ahmedabad', 'pg', 'furnished', 20000,
   'published', false, false, '2027-01-09');

insert into public.property_features (property_id, feature_key, value) values
  ('72727272-7272-4727-8727-727272727202', 'wizard:gender', 'male'),
  ('72727272-7272-4727-8727-727272727203', 'wizard:gender', 'female'),
  ('72727272-7272-4727-8727-727272727203', 'wizard:occupation', 'working_professional'),
  ('72727272-7272-4727-8727-727272727204', 'wizard:pg', '{"gender":"boys","single":"9000"}'),
  ('72727272-7272-4727-8727-727272727205', 'wizard:pg', '{"gender":"girls","single":"9000"}'),
  ('72727272-7272-4727-8727-727272727205', 'wizard:occupation', 'student,working_professional');

create temp table s72_ids as
select tests.get_supabase_uid('s72_seeker') as s,
       tests.get_supabase_uid('s72_gone') as g;
grant select on s72_ids to authenticated;

-- 0. The engine itself (private, read before any role switch) ------------
select is(
  (select array_agg(f.score order by f.listing_id)
     from private.flat_fit_as(tests.get_supabase_uid('s72_seeker'), array[
       '72727272-7272-4727-8727-727272727201', '72727272-7272-4727-8727-727272727202',
       '72727272-7272-4727-8727-727272727203', '72727272-7272-4727-8727-727272727204',
       '72727272-7272-4727-8727-727272727205']::uuid[]) f),
  array[100, 49, 97, 49, 88],
  'flat_fit_as: hand-computed scores with house gender and occupation rules');
select is(
  (select f.misses_must from private.flat_fit_as(tests.get_supabase_uid('s72_seeker'),
     array['72727272-7272-4727-8727-727272727202'::uuid]) f),
  true, 'a men-only home is a must-have miss for a woman');
select is(
  (select f.band from private.flat_fit_as(tests.get_supabase_uid('s72_seeker'),
     array['72727272-7272-4727-8727-727272727204'::uuid]) f),
  'misses_must', 'a boys PG is a must-have miss for a woman');
select is(
  (select f.estimated from private.flat_fit_as(tests.get_supabase_uid('s72_seeker'),
     array['72727272-7272-4727-8727-727272727201'::uuid]) f),
  true, 'H1: only 80 of 120 weight answered, so the score is marked estimated');
select is(
  (select count(*) from private.flat_fit_as(tests.get_supabase_uid('s72_seeker'),
     array['72727272-7272-4727-8727-727272727201'::uuid]) f,
     jsonb_array_elements(f.factors) e where e ->> 'key' in ('gender', 'occupation')),
  0::bigint, 'no house rule, no gender or occupation factor');
select is(
  private.house_rule_factors(tests.get_supabase_uid('s72_seeker'),
    '72727272-7272-4727-8727-727272727203'::uuid, null) -> 1 ->> 'credit',
  '0', 'a student on a working-professionals home: occupation credit 0');

-- 1. Host side -----------------------------------------------------------
select tests.authenticate_as('s72_host');
set local role authenticated;

select is(
  (select array_agg(b.score order by b.listing_id)
     from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b),
  array[100, 49, 97, 49, 88],
  'seeker_fit_by_home_for_host: the score for each selected home');
select is(
  (select row(f.listing_id, f.score)::text from public.seeker_fit_for_host(array[(select s from s72_ids)]) f),
  row('72727272-7272-4727-8727-727272727201'::uuid, 100)::text,
  'seeker_fit_for_host: the best home and its score');
select is(
  (select count(*) from (
     select r.user_id, r.listing_id, r.score from public.seeker_fit_for_host(array[(select s from s72_ids)]) r
     except
     (select b.user_id, b.listing_id, b.score
        from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b
       order by b.score desc nulls last, b.listing_id limit 1)) d),
  0::bigint, 'the best by-home row is seeker_fit_for_host''s row');
select is(
  (select (e ->> 'host_rule')::boolean
     from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b,
          jsonb_array_elements(b.factors) e
    where b.listing_id = '72727272-7272-4727-8727-727272727202' and e ->> 'key' = 'gender'),
  true, '"Why 49% fit" lists the gender rule as a host rule');
select is(
  (select e ->> 'state'
     from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b,
          jsonb_array_elements(b.factors) e
    where b.listing_id = '72727272-7272-4727-8727-727272727202' and e ->> 'key' = 'gender'),
  'miss', 'and marks it a miss');
select is(
  (select e -> 'mine'
     from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b,
          jsonb_array_elements(b.factors) e
    where b.listing_id = '72727272-7272-4727-8727-727272727203' and e ->> 'key' = 'gender'),
  'null'::jsonb, 'the seeker''s gender value is not sent to the owner');
select is(
  (select array_agg(e ->> 'key' order by e ->> 'key')
     from public.seeker_fit_reasons_for_host(array[(select s from s72_ids)]) r,
          jsonb_array_elements(r.factors) e),
  (select array_agg(e ->> 'key' order by e ->> 'key')
     from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b,
          jsonb_array_elements(b.factors) e
    where b.listing_id = '72727272-7272-4727-8727-727272727201'),
  'the reasons sheet and the per-home list show the same factors for the same home');
reset role;

-- 2. Two-way: the seeker sees the same number on each home -----------------
select tests.authenticate_as('s72_seeker');
set local role authenticated;
select is(
  (select array_agg(f.score order by f.listing_id)
     from public.flat_fit(array[
       '72727272-7272-4727-8727-727272727201', '72727272-7272-4727-8727-727272727202',
       '72727272-7272-4727-8727-727272727203', '72727272-7272-4727-8727-727272727204',
       '72727272-7272-4727-8727-727272727205']::uuid[]) f),
  array[100, 49, 97, 49, 88],
  'flat_fit (seeker side) equals the host-side score for every home');
reset role;

-- 3. Reasons follow the score's city rule (search city empty, profile city set)
update public.role_tenant set search_city = null where user_id = tests.get_supabase_uid('s72_seeker');
select tests.authenticate_as('s72_host');
set local role authenticated;
select is(
  (select f.score from public.seeker_fit_for_host(array[(select s from s72_ids)]) f),
  100, 'the score still comes from the profile city');
select is(
  (select e ->> 'state' from public.seeker_fit_reasons_for_host(array[(select s from s72_ids)]) r,
          jsonb_array_elements(r.factors) e where e ->> 'key' = 'location'),
  'full', 'and the reasons agree (no stray "other city" line)');
select ok(
  (select jsonb_array_length(r.factors) > 1 from public.seeker_fit_reasons_for_host(array[(select s from s72_ids)]) r),
  'the reasons list the real factors');
reset role;

-- 4. Edits are live: an undisclosed gender makes the rule unknown ----------
update public.account_identity set gender = 'undisclosed' where user_id = tests.get_supabase_uid('s72_seeker');
select tests.authenticate_as('s72_host');
set local role authenticated;
select is(
  (select b.score from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b
    where b.listing_id = '72727272-7272-4727-8727-727272727202'),
  100, 'gender undisclosed: the men-only rule is left out (80/80), not a miss');
select is(
  (select e ->> 'gap_side' from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)]) b,
          jsonb_array_elements(b.factors) e
    where b.listing_id = '72727272-7272-4727-8727-727272727202' and e ->> 'key' = 'gender'),
  'seeker', 'and the reasons say the seeker has not answered');
reset role;

-- 5. Suspended accounts get no score -------------------------------------
select tests.authenticate_as('s72_host');
set local role authenticated;
select is(
  (select count(*) from public.seeker_fit_for_host(array[(select g from s72_ids)])),
  1::bigint, 'an active seeker gets a row');
reset role;
update public.users set status = 'suspended' where id = tests.get_supabase_uid('s72_gone');
select tests.authenticate_as('s72_host');
set local role authenticated;
select is(
  (select count(*) from public.seeker_fit_for_host(array[(select g from s72_ids)])),
  0::bigint, 'a suspended seeker gets no score');
select is(
  (select count(*) from public.seeker_fit_by_home_for_host(array[(select g from s72_ids)])),
  0::bigint, 'and no per-home scores');
reset role;

-- 6. Another city ---------------------------------------------------------
update public.role_tenant set search_city = 'Pune' where user_id = tests.get_supabase_uid('s72_seeker');
update public.account_identity set current_city = 'Pune' where user_id = tests.get_supabase_uid('s72_seeker');
select tests.authenticate_as('s72_host');
set local role authenticated;
select is(
  (select count(*) from public.seeker_fit_by_home_for_host(array[(select s from s72_ids)])),
  0::bigint, 'a seeker in another city gets no score for this host');
reset role;

select ok(not has_function_privilege('authenticated', 'private.house_rule_factors(uuid,uuid,text[])', 'execute'),
  'the house-rule helper is private');

select * from finish();
rollback;
