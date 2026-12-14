-- HOM-68 part 4: two-way fit decides order, learned weights stay 0.5..1.5,
-- the match % on the card does not change, and Today's best pick stays in
-- the viewer's city.
begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

select tests.create_supabase_user('s40_tenant', 's40_tenant@example.test', '+910000000401');
select tests.create_supabase_user('s40_owner', 's40_owner@example.test', '+910000000402');
select tests.create_supabase_user('s40_m1', 's40_m1@example.test', '+910000000403');
select tests.create_supabase_user('s40_far', 's40_far@example.test', '+910000000404');
select tests.create_supabase_user('s40_fm', 's40_fm@example.test', '+910000000405');
select tests.create_supabase_user('s40_fm2', 's40_fm2@example.test', '+910000000406');

create temp table s40_people (handle text, first text, city text) on commit drop;
insert into s40_people values
  ('s40_tenant', 'Priya', 'Pune'), ('s40_owner', 'Suresh', 'Pune'),
  ('s40_m1', 'Ananya', 'Pune'), ('s40_far', 'Kabir', 'Mumbai'),
  ('s40_fm', 'Neha', 'Nashik'), ('s40_fm2', 'Isha', 'Nashik');

update public.users set status = 'active'
where id in (select tests.get_supabase_uid(handle) from s40_people);

insert into public.account_identity (user_id, first_name, public_name, current_city)
select tests.get_supabase_uid(handle), first, first || ' Sharma', city from s40_people
on conflict (user_id) do update
  set first_name = excluded.first_name, public_name = excluded.public_name,
      current_city = excluded.current_city;

insert into public.profiles (user_id, display_name, first_name)
select tests.get_supabase_uid(handle), first, first from s40_people
on conflict (user_id) do update set first_name = excluded.first_name;
update public.profiles set last_active_at = now()
where user_id in (select tests.get_supabase_uid(handle) from s40_people);

insert into public.account_roles (user_id, role, status)
select tests.get_supabase_uid(handle), 'tenant', 'active' from s40_people where handle <> 's40_owner'
on conflict do nothing;

insert into public.role_tenant (
  user_id, looking_for, search_city, preferred_localities, bhk_preference,
  furnishing_preference, budget_min_inr, budget_max_inr, pets,
  discoverable_as_flatmate
)
select tests.get_supabase_uid(handle), array['entire_home', 'flatmate'], city,
       array['Kothrud'], '{}', '{}', 15000, 30000,
       case when handle = 's40_tenant' then 'dog' else 'none' end,
       handle <> 's40_tenant' or true
from s40_people where handle <> 's40_owner'
on conflict (user_id) do update
  set search_city = excluded.search_city, pets = excluded.pets,
      budget_max_inr = excluded.budget_max_inr,
      discoverable_as_flatmate = excluded.discoverable_as_flatmate;

-- A allows pets, B does not (the tenant has a dog), C is in Mumbai.
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  maintenance_inr, pets_allowed, status, published_at, published_until
) values
  ('40000000-0000-4000-8000-00000000000a', tests.get_supabase_uid('s40_owner'),
   '2 BHK near Karve Road', 'Kothrud', 'Pune', 'apartment', 'semi_furnished', 22000, 0, true,
   'published', now(), now() + interval '30 days'),
  ('40000000-0000-4000-8000-00000000000b', tests.get_supabase_uid('s40_owner'),
   '2 BHK off Paud Road', 'Kothrud', 'Pune', 'apartment', 'semi_furnished', 22000, 0, false,
   'published', now(), now() + interval '30 days'),
  ('40000000-0000-4000-8000-00000000000c', tests.get_supabase_uid('s40_owner'),
   '1 BHK in Andheri', 'Andheri West', 'Mumbai', 'apartment', 'furnished', 25000, 0, true,
   'published', now(), now() + interval '30 days');

-- Fifteen unfurnished homes the tenant will pass on (kept out of Pune).
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr,
  maintenance_inr, status, published_at, published_until
)
select ('40000000-0000-4000-8000-0000000001' || lpad(g::text, 2, '0'))::uuid,
       tests.get_supabase_uid('s40_owner'), 'Unfurnished 1 BHK ' || g, 'Hadapsar', 'Nagpur',
       'apartment', 'unfurnished', 15000, 0, 'published', now(), now() + interval '30 days'
from generate_series(1, 15) g;

-- 1-3) Two-way fit
-- Part 5 quality gate: fixture people and homes are complete.
insert into public.profiles (user_id, display_name)
select u.id, 'Asha' from auth.users u where u.email like 's40\_%@example.test'
on conflict (user_id) do nothing;
update public.profiles
   set first_name = coalesce(nullif(btrim(first_name), ''), nullif(btrim(display_name), ''), 'Asha')
 where user_id in (select u.id from auth.users u where u.email like 's40\_%@example.test');
insert into public.profile_photos (user_id, position, storage_path)
select u.id, 1, u.id::text || '/portrait.jpg' from auth.users u where u.email like 's40\_%@example.test'
on conflict do nothing;
insert into public.profile_prompts (user_id, prompt_key, answer)
select u.id, 'sunday_at_home', 'Chai, a long walk by the river and home-cooked poha.'
from auth.users u where u.email like 's40\_%@example.test'
on conflict do nothing;
insert into public.property_photos (property_id, storage_path, sort_order, photo_type, moderation_status)
select p.id, p.id::text || '/' || g || '.jpg', g, 'living', 'approved'
from public.properties p cross join generate_series(0, 2) g
where p.host_user_id in (select u.id from auth.users u where u.email like 's40\_%@example.test')
on conflict do nothing;

select is(
  private.home_side_fit('[{"key":"pets","weight":4,"credit":1},{"key":"food","weight":4,"credit":0},{"key":"budget","weight":26,"credit":1}]'::jsonb),
  50, 'the home side only counts the home''s own rules');
select is(
  private.home_side_fit('[{"key":"pets","weight":4,"credit":null},{"key":"budget","weight":26,"credit":1}]'::jsonb),
  null::integer, 'nothing comparable on the home side is left out, not guessed');
select is(private.mutual_from(80, '[{"key":"pets","weight":4,"credit":0}]'::jsonb),
  0, 'two-way fit is the lower of the two sides');

create temp table s40_one_way on commit drop as
select f.listing_id, f.score
from private.flat_fit_as(tests.get_supabase_uid('s40_tenant'),
  array['40000000-0000-4000-8000-00000000000a'::uuid, '40000000-0000-4000-8000-00000000000b'::uuid,
        '40000000-0000-4000-8000-000000000101'::uuid]) f;
grant select on s40_one_way to public;

select ok(
  private.mutual_fit(tests.get_supabase_uid('s40_tenant'), '40000000-0000-4000-8000-00000000000b', 'listing')
    < (select score from s40_one_way where listing_id = '40000000-0000-4000-8000-00000000000b'),
  'a home that refuses pets ranks lower for a dog owner than its one-way %');
select is(
  private.mutual_fit(tests.get_supabase_uid('s40_m1'), tests.get_supabase_uid('s40_tenant'), 'flatmate'),
  private.mutual_fit(tests.get_supabase_uid('s40_tenant'), tests.get_supabase_uid('s40_m1'), 'flatmate'),
  'flatmate two-way fit is the same both ways');
select is(
  private.mutual_fit(tests.get_supabase_uid('s40_tenant'), tests.get_supabase_uid('s40_m1'), 'flatmate'),
  (select least(coalesce((private.mate_direction(tests.get_supabase_uid('s40_tenant'), tests.get_supabase_uid('s40_m1')) ->> 'score')::int, 999),
                coalesce((private.mate_direction(tests.get_supabase_uid('s40_m1'), tests.get_supabase_uid('s40_tenant')) ->> 'score')::int, 999))),
  'flatmate two-way fit is least(a to b, b to a)');
select is(
  private.mutual_fit(tests.get_supabase_uid('s40_tenant'), tests.get_supabase_uid('s40_far'), 'flatmate'),
  0, 'a flatmate in another city has no fit');

-- 8-9) deck order and card %
select tests.authenticate_as('s40_tenant');
set local role authenticated;
select ok(
  (select rank_key from public.deck_rank('listing', array['40000000-0000-4000-8000-00000000000a'::uuid]))
  > (select rank_key from public.deck_rank('listing', array['40000000-0000-4000-8000-00000000000b'::uuid])),
  'the deck puts the pet-friendly home first');
select throws_ok($$select private.mutual_fit(auth.uid(), auth.uid(), 'listing')$$,
  '42501', null, 'members cannot call two-way fit directly');
reset role;

-- 10-14) Learned weights
insert into public.card_engagements (actor_user_id, listing_id, listing_kind, action)
select tests.get_supabase_uid('s40_tenant'),
       ('40000000-0000-4000-8000-0000000001' || lpad(g::text, 2, '0'))::uuid, 'owner', 'pass'
from generate_series(1, 4) g;
select is(
  (select weight from public.user_rank_weights
   where user_id = tests.get_supabase_uid('s40_tenant') and feature = 'furnishing:unfurnished'),
  1.00::numeric(3, 2), 'four passes do not change a weight');
insert into public.card_engagements (actor_user_id, listing_id, listing_kind, action)
values (tests.get_supabase_uid('s40_tenant'), '40000000-0000-4000-8000-000000000105', 'owner', 'pass');
select is(
  (select weight from public.user_rank_weights
   where user_id = tests.get_supabase_uid('s40_tenant') and feature = 'furnishing:unfurnished'),
  0.90::numeric(3, 2), 'five passes on unfurnished homes lower that weight');
insert into public.card_engagements (actor_user_id, listing_id, listing_kind, action)
select tests.get_supabase_uid('s40_tenant'),
       ('40000000-0000-4000-8000-0000000001' || lpad(g::text, 2, '0'))::uuid, 'owner', 'pass'
from generate_series(6, 15) g;
select is(
  (select weight from public.user_rank_weights
   where user_id = tests.get_supabase_uid('s40_tenant') and feature = 'furnishing:unfurnished'),
  0.50::numeric(3, 2), 'a weight never drops below 0.5');
select throws_ok(
  $$insert into public.user_rank_weights (user_id, feature, weight) values (tests.get_supabase_uid('s40_owner'), 'x', 1.6)$$,
  '23514', null, 'a weight never goes above 1.5');
select is(
  (select f.score from private.flat_fit_as(tests.get_supabase_uid('s40_tenant'),
     array['40000000-0000-4000-8000-000000000101'::uuid]) f),
  (select score from s40_one_way where listing_id = '40000000-0000-4000-8000-000000000101'),
  'weights change the order only, never the match %');
select ok(
  private.rank_weight(tests.get_supabase_uid('s40_tenant'), '40000000-0000-4000-8000-000000000101') < 1,
  'a passed-on feature pulls those homes down the deck');

select tests.authenticate_as('s40_owner');
set local role authenticated;
select is(
  (select count(*)::int from public.user_rank_weights where user_id = tests.get_supabase_uid('s40_tenant')),
  0, 'nobody else can read a person''s weights');
reset role;

-- 16-20) Today's best pick
create temp table s40_pick (kind text, target uuid, city text) on commit drop;
grant all on s40_pick to public;
select tests.authenticate_as('s40_tenant');
set local role authenticated;
insert into s40_pick select kind, target, city from public.my_best_pick();
reset role;
select ok(
  (select kind = 'listing' and city = 'Pune'
          and private.mutual_fit(tests.get_supabase_uid('s40_tenant'), target, 'listing')
              >= private.mutual_fit(tests.get_supabase_uid('s40_tenant'), '40000000-0000-4000-8000-00000000000a', 'listing')
   from s40_pick),
  'Today''s best pick is a top two-way home in the viewer''s city');

insert into public.daily_picks (user_id, for_date, kind, target)
values (tests.get_supabase_uid('s40_tenant'), private.ist_today(), 'listing', '40000000-0000-4000-8000-00000000000c');
select tests.authenticate_as('s40_tenant');
set local role authenticated;
select is(
  (select city from public.my_best_pick()),
  'Pune', 'a saved pick from another city is never shown');
reset role;

update public.daily_picks set target = '40000000-0000-4000-8000-00000000000b'
where user_id = tests.get_supabase_uid('s40_tenant') and for_date = private.ist_today();
select tests.authenticate_as('s40_tenant');
set local role authenticated;
select is(
  (select target from public.my_best_pick()),
  '40000000-0000-4000-8000-00000000000b'::uuid, 'today''s built pick is shown while it is live');
reset role;

select is(
  (select kind || '/' || target::text from private.best_pick_for(tests.get_supabase_uid('s40_fm'))),
  'flatmate/' || tests.get_supabase_uid('s40_fm2')::text,
  'with no homes in their city, a flatmate seeker gets a flatmate pick');

select throws_ok($$select * from public.my_best_pick()$$, '42501', null,
  'Today''s best pick needs a signed-in member');

select * from finish();
rollback;
