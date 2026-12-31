-- Flatmate fit accuracy: exact, hand-computed percentages
-- (docs/matching_flatfit.md). The same fixtures run in
-- supabase/tests/rules-engine/test-matching/flatfit.test.mjs.
begin;
select no_plan();

select tests.create_supabase_user('s71_p', 's71_p@example.test', '+910000000711');
select tests.create_supabase_user('s71_q', 's71_q@example.test', '+910000000712');
select tests.create_supabase_user('s71_r', 's71_r@example.test', '+910000000713');
select tests.create_supabase_user('s71_s', 's71_s@example.test', '+910000000714');
select tests.create_supabase_user('s71_t', 's71_t@example.test', '+910000000715');
select tests.create_supabase_user('s71_u', 's71_u@example.test', '+910000000716');
select tests.create_supabase_user('s71_v', 's71_v@example.test', '+910000000717');
select tests.create_supabase_user('s71_w', 's71_w@example.test', '+910000000718');
select tests.create_supabase_user('s71_x', 's71_x@example.test', '+910000000719');

create or replace function tests.s71_signup(p_mobile text)
returns void
language plpgsql
as $$
begin
  perform public.start_role_registration('tenant');
  perform public.save_linked_registration_answer('tenant', 'mobile', to_jsonb(p_mobile));
  perform public.save_linked_registration_answer('tenant', 'consent_terms', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_privacy', 'true'::jsonb);
  perform public.save_linked_registration_answer('tenant', 'consent_contact', 'true'::jsonb);
  perform public.save_registration_answer('tenant', 'public_name', to_jsonb('Fit ' || translate(p_mobile, '0123456789', 'abcdefghij')), false::boolean);
  perform public.save_my_location_city('Pune', 'tenant');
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

select tests.authenticate_as('s71_p');
set local role authenticated;
select tests.s71_signup('9000000711');
reset role;
select tests.authenticate_as('s71_q');
set local role authenticated;
select tests.s71_signup('9000000712');
reset role;
select tests.authenticate_as('s71_r');
set local role authenticated;
select tests.s71_signup('9000000713');
reset role;
select tests.authenticate_as('s71_s');
set local role authenticated;
select tests.s71_signup('9000000714');
reset role;
select tests.authenticate_as('s71_t');
set local role authenticated;
select tests.s71_signup('9000000715');
reset role;
select tests.authenticate_as('s71_u');
set local role authenticated;
select tests.s71_signup('9000000716');
reset role;
select tests.authenticate_as('s71_v');
set local role authenticated;
select tests.s71_signup('9000000717');
reset role;
select tests.authenticate_as('s71_w');
set local role authenticated;
select tests.s71_signup('9000000718');
reset role;
select tests.authenticate_as('s71_x');
set local role authenticated;
select tests.s71_signup('9000000719');
reset role;
select tests.clear_authentication();

-- Fixture writer: every answer the score reads is set explicitly.
create or replace function tests.s71_set(
  p_handle text, p_city text, p_areas text[], p_bmin int, p_bmax int, p_move date,
  p_gender text, p_dob date, p_languages text[], p_pets text,
  p_lifestyle boolean, p_food text, p_smoking text, p_drinking text, p_sleep text,
  p_clean smallint, p_guests text, p_wfh text, p_cooking text, p_noise text)
returns void
language plpgsql
as $$
declare
  u uuid := tests.get_supabase_uid(p_handle);
begin
  update public.role_tenant
     set search_city = p_city, preferred_localities = p_areas,
         budget_min_inr = p_bmin, budget_max_inr = p_bmax, move_in_date = p_move,
         pets = p_pets, discoverable_as_flatmate = true
   where user_id = u;
  update public.account_identity
     set gender = p_gender, date_of_birth = p_dob, languages = p_languages, current_city = p_city
   where user_id = u;
  delete from public.role_tenant_lifestyle where user_id = u;
  if p_lifestyle then
    insert into public.role_tenant_lifestyle
      (user_id, food, smoking, drinking, sleep_schedule, cleanliness, guests, work_from_home, cooking, noise_level)
    values (u, p_food, p_smoking, p_drinking, p_sleep, p_clean, p_guests, p_wfh, p_cooking, p_noise);
  end if;
  delete from public.role_tenant_flatmate_wants where user_id = u;
  delete from public.match_preferences where user_id = u and side = 'flatmate';
  delete from public.learned_weights where user_id = u;
end;
$$;

-- P: the viewer.
select tests.s71_set('s71_p', 'Pune', '{Baner}', 10000, 15000, private.today_ist() + 10,
  'woman', '1998-01-01', '{en,hi}', 'none',
  true, 'veg', 'no', 'no', 'early_riser', 4::smallint, 'rarely', 'never', 'cook_myself', 'quiet');
insert into public.role_tenant_flatmate_wants (user_id, gender, food, smoking, sleep, noise)
values (tests.get_supabase_uid('s71_p'), 'women', 'veg_only', 'never', 'early_riser', 'quiet');
insert into public.match_preferences (user_id, side, ranked, must_have, flexible)
values (tests.get_supabase_uid('s71_p'), 'flatmate', '{food,smoking,sleep,noise,budget}', '{smoking}', '{}');

-- Q: a good match. The others are Q with one change.
create or replace function tests.s71_mate(
  p_handle text, p_city text default 'Pune, Maharashtra', p_bmin int default 12000,
  p_bmax int default 18000, p_move date default private.today_ist() + 20,
  p_smoking text default 'no')
returns void
language sql
as $$
  select tests.s71_set(p_handle, p_city, '{baner,Aundh}', p_bmin, p_bmax, p_move,
    'woman', '1997-06-01', '{hi,mr}', 'none',
    true, 'veg', p_smoking, 'occasional', 'flexible', 3::smallint, 'occasionally', 'hybrid', 'shared', 'balanced');
$$;

select tests.s71_mate('s71_q');
select tests.s71_set('s71_r', 'Pune', '{}', null, null, null,
  null, null, '{hi}', null,
  false, null, null, null, null, null, null, null, null, null);
select tests.s71_mate('s71_s', p_smoking => 'yes');
select tests.s71_mate('s71_t', p_city => 'Mumbai');
select tests.s71_mate('s71_u', p_bmin => 15000, p_bmax => 15000);
select tests.s71_mate('s71_v', p_bmin => 17000, p_bmax => 20000);
select tests.s71_mate('s71_w', p_bmin => 18000, p_bmax => 20000);
select tests.s71_mate('s71_x', p_move => private.today_ist() - 60);

create temp table s71_ids as
select h as handle, tests.get_supabase_uid(h) as id
  from unnest(array['s71_p','s71_q','s71_r','s71_s','s71_t','s71_u','s71_v','s71_w','s71_x']) h;
grant select on s71_ids to authenticated;

select tests.authenticate_as('s71_p');
set local role authenticated;

create temp table s71_fit as
select i.handle, f.*
  from public.flatmate_fit((select array_agg(id) from s71_ids where handle <> 's71_p')) f
  join s71_ids i on i.id = f.user_id;

-- P->Q: (10+3+3+3+26+22+18*0.6+14*0.5+3)/102 = 86.08 -> 86
-- Q->P: (26+22+18+10+6+4+4+4*0.5+3)/97 = 97.94 -> 98
-- shown: round(sqrt(86*98)) = 92
select is((select my_side from s71_fit where handle = 's71_q'), 86, 'P to Q is 86');
select is((select their_side from s71_fit where handle = 's71_q'), 98, 'Q to P is 98');
select is((select score from s71_fit where handle = 's71_q'), 92, 'all must-haves met: 92');
select is((select band from s71_fit where handle = 's71_q'), 'great', 'band great');
select is((select estimated from s71_fit where handle = 's71_q'), false, 'enough answers: not estimated');
select is(
  (select f ->> 'state' from s71_fit, jsonb_array_elements(factors) f where handle = 's71_q' and f ->> 'key' = 'noise'),
  'partial', 'noise is scored (quiet wanted, balanced home)');
select is(
  (select f ->> 'state' from s71_fit, jsonb_array_elements(factors) f where handle = 's71_q' and f ->> 'key' = 'location'),
  'full', '"Pune" and "Pune, Maharashtra" are one city; areas match case-insensitively');

select is((select score from s71_fit where handle = 's71_r'), null::int, 'too few answers: no %');
select is((select band from s71_fit where handle = 's71_r'), 'unknown', 'too few answers: "Not enough answers"');

select is((select my_side from s71_fit where handle = 's71_s'), 49, 'smoking must missed: P side capped at 49');
select is((select score from s71_fit where handle = 's71_s'), 49, 'one must-have missed: 49');
select is((select band from s71_fit where handle = 's71_s'), 'misses_must', 'band misses_must');

select is((select score from s71_fit where handle = 's71_t'), 0, 'another city: 0%');
select is((select misses_must from s71_fit where handle = 's71_t'), false, 'another city is not a must miss');

select is((select score from s71_fit where handle = 's71_u'), 92, 'budget 15k-15k touches 10k-15k: full');
select is((select score from s71_fit where handle = 's71_v'), 83, 'budget 2k gap within 15%: 81 and 85 -> 83');
select is((select score from s71_fit where handle = 's71_w'), 80, 'budget 3k gap: 0 on P side, half on W side -> 80');
select is((select score from s71_fit where handle = 's71_x'), 92, 'a move-in date in the past counts as today');

-- "Same as you" lines: only habits the score reads.
select is(
  public.flatmate_habit_compare(tests.get_supabase_uid('s71_q')) -> 'noise',
  jsonb_build_object('same', false, 'mine', 'quiet', 'factor', 'noise'),
  'noise compare names its factor');
select is(
  public.flatmate_habit_compare(tests.get_supabase_uid('s71_q')) -> 'wfh',
  jsonb_build_object('same', false, 'mine', 'never', 'factor', 'work_style'),
  'work from home feeds work_style');
select ok(
  not (public.flatmate_habit_compare(tests.get_supabase_uid('s71_q')) ? 'social'),
  'social is not scored, so not compared');
select ok(
  (select bool_and(v ->> 'factor' in (select f ->> 'key' from s71_fit, jsonb_array_elements(factors) f where handle = 's71_q'))
     from jsonb_each(public.flatmate_habit_compare(tests.get_supabase_uid('s71_q'))) e(k, v)),
  'every compared habit is a score factor');
reset role;

-- Symmetry: Q sees the same number for P.
select tests.authenticate_as('s71_q');
set local role authenticated;
select is((select score from public.flatmate_fit(array[tests.get_supabase_uid('s71_p')])), 92, 'Q sees 92 for P');
select is((select my_side from public.flatmate_fit(array[tests.get_supabase_uid('s71_p')])), 98, 'sides swap');
reset role;

-- Minimum data (docs/matching_flatfit.md §5): 3 known factors across the
-- pair always give a score. Y answered only budget, areas and move-in.
select tests.create_supabase_user('s71_y', 's71_y@example.test', '+910000000720');
select tests.authenticate_as('s71_y');
set local role authenticated;
select tests.s71_signup('9000000720');
reset role;
select tests.clear_authentication();
select tests.s71_set('s71_y', 'Pune', '{Baner}', 12000, 15000, private.today_ist() + 10,
  null, null, '{}', null,
  false, null, null, null, null, null, null, null, null, null);
-- Z: an older flatmate with only a roommate_profiles row (the list shows them).
select tests.create_supabase_user('s71_z', 's71_z@example.test', '+910000000721');
delete from public.role_tenant where user_id = tests.get_supabase_uid('s71_z');
update public.account_identity set gender = null, languages = '{}', date_of_birth = null, current_city = null
 where user_id = tests.get_supabase_uid('s71_z');
-- food, smoking and sleep are multi-select text[] here (20261019103000).
insert into public.roommate_profiles (user_id, discoverable, open_to_flatmates, city, localities,
  budget_min_inr, budget_max_inr, move_in_date, gender, food, smoking, sleep, languages)
values (tests.get_supabase_uid('s71_z'), true, true, 'Pune', '{Baner}', 12000, 16000,
  private.today_ist() + 20, 'woman', '{veg}', '{never}', '{night}', '{hi}')
on conflict (user_id) do update set discoverable = true, open_to_flatmates = true, city = 'Pune',
  localities = '{Baner}', budget_min_inr = 12000, budget_max_inr = 16000,
  move_in_date = private.today_ist() + 20, gender = 'woman', food = '{veg}', smoking = '{never}',
  sleep = '{night}', languages = '{hi}', social = null, wfh = null, guests = null, cleanliness = null,
  pets = null, gender_preference = null, age = null;
delete from public.role_tenant_flatmate_wants where user_id = tests.get_supabase_uid('s71_z');
delete from public.match_preferences where user_id = tests.get_supabase_uid('s71_z');

select tests.authenticate_as('s71_p');
set local role authenticated;
select is((select score from public.flatmate_fit(array[tests.get_supabase_uid('s71_y')])), 100,
  'only budget, areas and move-in answered: still a score');
select is((select estimated from public.flatmate_fit(array[tests.get_supabase_uid('s71_y')])), true,
  'few answers: shown as an estimate (~)');
-- P->Z 70/88 -> 80, Z->P 85/89 -> 96, sqrt(80*96) -> 88
select is((select score from public.flatmate_fit(array[tests.get_supabase_uid('s71_z')])), 88,
  'a roommate_profiles-only flatmate is scored from those answers: 88');
reset role;
select tests.clear_authentication();

-- "Same as me" with no own gender is unknown, not a must miss.
update public.role_tenant_flatmate_wants set gender = 'same' where user_id = tests.get_supabase_uid('s71_p');
update public.account_identity set gender = null where user_id = tests.get_supabase_uid('s71_p');
select tests.authenticate_as('s71_p');
set local role authenticated;
select is(
  (select misses_must from public.flatmate_fit(array[tests.get_supabase_uid('s71_q')])),
  false, '"Same as me" without my own gender is not a miss');
reset role;

-- Edits show at once: there is no cached score.
update public.role_tenant_lifestyle set smoking = 'yes' where user_id = tests.get_supabase_uid('s71_q');
select tests.authenticate_as('s71_p');
set local role authenticated;
select is(
  (select score from public.flatmate_fit(array[tests.get_supabase_uid('s71_q')])),
  49, 'an edited answer changes the score on the next read');
reset role;
select tests.clear_authentication();

select * from finish();
rollback;
