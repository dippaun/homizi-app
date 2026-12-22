-- Flatmate screens: one score per pair, passed people, "Same as you",
-- the prompt label, Homi House rules and rent day, and house chat.
begin;
select no_plan();

select tests.create_supabase_user('s62_viewer', 's62_viewer@example.test', '+910000000621');
select tests.create_supabase_user('s62_mate', 's62_mate@example.test', '+910000000622');
select tests.create_supabase_user('s62_far', 's62_far@example.test', '+910000000623');
select tests.create_supabase_user('s62_owner', 's62_owner@example.test', '+910000000624');
select tests.create_supabase_user('s62_guest', 's62_guest@example.test', '+910000000625');

create or replace function tests.s62_signup(p_mobile text, p_city text)
returns void
language plpgsql
as $$
begin
  perform public.start_role_registration('tenant');
  perform public.save_linked_registration_answer('tenant', 'mobile', to_jsonb(p_mobile));
  perform public.save_linked_registration_answer('tenant', 'consent_terms', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_privacy', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_contact', 'true'::jsonb);
  perform public.save_registration_answer('tenant', 'public_name', to_jsonb('Mate ' || translate(p_mobile, '0123456789', 'abcdefghij')), false::boolean);
  perform public.save_my_location_city(p_city, 'tenant');
  perform public.save_registration_answer('tenant', 'date_of_birth', to_jsonb('1996-03-10'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'gender', to_jsonb('woman'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'looking_for', '["entire_home"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'preferred_localities', '["Baner"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'bhk_preference', '["2bhk"]'::jsonb, false::boolean);
  perform public.save_registration_answer('tenant', 'budget_max', to_jsonb(25000), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_date', to_jsonb('2027-01-20'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'move_in_flexibility', to_jsonb('flexible'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'pets', to_jsonb('none'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'household_type', to_jsonb('single'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'food', to_jsonb('veg'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'smoking', to_jsonb('no'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'drinking', to_jsonb('no'::text), false::boolean);
  perform public.save_registration_answer('tenant', 'discoverable_as_flatmate', 'true'::jsonb, false::boolean);
  perform public.submit_role_registration('tenant');
end;
$$;

select tests.authenticate_as('s62_viewer');
set local role authenticated;
select tests.s62_signup('9000000621', 'Pune');
reset role;
select tests.authenticate_as('s62_mate');
set local role authenticated;
select tests.s62_signup('9000000622', 'Pune');
reset role;
select tests.authenticate_as('s62_far');
set local role authenticated;
select tests.s62_signup('9000000623', 'Ahmedabad');
reset role;
select tests.clear_authentication();

-- Habits: same food, different sleep. The viewer's drinking is undisclosed.
update public.role_tenant_lifestyle
   set sleep_schedule = 'flexible', drinking = 'undisclosed'
 where user_id = tests.get_supabase_uid('s62_viewer');
update public.role_tenant_lifestyle
   set sleep_schedule = 'early_riser'
 where user_id = tests.get_supabase_uid('s62_mate');

create temp table s62_ids as
select v.name, tests.get_supabase_uid(v.name)::text as id
  from (values ('s62_viewer'), ('s62_mate'), ('s62_far')) v(name);
grant select on s62_ids to authenticated;

-- ── 1. One score per pair ───────────────────────────────────────────

select tests.authenticate_as('s62_viewer');
set local role authenticated;

create temp table s62_list as
select e as row
  from jsonb_array_elements(public.list_roommate_seekers()) e;

select ok(
  exists (select 1 from s62_list l join s62_ids i on i.id = l.row ->> 'user_id' where i.name = 's62_mate'),
  'a same-city flatmate is listed');
select ok(
  not exists (select 1 from s62_list l join s62_ids i on i.id = l.row ->> 'user_id' where i.name = 's62_far'),
  'another city is not listed');
select ok(
  not exists (select 1 from s62_list l join s62_ids i on i.id = l.row ->> 'user_id' where i.name = 's62_viewer'),
  'the viewer is never listed');
select is(
  (select (l.row ->> 'score')::int from s62_list l join s62_ids i on i.id = l.row ->> 'user_id' where i.name = 's62_mate'),
  (select f.score from public.flatmate_fit(array[tests.get_supabase_uid('s62_mate')]) f),
  'the list score is the flatmate_fit score');
select is(
  (select (l.row ->> 'passed_by_me')::boolean from s62_list l join s62_ids i on i.id = l.row ->> 'user_id' where i.name = 's62_mate'),
  false,
  'not passed yet');
select ok(
  position('flatmate_fit' in pg_get_functiondef(
    'public.list_roommate_seekers(text, integer, integer, text, text, date)'::regprocedure)) > 0
  and position('_roommate_compatibility_detail' in pg_get_functiondef(
    'public.list_roommate_seekers(text, integer, integer, text, text, date)'::regprocedure)) = 0,
  'the list scores with flatmate_fit only');
reset role;

insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s62_viewer'), 'user', tests.get_supabase_uid('s62_mate'), 'pass');

select tests.authenticate_as('s62_viewer');
set local role authenticated;
select is(
  (select (e ->> 'passed_by_me')::boolean
     from jsonb_array_elements(public.list_roommate_seekers()) e
     join s62_ids i on i.id = e ->> 'user_id' where i.name = 's62_mate'),
  true,
  'a passed person is marked as passed');

-- ── 2. Same as you ─────────────────────────────────────────────────

select is(
  public.flatmate_habit_compare(tests.get_supabase_uid('s62_mate')) -> 'food',
  jsonb_build_object('same', true, 'mine', 'veg', 'factor', 'food'),
  'same food shows as the same');
select is(
  public.flatmate_habit_compare(tests.get_supabase_uid('s62_mate')) -> 'sleep',
  jsonb_build_object('same', false, 'mine', 'flexible', 'factor', 'sleep'),
  'a different sleep answer gives the viewer''s own answer');
select ok(
  not (public.flatmate_habit_compare(tests.get_supabase_uid('s62_mate')) ? 'drinking'),
  'an undisclosed answer is left out');
select is(
  public.flatmate_habit_compare(tests.get_supabase_uid('s62_viewer')),
  '{}'::jsonb,
  'nothing for yourself');
reset role;

insert into public.blocks (blocker_id, blocked_user_id)
values (tests.get_supabase_uid('s62_mate'), tests.get_supabase_uid('s62_viewer'));
select tests.authenticate_as('s62_viewer');
set local role authenticated;
select is(
  public.flatmate_habit_compare(tests.get_supabase_uid('s62_mate')),
  '{}'::jsonb,
  'nothing for a blocked pair');
select ok(
  not exists (select 1 from jsonb_array_elements(public.list_roommate_seekers()) e
               join s62_ids i on i.id = e ->> 'user_id' where i.name = 's62_mate'),
  'a blocked person is not listed');
reset role;

-- ── 3. Prompt label ─────────────────────────────────────────────────

select is(private.profile_prompt_question('what_i_do_differently'), 'House rule I live by',
  'the house rule prompt has its own label');
select is(private.profile_prompt_question('sunday_at_home'), 'A perfect Sunday at home looks like',
  'other labels are kept');
select ok((select relrowsecurity from pg_class where oid = 'public.profile_prompt_catalog'::regclass),
  'the prompt catalogue has RLS');

-- ── 4 and 5. Homi House rules, rent day and chat ────────────────────

select tests.authenticate_as('s62_owner');
create temp table s62_house as
select public.create_homi_house('Baner flat', '2bhk', 'Pune', 'Baner', 9000) h;
grant select on s62_house to authenticated, anon;

select is(
  (select public.homi_set_house_details((select (h ->> 'id')::uuid from s62_house), 5, true,
     array['No smoking', ' Quiet after 11 pm ', '', 'No smoking']) -> 'house_rules'),
  '["No smoking", "Quiet after 11 pm"]'::jsonb,
  'rules are trimmed, blanks and repeats dropped');
select is(
  (select (public.my_homi_house() ->> 'rent_due_day')::int), 5,
  'the rent day is in the house');
select is(
  (select (public.my_homi_house() ->> 'rent_remind')::boolean), true,
  'the reminder is in the house');
select throws_ok(
  format('select public.homi_set_house_details(%L::uuid, 31, false, null)', (select h ->> 'id' from s62_house)),
  '22023', 'Pick a rent day from 1 to 28.', 'a rent day past 28 is refused');

select ok(
  (public.homi_send_house_message((select (h ->> 'id')::uuid from s62_house), 'Who has the spare key?') ->> 'id') is not null,
  'a member sends a house message');
select is(
  (select jsonb_array_length(public.homi_house_chat((select (h ->> 'id')::uuid from s62_house)))), 1,
  'the member reads the house chat');

select tests.authenticate_as('s62_guest');
select throws_ok(
  format('select public.homi_house_chat(%L::uuid)', (select h ->> 'id' from s62_house)),
  '42501', 'You are not in this Homi House.', 'someone outside the house cannot read the chat');
select throws_ok(
  format('select public.homi_set_house_details(%L::uuid, 5, false, null)', (select h ->> 'id' from s62_house)),
  '42501', 'Only the person who made this Homi House can change it.', 'only the maker changes the rules');
set local role authenticated;
select is(
  (select count(*)::int from public.homi_house_messages), 0,
  'house messages are hidden from people outside the house');
reset role;

select * from finish();
rollback;
