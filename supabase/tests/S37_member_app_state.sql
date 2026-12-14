-- Per-member app state lives in the database and is private to its owner.
begin;
create extension if not exists pgtap;
select plan(7);

select tests.create_supabase_user('s37_a');
select tests.create_supabase_user('s37_b');

select tests.authenticate_as('s37_a');
set local role authenticated;

select lives_ok(
  $$insert into public.member_app_state (user_id, key, value)
    values (auth.uid(), 'flutter.homizi.priorities_tenant', '{"order":["budget","commute"]}')$$,
  'a member saves their own value');
select lives_ok(
  $$insert into public.member_app_state (user_id, key, value)
    values (auth.uid(), 'flutter.homizi.priorities_tenant', '{"order":["commute"]}')
    on conflict (user_id, key) do update set value = excluded.value$$,
  'saving again replaces it');
select is(
  (select value from public.member_app_state where key = 'flutter.homizi.priorities_tenant'),
  '{"order":["commute"]}', 'the latest value is read back');
select throws_ok(
  $$insert into public.member_app_state (user_id, key, value)
    values (tests.get_supabase_uid('s37_b'), 'x', 'y')$$,
  '42501', null, 'nobody writes another member''s state');
select throws_ok(
  $$insert into public.member_app_state (user_id, key, value) values (auth.uid(), 'bad key!', 'y')$$,
  '23514', null, 'keys are plain names');

reset role;
select tests.authenticate_as('s37_b');
set local role authenticated;
select is(
  (select count(*)::int from public.member_app_state), 0,
  'another member sees none of it');
reset role;
select tests.clear_authentication();

select is(
  (select count(*)::int from public.member_app_state
   where user_id = tests.get_supabase_uid('s37_a')),
  1, 'one row per key');

select * from finish();
rollback;
