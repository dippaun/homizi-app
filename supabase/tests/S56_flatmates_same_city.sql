-- Flatmates see only people in their own city (Deep, 19 Dec 2026).
begin;
select plan(6);

select tests.create_supabase_user('s56_viewer', 's56_viewer@example.test', '+910000000561');
select tests.create_supabase_user('s56_same', 's56_same@example.test', '+910000000562');
select tests.create_supabase_user('s56_far', 's56_far@example.test', '+910000000563');
select tests.create_supabase_user('s56_blank', 's56_blank@example.test', '+910000000564');
select tests.create_supabase_user('s56_nocity', 's56_nocity@example.test', '+910000000565');

insert into public.roommate_profiles (
  user_id, discoverable, open_to_flatmates, seeking_role, city, localities,
  budget_min_inr, budget_max_inr, move_in_date, gender, gender_preference,
  occupancy, food, food_dealbreaker, smoking, smoking_dealbreaker, pets,
  pets_dealbreaker, sleep, cleanliness, social, wfh, cooking, guests,
  languages, hobbies, thoughts, age
)
select tests.get_supabase_uid(v.name), true, true, 'roommate', v.city,
       array['Baner'], 10000, 30000, date '2027-01-15', 'man', 'any',
       'shared', array['veg'], false, array['never'], false, array['none'], false,
       array['early'], 4, array['quiet'], 'hybrid', array['often'], array['rare'],
       array['English'], array['reading'], 'S56 test row', 27
  from (values
    ('s56_viewer', 'Pune'),
    ('s56_same', 'pune, Maharashtra'),
    ('s56_far', 'Ahmedabad'),
    ('s56_blank', ''),
    ('s56_nocity', '')
  ) as v(name, city);

create temp view s56_ids as
select v.name, tests.get_supabase_uid(v.name)::text as id
  from (values ('s56_viewer'), ('s56_same'), ('s56_far'), ('s56_blank'), ('s56_nocity')) v(name);
grant select on s56_ids to authenticated;

select ok(
  position('private.city_key(c.city)' in pg_get_functiondef(
    'public.list_roommate_seekers(text, integer, integer, text, text, date)'::regprocedure)) > 0,
  'list_roommate_seekers compares cities'
);

select tests.authenticate_as('s56_viewer');
set local role authenticated;
select ok(exists (select 1 from jsonb_array_elements(public.list_roommate_seekers()) e join s56_ids i on i.id = e ->> 'user_id' where i.name = 's56_same'), 'a flatmate in the same city is listed, whatever the spelling after the comma');
select ok(not exists (select 1 from jsonb_array_elements(public.list_roommate_seekers()) e join s56_ids i on i.id = e ->> 'user_id' where i.name = 's56_far'), 'a flatmate in another city is not listed');
select ok(not exists (select 1 from jsonb_array_elements(public.list_roommate_seekers()) e join s56_ids i on i.id = e ->> 'user_id' where i.name = 's56_blank'), 'a flatmate with a blank city is not listed for a viewer with a city');
reset role;

-- A viewer with no city (a blank city counts as none) still sees everyone.
select tests.authenticate_as('s56_nocity');
set local role authenticated;
select ok(exists (select 1 from jsonb_array_elements(public.list_roommate_seekers()) e join s56_ids i on i.id = e ->> 'user_id' where i.name = 's56_far'), 'a viewer with no city sees other cities');
select ok(exists (select 1 from jsonb_array_elements(public.list_roommate_seekers()) e join s56_ids i on i.id = e ->> 'user_id' where i.name = 's56_viewer'), 'a viewer with no city sees Pune too');
reset role;

select * from finish();
rollback;
