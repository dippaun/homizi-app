-- Deep (13 Dec 2026): human near-matches score, homes sit in the right city,
-- interests point at real things.
begin;
select no_plan();

select tests.create_supabase_user('s35_host', 's35_host@example.test', '+910000000351');
select tests.create_supabase_user('s35_tenant', 's35_tenant@example.test', '+910000000352');

insert into public.role_tenant (user_id, search_city, looking_for, parking_pref,
                                budget_min_inr, budget_max_inr, bhk_preference, furnishing_preference)
values (tests.get_supabase_uid('s35_tenant'), 'Ahmedabad', '{entire_home}', 'bike',
        15000, 30000, '{2bhk}', '{semi_furnished}')
on conflict (user_id) do update
  set search_city = excluded.search_city, looking_for = excluded.looking_for,
      parking_pref = excluded.parking_pref, budget_min_inr = excluded.budget_min_inr,
      budget_max_inr = excluded.budget_max_inr, bhk_preference = excluded.bhk_preference,
      furnishing_preference = excluded.furnishing_preference;

insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status)
values
  ('35353535-3535-4535-8535-353535353501', tests.get_supabase_uid('s35_host'),
   'Big furnished flat', 'Satellite', 'Ahmedabad', 'apartment', 'furnished', 9000, 'published'),
  ('35353535-3535-4535-8535-353535353502', tests.get_supabase_uid('s35_host'),
   'Kothrud flat', 'Kothrud', 'Ahmedabad', 'apartment', 'furnished', 20000, 'published');
insert into public.property_features (property_id, feature_key, value) values
  ('35353535-3535-4535-8535-353535353501', 'wizard:parking', 'car'),
  ('35353535-3535-4535-8535-353535353501', 'bedrooms', '3');

create temp table s35_fx as
select e ->> 'key' as key, (e ->> 'credit')::numeric as credit
  from private.flat_fit_as(tests.get_supabase_uid('s35_tenant'),
                           array['35353535-3535-4535-8535-353535353501'::uuid]) f,
       jsonb_array_elements(f.factors) e;

select is((select credit from s35_fx where key = 'parking'), 1::numeric,
          'bike wanted, car spot: a match');
select is((select credit from s35_fx where key = 'budget'), 1::numeric,
          'a home under budget is not marked down');
select is((select credit from s35_fx where key = 'furnishing'), 1::numeric,
          'more furnished than asked: full credit');
select is((select credit from s35_fx where key = 'bhk'), 0.75::numeric,
          'one room bigger than asked: most of the credit');

select is((select city from public.properties where id = '35353535-3535-4535-8535-353535353502'),
          'Pune', 'a Kothrud home is stored in Pune, whatever city was typed');
update public.properties set city = 'Ahmedabad'
 where id = '35353535-3535-4535-8535-353535353502';
select is((select city from public.properties where id = '35353535-3535-4535-8535-353535353502'),
          'Pune', 'and it cannot be moved back to the wrong city');
select is((select city from public.properties where id = '35353535-3535-4535-8535-353535353501'),
          'Ahmedabad', 'a home whose locality is in its city keeps it');

select throws_ok(
  $$ insert into public.interests (actor_user_id, target_type, target_id, action)
     values (tests.get_supabase_uid('s35_tenant'), 'property',
             '00000000-0000-4000-8000-000000000000', 'like') $$,
  '23503', null, 'a like must point at a home that exists');

select throws_ok(
  $$ insert into public.properties (host_user_id, title, locality, city, property_type, furnishing, rent_inr,
                                    status, approx_latitude, approx_longitude)
     values (tests.get_supabase_uid('s35_host'), 'Far away', 'Soho', 'London', 'apartment', 'furnished', 9000,
             'draft', 51.5, -0.1) $$,
  '23514', null, 'approximate coordinates must be in India');

select throws_ok(
  $$ update public.account_identity set current_city = 'Pune<script>'
      where user_id = tests.get_supabase_uid('s35_tenant') $$,
  '23514', null, 'the account city is a plain name');

select is(
  (select count(*)::int from pg_constraint c
    where c.contype = 'f' and c.connamespace = 'public'::regnamespace
      and not exists (select 1 from pg_index i
                       where i.indrelid = c.conrelid and i.indkey[0] = c.conkey[1])),
  0, 'every foreign key has an index');

-- A visitor in another city sees every profile photo.
insert into public.account_identity (user_id, current_city)
values (tests.get_supabase_uid('s35_host'), 'Pune')
on conflict (user_id) do update set current_city = excluded.current_city;
insert into public.profile_photos (user_id, position, storage_path) values
  (tests.get_supabase_uid('s35_host'), 1, tests.get_supabase_uid('s35_host')::text || '/a.jpg'),
  (tests.get_supabase_uid('s35_host'), 2, tests.get_supabase_uid('s35_host')::text || '/b.jpg');
select tests.authenticate_as('s35_tenant');
set local role authenticated;
select is(
  jsonb_array_length(public.profile_media(tests.get_supabase_uid('s35_host')) -> 'photos'),
  2, 'a visitor from another city sees all photos');
reset role;

select * from finish();
rollback;
