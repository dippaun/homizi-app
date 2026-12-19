-- Homi House invites: search, invite for a bed, accept, decline.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

select tests.create_supabase_user('s49_owner', 's49_owner@example.test', '+910000000491');
select tests.create_supabase_user('s49_mate', 's49_mate@example.test', '+910000000492');
select tests.create_supabase_user('s49_other', 's49_other@example.test', '+910000000493');
insert into public.account_identity (user_id, public_name)
values (tests.get_supabase_uid('s49_mate'), 'Zyvanna Qorte'),
       (tests.get_supabase_uid('s49_other'), 'Kabir Zyquell')
on conflict (user_id) do update set public_name = excluded.public_name;

-- Invites reach only active tenants the house knows (20261219120000): both
-- are tenants and the owner liked both.
insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(k), 'tenant'::public.registration_role,
       'active'::public.role_registration_status
  from unnest(array['s49_mate', 's49_other']) k
on conflict (user_id, role) do update set status = excluded.status;
insert into public.interests (actor_user_id, target_type, target_id, action) values
  (tests.get_supabase_uid('s49_owner'), 'user', tests.get_supabase_uid('s49_mate'), 'like'),
  (tests.get_supabase_uid('s49_owner'), 'user', tests.get_supabase_uid('s49_other'), 'like');

select tests.authenticate_as('s49_owner');
create temp table s49 as select public.create_homi_house('Baner flat', '2bhk', 'Pune') h;
grant select on s49 to authenticated;
create temp table s49_open as
select (b ->> 'id')::uuid id from s49, jsonb_array_elements(h -> 'rooms') r, jsonb_array_elements(r -> 'beds') b
 where b -> 'occupant' = 'null'::jsonb or b -> 'occupant' is null;
grant select on s49_open to authenticated;

select is(jsonb_array_length(public.search_homi_people('a')), 0, 'one letter finds nobody');
select is(public.search_homi_people('zyvan') -> 0 ->> 'name', 'Zyvanna Qorte', 'search finds people by name');
select is(public.search_homi_people('zyvan') -> 0 ->> 'user_id',
  tests.get_supabase_uid('s49_mate')::text, 'with their id for the invite');

select is(jsonb_array_length(public.homi_invite((select id from s49_open), tests.get_supabase_uid('s49_mate')) -> 'invites'),
  1, 'the owner invites Zyvanna for the open bed');
select throws_ok(format('select public.homi_invite(%L::uuid, %L::uuid)', (select id from s49_open), tests.get_supabase_uid('s49_other')),
  '23505', 'Someone is already invited for this bed.', 'one invite per bed');

select tests.authenticate_as('s49_other');
select is(jsonb_array_length(public.my_homi_invites()), 0, 'Kabir has no invite');

select tests.authenticate_as('s49_mate');
select is(jsonb_array_length(public.my_homi_invites()), 1, 'Zyvanna sees her invite');
select is(public.my_homi_invites() -> 0 -> 'house' ->> 'join_code', null, 'the invite does not show the code');
select is(public.my_homi_invites() -> 0 ->> 'room', 'Bedroom 2', 'the invite names the room');
select is((public.respond_homi_invite((public.my_homi_invites() -> 0 ->> 'id')::uuid, true) ->> 'beds_open')::int, 0,
  'accepting puts Zyvanna in the bed');
select is(public.my_homi_house() ->> 'name', 'Baner flat', 'Zyvanna is in the house');
select is(jsonb_array_length(public.my_homi_house() -> 'invites'), 0, 'the invite is no longer pending');

select tests.authenticate_as('s49_owner');
select is(jsonb_array_length(public.search_homi_people('zyvanna')), 0, 'people already in a house are not offered');

select * from finish();
rollback;
