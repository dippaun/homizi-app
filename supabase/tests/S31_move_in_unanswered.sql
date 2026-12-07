-- A home whose available-from date was never answered leaves the move-in
-- factor out of the score (gap), instead of counting it as "available today"
-- (Full 100). A home that answered its date is scored as before.
begin;
select no_plan();
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s31_tenant', 's31_tenant@example.test', '+910000000311');
select tests.create_supabase_user('s31_host', 's31_host@example.test', '+910000000312');

insert into public.role_tenant (user_id, search_city, move_in_date, move_in_flexibility)
values (tests.get_supabase_uid('s31_tenant'), 'Pune', date '2027-01-10', 'flexible');

create temp table s31_ids (k text primary key, id uuid);
insert into s31_ids values ('none', gen_random_uuid()), ('dated', gen_random_uuid());

insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status, available_from)
select id, tests.get_supabase_uid('s31_host'), 'S31 ' || k, 'Baner', 'Pune', 'apartment',
       (enum_range(null::public.furnishing))[1], 15000, 'published',
       case when k = 'dated' then date '2027-01-05' end
  from s31_ids;

create temp table s31_res as
select i.k,
       (select f ->> 'credit'
          from jsonb_array_elements(r.factors) f
         where f ->> 'key' = 'move_in') credit,
       (select f ->> 'state'
          from jsonb_array_elements(r.factors) f
         where f ->> 'key' = 'move_in') state
  from s31_ids i
  cross join lateral private.flat_fit_as(tests.get_supabase_uid('s31_tenant'), array[i.id]) r;

select is((select credit from s31_res where k = 'none'), null,
  'available-from never answered by the home: move-in left out of the score');
select is((select state from s31_res where k = 'none'), 'gap',
  'available-from never answered by the home: move-in shown as a gap');
select is((select credit::numeric from s31_res where k = 'dated'), 1::numeric,
  'available-from answered and on time: move-in still Full');

select * from finish();
rollback;
