-- Production seed cleanup (go-live plan, 19 Dec 2026).
-- Runs on the local database with every migration and supabase/seed.sql applied.
begin;
select plan(13);

select ok(private.is_seed_email('roommate-011@example.test'), 'example.test is a seed address');
select ok(private.is_seed_email('qa+harish@homizi.in'), 'a qa+ mailbox is a seed address');
select ok(not private.is_seed_email('reviewer@homizi.in'), 'the store reviewer login is not a seed address');
select ok(not private.is_seed_email('someone@gmail.com'), 'a real address is not a seed address');

select ok(
  not has_function_privilege('anon', 'private.remove_seed_data_for_production(text)', 'execute')
  and not has_function_privilege('authenticated', 'private.remove_seed_data_for_production(text)', 'execute'),
  'app roles cannot run the cleanup'
);

select throws_ok(
  $$ select private.remove_seed_data_for_production('yes') $$,
  '22023', null, 'a wrong confirmation text is refused'
);

insert into private.staging_secrets (key, value) values ('s57_marker', 'x')
on conflict (key) do nothing;
select throws_ok(
  $$ select private.remove_seed_data_for_production('REMOVE SEED DATA FROM PRODUCTION') $$,
  '42501', null, 'a project with staging secrets is refused'
);
delete from private.staging_secrets;
delete from public.staging_flags;

select tests.create_supabase_user('s57_real', 's57.real@gmail.com', '+910000000571');
select throws_ok(
  $$ select private.remove_seed_data_for_production('REMOVE SEED DATA FROM PRODUCTION') $$,
  '42501', null, 'a project with a real account is refused'
);
delete from auth.users where lower(email) = 's57.real@gmail.com';

select tests.create_supabase_user('s57_reviewer', 'reviewer@homizi.in', '+910000000572');

select ok(
  (private.remove_seed_data_for_production('REMOVE SEED DATA FROM PRODUCTION') ->> 'ok')::boolean,
  'the cleanup runs on a project with only seed accounts and the reviewer'
);

select is(
  (select count(*)::int from auth.users where private.is_seed_email(email)),
  0, 'no seed account is left'
);
select is((select count(*)::int from public.properties), 0, 'no demo listing is left');
select ok(
  exists (select 1 from auth.users where lower(email) = 'reviewer@homizi.in')
  and (select count(*) from public.localities) > 0
  and (select count(*) from public.registration_fields) > 0,
  'the reviewer login and reference data stay'
);
select ok(
  not has_function_privilege('anon', 'public.staging_create_test_user(text)', 'execute'),
  'nobody can call the staging test sign-up afterwards'
);

select * from finish();
rollback;
