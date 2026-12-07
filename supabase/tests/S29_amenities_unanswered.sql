-- A home whose amenities were never answered leaves the amenities factor out
-- of the score (gap). A home that answered its amenities is scored as before.
begin;
select no_plan();
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s29_tenant', 's29_tenant@example.test', '+910000000291');
select tests.create_supabase_user('s29_host', 's29_host@example.test', '+910000000292');

insert into public.role_tenant (user_id, search_city, wanted_amenities)
values (tests.get_supabase_uid('s29_tenant'), 'Pune', array['wifi', 'gym']);

create temp table s29_ids (k text primary key, id uuid);
insert into s29_ids values ('none', gen_random_uuid()), ('some', gen_random_uuid());

insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status)
select id, tests.get_supabase_uid('s29_host'), 'S29 ' || k, 'Baner', 'Pune', 'apartment',
       (enum_range(null::public.furnishing))[1], 15000, 'published'
  from s29_ids;

-- 'some' answered amenities: it has wifi, not gym.
insert into public.property_features (property_id, feature_key, value)
values ((select id from s29_ids where k = 'some'), 'amenity:wifi', 'yes');

create temp table s29_res as
select i.k,
       (select f ->> 'credit'
          from jsonb_array_elements(r.factors) f
         where f ->> 'key' = 'amenities') credit,
       (select f ->> 'state'
          from jsonb_array_elements(r.factors) f
         where f ->> 'key' = 'amenities') state
  from s29_ids i
  cross join lateral private.flat_fit_as(tests.get_supabase_uid('s29_tenant'), array[i.id]) r;

select is((select credit from s29_res where k = 'none'), null,
  'amenities never answered by the home: left out of the score');
select is((select state from s29_res where k = 'none'), 'gap',
  'amenities never answered by the home: shown as a gap');
select is((select credit::numeric from s29_res where k = 'some'), 0.5::numeric,
  'home answered amenities: share of wanted amenities it has (1 of 2)');

select * from finish();
rollback;
