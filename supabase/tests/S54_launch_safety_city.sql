-- Launch safety: Homi House checks on the server, visible to hosts, and the
-- same-city rule for host-side seeker lists.
-- Tests supabase/migrations/20261219120000_launch_safety_city.sql.
begin;
create extension if not exists pgtap with schema extensions;
select plan(36);

select tests.create_supabase_user('s54_owner', 's54_owner@example.test', '+919800005401');
select tests.create_supabase_user('s54_mate', 's54_mate@example.test', '+919800005402');
select tests.create_supabase_user('s54_man', 's54_man@example.test', '+919800005403');
select tests.create_supabase_user('s54_friend', 's54_friend@example.test', '+919800005404');
select tests.create_supabase_user('s54_stranger', 's54_stranger@example.test', '+919800005405');
select tests.create_supabase_user('s54_blocker', 's54_blocker@example.test', '+919800005406');
select tests.create_supabase_user('s54_viewer', 's54_viewer@example.test', '+919800005407');
select tests.create_supabase_user('s54_matched', 's54_matched@example.test', '+919800005408');
select tests.create_supabase_user('s54_host', 's54_host@example.test', '+919800005409');
select tests.create_supabase_user('s54_seek', 's54_seek@example.test', '+919800005410');
select tests.create_supabase_user('s54_hidden', 's54_hidden@example.test', '+919800005411');
select tests.create_supabase_user('s54_far', 's54_far@example.test', '+919800005412');
select tests.create_supabase_user('s54_optout', 's54_optout@example.test', '+919800005413');
select tests.clear_authentication();

-- Everyone's name, gender and profile city. Fictional people.
create temp table s54_people (k text, n text, g text, c text);
insert into s54_people values
  ('s54_owner',    'Ruhaani Qestrel', 'woman', 'Pune'),
  ('s54_mate',     'Tavisha Morwen',  'woman', 'Pune'),
  ('s54_man',      'Kairav Dunmoor',  'man',   'Pune'),
  ('s54_friend',   'Ishita Varlowe',  'woman', 'Pune'),
  ('s54_stranger', 'Mehrin Calloway', 'woman', 'Pune'),
  ('s54_blocker',  'Zoya Brenthal',   'woman', 'Pune'),
  ('s54_viewer',   'Anvika Telmar',   'woman', 'Pune'),
  ('s54_matched',  'Pihu Garroway',   'woman', 'Pune'),
  ('s54_host',     'Harsh Pellow',    'man',   'Pune'),
  ('s54_seek',     'Ritika Sanwal',   'woman', 'Pune'),
  ('s54_hidden',   'Naina Hidwell',   'woman', 'Pune'),
  ('s54_far',      'Devika Farrow',   'woman', 'Mumbai'),
  ('s54_optout',   'Lavanya Optar',   'woman', 'Pune');

insert into public.account_identity (user_id, public_name, gender, current_city)
select tests.get_supabase_uid(p.k), p.n, p.g, p.c from s54_people p
on conflict (user_id) do update
  set public_name = excluded.public_name, gender = excluded.gender,
      current_city = excluded.current_city;

-- Everyone but the host is an active tenant searching in their city.
insert into public.role_tenant (user_id, search_city)
select tests.get_supabase_uid(p.k), p.c from s54_people p where p.k <> 's54_host'
on conflict (user_id) do update set search_city = excluded.search_city;
insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(p.k), 'tenant'::public.registration_role,
       'active'::public.role_registration_status
  from s54_people p where p.k <> 's54_host'
on conflict (user_id, role) do update set status = excluded.status;

-- The owner wants women as flatmates.
insert into public.role_tenant_flatmate_wants (user_id, gender)
values (tests.get_supabase_uid('s54_owner'), 'women')
on conflict (user_id) do update set gender = excluded.gender;

-- Who knows whom: the owner liked the man and the blocker, the housemate
-- liked the friend, the owner matched with Pihu. The housemate blocked Zoya.
insert into public.interests (actor_user_id, target_type, target_id, action) values
  (tests.get_supabase_uid('s54_owner'), 'user', tests.get_supabase_uid('s54_man'), 'like'),
  (tests.get_supabase_uid('s54_owner'), 'user', tests.get_supabase_uid('s54_blocker'), 'like'),
  (tests.get_supabase_uid('s54_mate'), 'user', tests.get_supabase_uid('s54_friend'), 'like');
insert into public.matches (participant_a, participant_b)
values (least(tests.get_supabase_uid('s54_owner'), tests.get_supabase_uid('s54_matched')),
        greatest(tests.get_supabase_uid('s54_owner'), tests.get_supabase_uid('s54_matched')));
insert into public.blocks (blocker_id, blocked_user_id)
values (tests.get_supabase_uid('s54_mate'), tests.get_supabase_uid('s54_blocker'));

-- ── A2, A3: city from the profile, hidden by default ──────────────────
select tests.authenticate_as('s54_owner');
create temp table s54 as
select public.create_homi_house('Aundh flat', '4bhk', 'Mumbai', 'Aundh') h;
create temp table s54_open as
select (b ->> 'id')::uuid id, row_number() over (order by (r ->> 'position')::int) n
  from s54, jsonb_array_elements(h -> 'rooms') r, jsonb_array_elements(r -> 'beds') b
 where b -> 'occupant' = 'null'::jsonb or b -> 'occupant' is null;

select is((select h ->> 'city' from s54), 'Pune',
  'the house city comes from the profile, not the typed city');
select is((select h ->> 'is_listed' from s54), 'false', 'a new house starts hidden');
select is(public.homi_set_listed((select (h ->> 'id')::uuid from s54), null) ->> 'is_listed', 'false',
  'no answer keeps the house hidden');
select public.homi_set_listed((select (h ->> 'id')::uuid from s54), true);

-- ── A1: flatmate gender ──────────────────────────────────────────────
select tests.authenticate_as('s54_mate');
select public.join_homi_house((select h ->> 'join_code' from s54));
select is(public.my_homi_house() ->> 'id', (select h ->> 'id' from s54),
  'a woman joins a house that wants women with the code');

select tests.authenticate_as('s54_man');
select throws_ok(format('select public.join_homi_house(%L)', (select h ->> 'join_code' from s54)),
  '42501', 'This Homi House is looking for different flatmates, so you cannot join it.',
  'a man cannot join a house that wants women');
select is(public.homi_house_view((select (h ->> 'id')::uuid from s54)), null,
  'the house does not open for someone the preferences do not fit');
select is(jsonb_array_length(public.list_open_homi_houses('Pune')), 0,
  'and it is not listed for them');

select tests.authenticate_as('s54_viewer');
select is(jsonb_array_length(public.list_open_homi_houses('Mumbai')), 1,
  'the list uses the viewer''s profile city, not the typed city');
select isnt(public.homi_house_view((select (h ->> 'id')::uuid from s54)), null,
  'a woman in Pune can open the listed house');

-- ── A4: a block with a housemate who is not the owner ────────────────
select tests.authenticate_as('s54_blocker');
select is(public.homi_house_view((select (h ->> 'id')::uuid from s54)), null,
  'a block with a housemate hides the house');
select is(jsonb_array_length(public.list_open_homi_houses('Pune')), 0,
  'and leaves it out of the open beds list');
select throws_ok(format('select public.join_homi_house(%L)', (select h ->> 'join_code' from s54)),
  '42501', 'You cannot join this Homi House.', 'and the code does not let them in');

-- ── A5: invite search only finds people the house knows ──────────────
select tests.authenticate_as('s54_owner');
select is(jsonb_array_length(public.search_homi_people('Calloway')), 0,
  'search does not find a stranger');
select is(public.search_homi_people('Varlowe') -> 0 ->> 'user_id',
  tests.get_supabase_uid('s54_friend')::text, 'search finds someone a housemate liked');
select is(public.search_homi_people('Garroway') -> 0 ->> 'user_id',
  tests.get_supabase_uid('s54_matched')::text, 'search finds someone the owner matched with');
select is(jsonb_array_length(public.search_homi_people('Dunmoor')), 0,
  'search leaves out someone the house preferences do not fit');
select is(jsonb_array_length(public.search_homi_people('Brenthal')), 0,
  'search leaves out someone blocked with a housemate');

select throws_ok(format('select public.homi_invite(%L::uuid, %L::uuid)',
    (select id from s54_open where n = 1), tests.get_supabase_uid('s54_stranger')),
  '42501', null, 'a stranger cannot be invited by calling the function directly');
select throws_ok(format('select public.homi_invite(%L::uuid, %L::uuid)',
    (select id from s54_open where n = 1), tests.get_supabase_uid('s54_man')),
  '42501', 'This person does not fit the flatmate preferences of this house.',
  'someone the preferences do not fit cannot be invited');
select throws_ok(format('select public.homi_invite(%L::uuid, %L::uuid)',
    (select id from s54_open where n = 1), tests.get_supabase_uid('s54_blocker')),
  '42501', 'You cannot invite this person.', 'nobody blocked with a housemate can be invited');
select is(jsonb_array_length(public.homi_invite((select id from s54_open where n = 1),
    tests.get_supabase_uid('s54_friend')) -> 'invites'), 1,
  'someone a housemate liked can be invited');

-- ── A7: the alert goes only to people the house knows ─────────────────
select tests.clear_authentication();
select is(
  (select count(*)::int from public.notifications
    where user_id = tests.get_supabase_uid('s54_friend') and type = 'homi_invite'),
  1, 'the invited person gets the alert');
insert into public.homi_house_invites (house_id, from_user_id, to_user_id)
values ((select (h ->> 'id')::uuid from s54), tests.get_supabase_uid('s54_owner'),
        tests.get_supabase_uid('s54_stranger')),
       ((select (h ->> 'id')::uuid from s54), tests.get_supabase_uid('s54_owner'),
        tests.get_supabase_uid('s54_blocker'));
select is(
  (select count(*)::int from public.notifications
    where user_id = tests.get_supabase_uid('s54_stranger') and type = 'homi_invite'),
  0, 'no alert to someone the house does not know');
select is(
  (select count(*)::int from public.notifications
    where user_id = tests.get_supabase_uid('s54_blocker') and type = 'homi_invite'),
  0, 'no alert to someone blocked with a housemate');

select tests.authenticate_as('s54_blocker');
select is(jsonb_array_length(public.my_homi_invites()), 0,
  'an invite from a house with a block is not shown');
select throws_ok(format('select public.respond_homi_invite(%L::uuid, true)',
    (select i.id from public.homi_house_invites i
      where i.to_user_id = tests.get_supabase_uid('s54_blocker') and i.status = 'pending')),
  '42501', 'You cannot join this Homi House.', 'and it cannot be accepted');

-- ── A6: 10 invites a day ─────────────────────────────────────────────
select tests.authenticate_as('s54_mate');
do $$
begin
  for i in 1..10 loop
    perform public.homi_invite((select o.id from s54_open o where o.n = 2),
                               tests.get_supabase_uid('s54_matched'));
    perform public.homi_cancel_invite((
      select x.id from public.homi_house_invites x
       where x.to_user_id = tests.get_supabase_uid('s54_matched') and x.status = 'pending'));
  end loop;
end
$$;
select is(
  (select count(*)::int from public.homi_house_invites
    where from_user_id = tests.get_supabase_uid('s54_mate')),
  10, 'ten invites in a day go through');
select throws_ok(format('select public.homi_invite(%L::uuid, %L::uuid)',
    (select id from s54_open where n = 2), tests.get_supabase_uid('s54_matched')),
  'P0001', 'daily_limit', 'the eleventh invite that day is refused');

-- ── B, C: host-side seeker lists ─────────────────────────────────────
select tests.clear_authentication();
update public.role_tenant set visible_to_hosts = false
 where user_id = tests.get_supabase_uid('s54_hidden');

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status
) values
  ('54545454-5454-4545-8545-545454545401', tests.get_supabase_uid('s54_host'),
   'Baner two bedroom', 'Baner', 'Pune', 'apartment', 'furnished', 22000, 'published'),
  ('54545454-5454-4545-8545-545454545402', tests.get_supabase_uid('s54_host'),
   'Andheri flat draft', 'Andheri', 'Mumbai', 'apartment', 'furnished', 30000, 'draft');

insert into public.listing_requirements (
  user_id, city, localities, budget_min_inr, budget_max_inr, discoverable, status
) values
  (tests.get_supabase_uid('s54_seek'), 'Pune', array['Baner'], 15000, 30000, true, 'published'),
  (tests.get_supabase_uid('s54_hidden'), 'Pune', array['Baner'], 15000, 30000, true, 'published'),
  (tests.get_supabase_uid('s54_optout'), 'Pune', array['Baner'], 15000, 30000, false, 'published'),
  (tests.get_supabase_uid('s54_far'), 'Mumbai', array['Andheri'], 15000, 30000, true, 'published');

select tests.authenticate_as('s54_host');
select is(
  (select count(*)::int from public.host_live_seekers()
    where user_id = tests.get_supabase_uid('s54_seek')),
  1, 'a host sees a seeker in the city of their published home');
select is(
  (select count(*)::int from public.host_live_seekers()
    where user_id in (tests.get_supabase_uid('s54_hidden'), tests.get_supabase_uid('s54_optout'))),
  0, 'seekers who are not visible to hosts are left out');
select is(
  (select count(*)::int from public.host_live_seekers()
    where user_id = tests.get_supabase_uid('s54_far')),
  0, 'a seeker in another city is left out');
select is(
  (select array_agg(user_id) from public.seeker_fit_for_host(array[
     tests.get_supabase_uid('s54_seek'), tests.get_supabase_uid('s54_hidden'),
     tests.get_supabase_uid('s54_optout'), tests.get_supabase_uid('s54_far')])),
  array[tests.get_supabase_uid('s54_seek')],
  'only the visible same-city seeker gets a score row');
select is(
  (select count(*)::int from public.seekers_for_my_listings()
    where seeker_user_id = tests.get_supabase_uid('s54_seek')),
  1, 'the brief list shows a same-city opted-in brief');
select is(
  (select count(*)::int from public.seekers_for_my_listings()
    where seeker_user_id in (tests.get_supabase_uid('s54_hidden'),
                             tests.get_supabase_uid('s54_optout'),
                             tests.get_supabase_uid('s54_far'))),
  0, 'hidden, opted-out and other-city briefs are left out');
select is(
  (select count(*)::int from public.seekers_for_my_listings()
    where listing_id = '54545454-5454-4545-8545-545454545402'),
  0, 'a draft home is never matched');

select tests.clear_authentication();
select is(
  (select count(*)::int from public.tenant_brief
    where user_id in (tests.get_supabase_uid('s54_hidden'), tests.get_supabase_uid('s54_optout'))),
  0, 'the tenant brief read model leaves out seekers hidden from hosts');

select * from finish();
rollback;
