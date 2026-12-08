-- A seeker who asked for a private room is credited for a separate room in a
-- 2BHK flat, still credited for a private_room home, and still not credited
-- for a whole apartment. A seeker who asked for a whole home gets no credit
-- for a room in a flat (unchanged).
begin;
select no_plan();
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s32_room', 's32_room@example.test', '+910000000321');
select tests.create_supabase_user('s32_whole', 's32_whole@example.test', '+910000000322');
select tests.create_supabase_user('s32_host', 's32_host@example.test', '+910000000323');

insert into public.role_tenant (user_id, search_city, looking_for) values
  (tests.get_supabase_uid('s32_room'), 'Pune', array['private_room']),
  (tests.get_supabase_uid('s32_whole'), 'Pune', array['entire_home']);

create temp table s32_ids (k text primary key, id uuid, ptype text);
insert into s32_ids values
  ('private', gen_random_uuid(), 'private_room'),
  ('in2', gen_random_uuid(), 'room_in_2bhk'),
  ('in3', gen_random_uuid(), 'room_in_3bhk'),
  ('flat', gen_random_uuid(), 'apartment');

insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status)
select id, tests.get_supabase_uid('s32_host'), 'S32 ' || k, 'Baner', 'Pune', ptype::public.property_type,
       (enum_range(null::public.furnishing))[1], 15000, 'published'
  from s32_ids;

create temp table s32_res as
select u.who, i.k,
       (select f ->> 'credit' from jsonb_array_elements(r.factors) f where f ->> 'key' = 'property_type') credit
  from (values ('s32_room'), ('s32_whole')) u(who)
  cross join s32_ids i
  cross join lateral private.flat_fit_as(tests.get_supabase_uid(u.who), array[i.id]) r;

select is((select credit::numeric from s32_res where who = 's32_room' and k = 'private'), 1::numeric,
  'private room seeker: private_room home is Full');
select is((select credit::numeric from s32_res where who = 's32_room' and k = 'in2'), 1::numeric,
  'private room seeker: a room in a 2BHK is Full');
select is((select credit::numeric from s32_res where who = 's32_room' and k = 'in3'), 1::numeric,
  'private room seeker: a room in a 3BHK is Full');
select is((select credit::numeric from s32_res where who = 's32_room' and k = 'flat'), 0::numeric,
  'private room seeker: a whole apartment is still a Miss');
select is((select credit::numeric from s32_res where who = 's32_whole' and k = 'in2'), 0::numeric,
  'whole home seeker: a room in a flat is still a Miss');
select is((select credit::numeric from s32_res where who = 's32_whole' and k = 'flat'), 1::numeric,
  'whole home seeker: a whole apartment is still Full');

select * from finish();
rollback;
