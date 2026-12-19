-- Homi House accept alert: when an invite is accepted, the person who sent
-- it gets one 'homi_invite_accepted' notice, which push and email can send.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

select tests.create_supabase_user('s52_owner', 's52_owner@example.test', '+910000000521');
select tests.create_supabase_user('s52_mate', 's52_mate@example.test', '+910000000522');
select tests.create_supabase_user('s52_other', 's52_other@example.test', '+910000000523');
insert into public.account_identity (user_id, public_name)
values (tests.get_supabase_uid('s52_owner'), 'Kavyansh Morel'),
       (tests.get_supabase_uid('s52_mate'), 'Tanushree Velkar'),
       (tests.get_supabase_uid('s52_other'), 'Advaitya Ranjole')
on conflict (user_id) do update set public_name = excluded.public_name;

-- Invites reach only active tenants the house knows (20261219120000): both
-- are tenants and the owner liked both.
insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(k), 'tenant'::public.registration_role,
       'active'::public.role_registration_status
  from unnest(array['s52_mate', 's52_other']) k
on conflict (user_id, role) do update set status = excluded.status;
insert into public.interests (actor_user_id, target_type, target_id, action) values
  (tests.get_supabase_uid('s52_owner'), 'user', tests.get_supabase_uid('s52_mate'), 'like'),
  (tests.get_supabase_uid('s52_owner'), 'user', tests.get_supabase_uid('s52_other'), 'like');

select is(public.notification_category('homi_invite_accepted'), 'matches',
  'accept alerts sit under Matches');

select tests.authenticate_as('s52_owner');
create temp table s52 as
select public.create_homi_house('Kothrud flat', '3bhk', 'Pune', 'Kothrud') h;
create temp table s52_open as
select (b ->> 'id')::uuid id, row_number() over () n
from s52, jsonb_array_elements(h -> 'rooms') r, jsonb_array_elements(r -> 'beds') b
where b -> 'occupant' = 'null'::jsonb or b -> 'occupant' is null;
select public.homi_invite((select id from s52_open where n = 1), tests.get_supabase_uid('s52_mate'));
select public.homi_invite((select id from s52_open where n = 2), tests.get_supabase_uid('s52_other'));
select tests.clear_authentication();

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s52_owner') and type = 'homi_invite_accepted'),
  0, 'nothing reaches the inviter before anyone answers');

-- s52_other declines: no accept alert.
select tests.authenticate_as('s52_other');
select public.respond_homi_invite(
  (select id from public.homi_house_invites
   where to_user_id = tests.get_supabase_uid('s52_other') and status = 'pending'), false);
select tests.clear_authentication();

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s52_owner') and type = 'homi_invite_accepted'),
  0, 'a decline does not send an accept alert');

-- s52_mate accepts.
select tests.authenticate_as('s52_mate');
select public.respond_homi_invite(
  (select id from public.homi_house_invites
   where to_user_id = tests.get_supabase_uid('s52_mate') and status = 'pending'), true);
select tests.clear_authentication();

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s52_owner') and type = 'homi_invite_accepted'),
  1, 'the inviter gets one accept notice');
select is(
  (select payload_minimal from public.notifications
   where user_id = tests.get_supabase_uid('s52_owner') and type = 'homi_invite_accepted'),
  jsonb_build_object('invite_id',
    (select id from public.homi_house_invites
     where to_user_id = tests.get_supabase_uid('s52_mate'))::text),
  'the notice carries only the invite id');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s52_mate') and type = 'homi_invite_accepted'),
  0, 'the person who accepted gets no accept notice');

create temp table s52_copy as
select public.push_payload(n.id) c
from public.notifications n
where n.user_id = tests.get_supabase_uid('s52_owner') and n.type = 'homi_invite_accepted';

select is((select c ->> 'send' from s52_copy), 'true', 'the accept alert is sent by push and email');
select is((select c ->> 'title' from s52_copy),
  'Tanushree joined your Homi House', 'the title names who joined');
select is((select c ->> 'body' from s52_copy),
  'They took the bed you offered. See them on the plan.', 'the body points to the plan');
select is((select c ->> 'link' from s52_copy), '/homi-house', 'the alert opens the house');
select is(
  (select strpos(upper(c::text), h.join_code)
   from s52_copy, public.homi_houses h
   where h.owner_user_id = tests.get_supabase_uid('s52_owner')),
  0, 'nothing in the push or email copy holds the join code');

-- The invite alert test still holds: the invited person's invite notice
-- goes stale once accepted.
select is(
  (select public.push_payload(n.id) ->> 'reason'
   from public.notifications n
   where n.user_id = tests.get_supabase_uid('s52_mate') and n.type = 'homi_invite'),
  'stale', 'the answered invite is not pushed late');

-- Setting the status again does not send a second alert.
update public.homi_house_invites set status = 'accepted'
 where to_user_id = tests.get_supabase_uid('s52_mate');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s52_owner') and type = 'homi_invite_accepted'),
  1, 'an accepted invite is announced once');

select * from finish();
rollback;
