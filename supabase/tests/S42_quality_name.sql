-- HOM-68 follow-up: a name saved as account_identity.public_name counts for
-- the quality gate and for my_quality. Photo and prompt rules are unchanged.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

select tests.create_supabase_user('s42_pub', 's42_pub@example.test', '+910000000421');
select tests.create_supabase_user('s42_sur', 's42_sur@example.test', '+910000000422');
select tests.create_supabase_user('s42_none', 's42_none@example.test', '+910000000423');
select tests.create_supabase_user('s42_nick', 's42_nick@example.test', '+910000000424');
select tests.create_supabase_user('s42_viewer', 's42_viewer@example.test', '+910000000425');

-- Names live only where the app shows them: public_name, surname, nickname.
insert into public.profiles (user_id, display_name, nickname)
select tests.get_supabase_uid(h), '', case when h = 's42_nick' then 'Kiran' end
from unnest(array['s42_pub', 's42_sur', 's42_none', 's42_nick', 's42_viewer']) h
on conflict (user_id) do update set display_name = '', first_name = null,
  nickname = excluded.nickname;

insert into public.account_identity (user_id, first_name, surname, public_name, current_city)
values
  (tests.get_supabase_uid('s42_pub'), null, null, 'Tara Tenant', 'Pune'),
  (tests.get_supabase_uid('s42_sur'), null, 'Kulkarni', null, 'Pune'),
  (tests.get_supabase_uid('s42_none'), null, null, null, 'Pune'),
  (tests.get_supabase_uid('s42_nick'), null, null, null, 'Pune')
on conflict (user_id) do update set first_name = null, surname = excluded.surname,
  public_name = excluded.public_name;

insert into public.profile_photos (user_id, position, storage_path)
select tests.get_supabase_uid(h), 1, tests.get_supabase_uid(h)::text || '/portrait.jpg'
from unnest(array['s42_pub', 's42_sur', 's42_none', 's42_nick']) h
on conflict do nothing;
insert into public.profile_prompts (user_id, prompt_key, answer)
select tests.get_supabase_uid(h), 'sunday_at_home', 'Chai and a long walk.'
from unnest(array['s42_pub', 's42_sur', 's42_none', 's42_nick']) h
on conflict do nothing;

select is(private.person_missing(tests.get_supabase_uid('s42_pub')), '{}'::text[],
  'a name saved only as public_name counts');
select ok(private.person_quality_ok(tests.get_supabase_uid('s42_pub')),
  'that person passes the gate');
select is(private.person_missing(tests.get_supabase_uid('s42_sur')), '{}'::text[],
  'a surname alone counts');
select is(private.person_missing(tests.get_supabase_uid('s42_nick')), '{}'::text[],
  'a public nickname counts');
select is(private.person_missing(tests.get_supabase_uid('s42_none')), array['name'],
  'blank names everywhere still mean the name is missing');

select tests.authenticate_as('s42_pub');
set local role authenticated;
select is(public.my_quality() -> 'profile', '[]'::jsonb,
  'Profile no longer asks for a name that is already shown');
reset role;
select tests.authenticate_as('s42_none');
set local role authenticated;
select is(public.my_quality() -> 'profile', '["name"]'::jsonb,
  'Profile still asks when there is really no name');
reset role;

-- Deck visibility uses the same check.
insert into public.role_tenant (user_id, looking_for, search_city, preferred_localities,
  bhk_preference, furnishing_preference, discoverable_as_flatmate)
select tests.get_supabase_uid(h), array['flatmate'], 'Pune', '{}', '{}', '{}', true
from unnest(array['s42_pub', 's42_none']) h
on conflict (user_id) do update set discoverable_as_flatmate = true;
update public.profiles set last_active_at = now()
where user_id in (tests.get_supabase_uid('s42_pub'), tests.get_supabase_uid('s42_none'));

select tests.authenticate_as('s42_viewer');
set local role authenticated;
select is(
  (select visible from public.deck_rank('flatmate', array[tests.get_supabase_uid('s42_pub')])),
  true, 'a person named only by public_name stays visible in decks');
select is(
  (select visible from public.deck_rank('flatmate', array[tests.get_supabase_uid('s42_none')])),
  false, 'a person with no name at all stays hidden');
reset role;

select throws_ok($$select public.my_quality()$$, '42501', null,
  'my_quality still needs a signed-in member');

select * from finish();
rollback;
