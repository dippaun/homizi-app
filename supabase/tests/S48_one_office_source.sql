-- One office or college place per person: tests
-- supabase/migrations/20261215120000_one_office_source.sql and
-- 20261215121000_office_commute_cache.sql.
begin;
create extension if not exists pgtap;
select plan(11);

select tests.create_supabase_user('s47_tenant');
select tests.create_supabase_user('s47_host');

insert into public.account_identity (user_id, public_name)
values (tests.get_supabase_uid('s47_tenant'), 'S48 Tenant')
on conflict (user_id) do nothing;
insert into public.role_tenant (user_id)
values (tests.get_supabase_uid('s47_tenant')) on conflict (user_id) do nothing;

insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status, address_visibility,
                               approx_latitude, approx_longitude)
values ('47474747-4747-4747-8747-474747474701', tests.get_supabase_uid('s47_host'),
        'Baner flat', 'Baner', 'Pune', 'apartment', 'furnished', 21000,
        'published', 'locality_only', 18.5590, 73.7868);

select tests.authenticate_as('s47_tenant');
set local role authenticated;

-- 1. First save: place with coordinates.
select is((public.save_my_office(p_area => 'Hinjewadi Phase 1', p_place_id => 'p1',
            p_latitude => 18.5912, p_longitude => 73.7389) ->> 'has_coordinates'),
          'true', 'a place with coordinates saves');

-- 2. The company name goes on the same row; the place is untouched.
select is((public.save_my_office(p_organisation_name => 'Acme Pvt Ltd') ->> 'area'),
          'Hinjewadi Phase 1', 'the company name does not change the place');

-- 3. The old column follows (mirror) so old screens keep working.
reset role;
select is((select organisation_name from public.role_tenant
            where user_id = tests.get_supabase_uid('s47_tenant')),
          'Acme Pvt Ltd', 'role_tenant.organisation_name mirrors the one place');

-- 4. A new place typed without coordinates drops the old coordinates.
select tests.authenticate_as('s47_tenant');
set local role authenticated;
select is((public.save_my_office(p_area => 'Kothrud') ->> 'has_coordinates'),
          'false', 'a new place never keeps the old coordinates');

-- 5. Both coordinates or neither.
select throws_ok($$select public.save_my_office(p_latitude => 18.5)$$, '22023',
                 'Send both latitude and longitude, or neither', 'half a coordinate is refused');

-- 6. Straight-line estimate equals the formula inside flat_fit.
select public.save_my_office(p_area => 'Hinjewadi Phase 1', p_place_id => 'p1',
                             p_latitude => 18.5912, p_longitude => 73.7389,
                             p_transport_mode => 'two_wheeler');
-- private.* is not visible to the app role; compare as the owner (same user).
reset role;
select is((select estimated_minutes from public.commute_to_my_office(
             array['47474747-4747-4747-8747-474747474701']::uuid[])),
          private.commute_minutes(private.km(18.5912, 73.7389, 18.5590, 73.7868), 'two_wheeler'),
          'card minutes use the same formula as the Commute factor');

-- 7. A measured time replaces the estimate.
set local role authenticated;
select public.save_measured_commute('47474747-4747-4747-8747-474747474701', 23, 6400);
select is((select measured_minutes from public.commute_to_my_office(
             array['47474747-4747-4747-8747-474747474701']::uuid[])),
          23, 'the saved Google time is returned');

-- 8. Moving the office makes the saved time stale (ignored, not shown).
select public.save_my_office(p_area => 'Kothrud', p_place_id => 'p2',
                             p_latitude => 18.5074, p_longitude => 73.8077);
select is((select measured_minutes from public.commute_to_my_office(
             array['47474747-4747-4747-8747-474747474701']::uuid[])),
          null, 'a time measured for the old office is not reused');

-- 9. Nobody else can write my cache.
select throws_ok($$insert into public.office_commute_cache
  (office_id, listing_id, transport_mode, minutes, meters, office_lat, office_lng, listing_lat, listing_lng)
  values (gen_random_uuid(), '47474747-4747-4747-8747-474747474701', 'car', 5, 5, 1, 1, 1, 1)$$,
  '42501', null, 'the app cannot write the cache directly');

-- 10. The one-time "ask again" flag is cleared once both answers come in.
reset role;
insert into public.member_app_state (user_id, key, value)
values (tests.get_supabase_uid('s47_tenant'), 'homizi.commute_reask', 'pending')
on conflict (user_id, key) do update set value = 'pending';
select tests.authenticate_as('s47_tenant');
set local role authenticated;
select public.save_my_office(p_transport_mode => 'car');
select is((select value from public.member_app_state
            where user_id = tests.get_supabase_uid('s47_tenant') and key = 'homizi.commute_reask'),
          'pending', 'one answer alone does not end the ask-again prompt');
select public.save_my_office(p_transport_mode => 'two_wheeler', p_max_commute_minutes => 30);
select is((select value from public.member_app_state
            where user_id = tests.get_supabase_uid('s47_tenant') and key = 'homizi.commute_reask'),
          'done', 'answering travel mode and longest trip ends the ask-again prompt');

select * from finish();
rollback;
