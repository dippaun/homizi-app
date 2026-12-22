-- QA 23 Dec 2026, bug 10: host seeker lists leave out test and placeholder
-- accounts, and the counts still equal the lists.
-- Tests supabase/migrations/20261223110000_qa_data_seeker_names.sql.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

select tests.create_supabase_user('s71_host', 's71_host@example.test', '+919800007101');
select tests.create_supabase_user('s71_real', 's71_real@example.test', '+919800007102');
select tests.create_supabase_user('s71_test', 's71_test@example.test', '+919800007103');
select tests.create_supabase_user('s71_blank', 's71_blank@example.test', '+919800007104');
select tests.create_supabase_user('s71_demo', 's71_demo@example.test', '+919800007105');
select tests.clear_authentication();

-- Fictional people; three are placeholder accounts.
create temp table s71_people (k text, n text);
insert into s71_people values
  ('s71_host',  'Ojasvi Merrow'),
  ('s71_real',  'Tanvika Rell'),
  ('s71_test',  'test user'),
  ('s71_blank', 'K.'),
  ('s71_demo',  'Fresh Demo');

insert into public.account_identity (user_id, public_name, current_city)
select tests.get_supabase_uid(p.k), p.n, 'Pune' from s71_people p
on conflict (user_id) do update
  set public_name = excluded.public_name, current_city = excluded.current_city;

insert into public.role_tenant (user_id, search_city, looking_for)
select tests.get_supabase_uid(p.k), 'Pune', array['pg']
  from s71_people p where p.k <> 's71_host'
on conflict (user_id) do update
  set search_city = excluded.search_city, looking_for = excluded.looking_for;
insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(p.k), 'tenant'::public.registration_role,
       'active'::public.role_registration_status
  from s71_people p where p.k <> 's71_host'
on conflict (user_id, role) do update set status = excluded.status;

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status
) values
  ('71717171-7171-4717-8717-717171717101', tests.get_supabase_uid('s71_host'),
   'Aundh flat', 'Aundh', 'Pune', 'apartment', 'furnished', 9000, 'published');

-- ── The name rule ────────────────────────────────────────────────────
select ok(private.seeker_name_ok('Tanvika Rell'), 'a real name is shown');
select ok(not private.seeker_name_ok('test user'), 'a test name is not');
select ok(not private.seeker_name_ok('  '), 'a blank name is not');
select ok(private.seeker_name_ok('Testa Fernandes') and private.seeker_name_ok('Freshta Ali'),
  'names that only start like a placeholder word are kept');

-- private.* is not callable by signed-in users: check reach first.
select is(
  private.host_seeker_reach(tests.get_supabase_uid('s71_host'), tests.get_supabase_uid('s71_test')),
  null, 'a placeholder account does not reach the host''s list');
select is(
  private.host_seeker_reach(tests.get_supabase_uid('s71_host'), tests.get_supabase_uid('s71_real')),
  'list', 'the real seeker does');

-- ── Lists and counts ─────────────────────────────────────────────────
select tests.authenticate_as('s71_host');

select ok(
  exists (select 1 from public.host_live_seekers()
           where user_id = tests.get_supabase_uid('s71_real')),
  'the host sees the real seeker');
select is(
  (select count(*)::int from public.host_live_seekers()
    where user_id in (tests.get_supabase_uid('s71_test'),
                      tests.get_supabase_uid('s71_blank'),
                      tests.get_supabase_uid('s71_demo'))),
  0, 'the placeholder accounts are not listed');
select is(
  (select seekers from public.host_seeker_demand()),
  (select count(distinct user_id)::int from public.host_live_seekers()),
  'the count equals the list');
select is(
  (select pg_seekers from public.host_seeker_demand()),
  (select count(distinct user_id)::int from public.host_live_seekers()
    where property_types && array['pg', 'shared_room']),
  'the PG count equals the PG list');

select * from finish();
rollback;
