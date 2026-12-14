-- PENDING test for supabase/pending/20261214231500_roommate_seekers_rank_by_fit.sql
-- (move to supabase/tests/ with the migration once Deep approves it).
--
-- Find Roomie lists seekers ranked by the rules engine: the card "score" is
-- flatmate_fit, the order is two-way mutual_fit, a must-have miss ranks
-- below a full fit, and another city stays at 0 and last.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

select tests.create_supabase_user('s46_me', 's46_me@example.test', '+910000000461');
select tests.create_supabase_user('s46_veg', 's46_veg@example.test', '+910000000462');
select tests.create_supabase_user('s46_nonveg', 's46_nonveg@example.test', '+910000000463');
select tests.create_supabase_user('s46_far', 's46_far@example.test', '+910000000464');

create temp table s46_people (handle text, first text, city text, food text) on commit drop;
insert into s46_people values
  ('s46_me', 'Meera', 'Pune', 'veg'),
  ('s46_veg', 'Vani', 'Pune', 'veg'),
  ('s46_nonveg', 'Nikhil', 'Pune', 'non_veg'),
  ('s46_far', 'Farah', 'Mumbai', 'veg');

update public.users set status = 'active'
where id in (select tests.get_supabase_uid(handle) from s46_people);

insert into public.account_identity (user_id, first_name, public_name, current_city)
select tests.get_supabase_uid(handle), first, first || ' Joshi', city from s46_people
on conflict (user_id) do update
  set first_name = excluded.first_name, public_name = excluded.public_name,
      current_city = excluded.current_city;

insert into public.profiles (user_id, display_name, first_name)
select tests.get_supabase_uid(handle), first, first from s46_people
on conflict (user_id) do update set first_name = excluded.first_name;
update public.profiles set last_active_at = now()
where user_id in (select tests.get_supabase_uid(handle) from s46_people);

insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(handle), 'tenant', 'active' from s46_people
on conflict do nothing;

insert into public.role_tenant (
  user_id, looking_for, search_city, preferred_localities, budget_min_inr,
  budget_max_inr, discoverable_as_flatmate
)
select tests.get_supabase_uid(handle), array['flatmate'], city, array['Kothrud'],
       12000, 20000, true
from s46_people
on conflict (user_id) do update
  set search_city = excluded.search_city,
      preferred_localities = excluded.preferred_localities,
      budget_min_inr = excluded.budget_min_inr,
      budget_max_inr = excluded.budget_max_inr,
      discoverable_as_flatmate = excluded.discoverable_as_flatmate;

insert into public.role_tenant_lifestyle (user_id, food)
select tests.get_supabase_uid(handle), food from s46_people
on conflict (user_id) do update set food = excluded.food;

-- Profile quality gate: fixture people are complete.
insert into public.profile_photos (user_id, position, storage_path)
select tests.get_supabase_uid(handle), 1, tests.get_supabase_uid(handle)::text || '/portrait.jpg'
from s46_people
on conflict do nothing;
insert into public.profile_prompts (user_id, prompt_key, answer)
select tests.get_supabase_uid(handle), 'sunday_at_home', 'Chai, a long walk by the river and home-cooked poha.'
from s46_people
on conflict do nothing;

-- Meera wants a vegetarian flatmate, as a must-have, ranked first.
insert into public.role_tenant_flatmate_wants (user_id, food)
values (tests.get_supabase_uid('s46_me'), 'veg_only')
on conflict (user_id) do update set food = excluded.food;
insert into public.match_preferences (user_id, side, ranked, must_have)
values (tests.get_supabase_uid('s46_me'), 'flatmate', array['food', 'budget'], array['food'])
on conflict (user_id, side) do update
  set ranked = excluded.ranked, must_have = excluded.must_have;

create temp table s46_list (user_id text, score int, mutual_score int, pos bigint) on commit drop;
create temp table s46_fit (user_id text, score int) on commit drop;
grant all on s46_list, s46_fit to public;

select tests.authenticate_as('s46_me');
set local role authenticated;

insert into s46_list
select e ->> 'user_id', (e ->> 'score')::int, (e ->> 'mutual_score')::int, x.ordinality
from jsonb_array_elements(public.list_roommate_seekers()) with ordinality as x(e, ordinality)
where e ->> 'user_id' in (
  tests.get_supabase_uid('s46_veg')::text,
  tests.get_supabase_uid('s46_nonveg')::text,
  tests.get_supabase_uid('s46_far')::text
);

insert into s46_fit
select f.user_id::text, f.score
from public.flatmate_fit(array[
  tests.get_supabase_uid('s46_veg'),
  tests.get_supabase_uid('s46_nonveg'),
  tests.get_supabase_uid('s46_far')
]) f;

reset role;

select is((select count(*)::int from s46_list), 3, 'all three seekers are listed');
select is(
  (select count(*)::int from s46_list l join s46_fit f using (user_id) where l.score = f.score),
  3, 'every card score is the flatmate_fit %');
select ok(
  (select pos from s46_list where user_id = tests.get_supabase_uid('s46_veg')::text)
  < (select pos from s46_list where user_id = tests.get_supabase_uid('s46_nonveg')::text),
  'a full fit ranks above a must-have miss');
select ok(
  (select score from s46_list where user_id = tests.get_supabase_uid('s46_nonveg')::text) <= 49,
  'a must-have miss stays out of the top band');
select is(
  (select score from s46_list where user_id = tests.get_supabase_uid('s46_far')::text),
  0, 'another city shows 0%');
select is(
  (select pos from s46_list where user_id = tests.get_supabase_uid('s46_far')::text),
  (select max(pos) from s46_list), 'another city is ranked last');
select ok(
  not exists (select 1 from s46_list where mutual_score > score),
  'the two-way fit is never above the card %');

select * from finish();
rollback;
