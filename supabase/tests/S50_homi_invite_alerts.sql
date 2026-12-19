-- Homi House invite alerts: a new bed invite makes one 'homi_invite' notice
-- for the invited person, which push and email can send while it is open.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

select tests.create_supabase_user('s50_owner', 's50_owner@example.test', '+910000000501');
select tests.create_supabase_user('s50_mate', 's50_mate@example.test', '+910000000502');
select tests.create_supabase_user('s50_quiet', 's50_quiet@example.test', '+910000000503');
insert into public.account_identity (user_id, public_name)
values (tests.get_supabase_uid('s50_owner'), 'Rohanveer Qalt'),
       (tests.get_supabase_uid('s50_mate'), 'Ishaanvi Torqel'),
       (tests.get_supabase_uid('s50_quiet'), 'Meherzad Vonkar')
on conflict (user_id) do update set public_name = excluded.public_name;

-- s50_quiet has turned off Matches notices.
insert into public.notification_preferences (user_id, matches)
values (tests.get_supabase_uid('s50_quiet'), false)
on conflict (user_id) do update set matches = false;

-- Invites reach only active tenants the house knows (20261219120000): both
-- are tenants and the owner liked both.
insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(k), 'tenant'::public.registration_role,
       'active'::public.role_registration_status
  from unnest(array['s50_mate', 's50_quiet']) k
on conflict (user_id, role) do update set status = excluded.status;
insert into public.interests (actor_user_id, target_type, target_id, action) values
  (tests.get_supabase_uid('s50_owner'), 'user', tests.get_supabase_uid('s50_mate'), 'like'),
  (tests.get_supabase_uid('s50_owner'), 'user', tests.get_supabase_uid('s50_quiet'), 'like');

select is(public.notification_category('homi_invite'), 'matches',
  'invite alerts sit under Matches');
select ok(public.notification_payload_ok(
  jsonb_build_object('invite_id', '50505050-5050-4050-8050-505050505001')),
  'an invite id alone is a safe payload');
select ok(not public.notification_payload_ok(
  jsonb_build_object('invite_id', '50505050-5050-4050-8050-505050505001',
                     'phone', '+919999999999')),
  'a payload with a phone number is refused');

select tests.authenticate_as('s50_owner');
create temp table s50 as
select public.create_homi_house('Wakad flat', '3bhk', 'Pune', 'Wakad') h;
create temp table s50_open as
select (b ->> 'id')::uuid id, row_number() over () n
from s50, jsonb_array_elements(h -> 'rooms') r, jsonb_array_elements(r -> 'beds') b
where b -> 'occupant' = 'null'::jsonb or b -> 'occupant' is null;

select public.homi_invite((select id from s50_open where n = 1), tests.get_supabase_uid('s50_mate'));
select tests.clear_authentication();

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s50_mate') and type = 'homi_invite'),
  1, 'the invited person gets one invite notice');
select is(
  (select payload_minimal from public.notifications
   where user_id = tests.get_supabase_uid('s50_mate') and type = 'homi_invite'),
  jsonb_build_object('invite_id',
    (select id from public.homi_house_invites
     where to_user_id = tests.get_supabase_uid('s50_mate'))::text),
  'the notice carries only the invite id');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s50_owner') and type = 'homi_invite'),
  0, 'the person who invites gets nothing');

create temp table s50_copy as
select public.push_payload(n.id) c
from public.notifications n
where n.user_id = tests.get_supabase_uid('s50_mate') and n.type = 'homi_invite';

select is((select c ->> 'send' from s50_copy), 'true', 'an open invite is sent by push and email');
select is((select c ->> 'title' from s50_copy),
  'Rohanveer invited you to a bed in their Homi House', 'the title names who invited them');
select is((select c ->> 'body' from s50_copy),
  'The house is in Wakad. Accept or decline on your Home.', 'the body names the locality, never the code');
select is((select c ->> 'link' from s50_copy), '/home', 'the alert opens Home, where the invite card is');
select is(
  (select strpos(upper(c::text), h.join_code)
   from s50_copy, public.homi_houses h
   where h.owner_user_id = tests.get_supabase_uid('s50_owner')),
  0, 'nothing in the push or email copy holds the join code');

-- Inviting the same person for another bed of the same house does not send again.
select tests.authenticate_as('s50_owner');
select public.homi_invite((select id from s50_open where n = 2), tests.get_supabase_uid('s50_mate'));
-- Someone with Matches notices off gets no invite notice.
select public.homi_invite((select id from s50_open where n = 1), tests.get_supabase_uid('s50_quiet'));
select tests.clear_authentication();

select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s50_mate') and type = 'homi_invite'),
  1, 'a re-invite to another bed is not sent twice');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s50_quiet') and type = 'homi_invite'),
  0, 'Matches notices off means no invite notice');

-- Once the invite is declined, a late push or email is skipped.
select tests.authenticate_as('s50_mate');
select public.respond_homi_invite(
  (select id from public.homi_house_invites
   where to_user_id = tests.get_supabase_uid('s50_mate') and status = 'pending'), false);
select tests.clear_authentication();

select is(
  (select public.push_payload(n.id) ->> 'reason'
   from public.notifications n
   where n.user_id = tests.get_supabase_uid('s50_mate') and n.type = 'homi_invite'),
  'stale', 'an answered invite is not pushed or emailed late');

select * from finish();
rollback;
