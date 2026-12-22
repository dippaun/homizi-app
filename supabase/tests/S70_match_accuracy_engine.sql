-- Match accuracy (engine): exact home-fit percentages for hand-computed
-- fixtures, "not enough answers", city gating, and a deck ordered by the
-- same % the card shows. Model: docs/matching_engine.md.
begin;
create extension if not exists pgtap with schema extensions;
select plan(22);
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s70_host', 's70_host@example.test', '+910000000701');
select tests.create_supabase_user('s70_t1', 's70_t1@example.test', '+910000000702');
select tests.create_supabase_user('s70_thin', 's70_thin@example.test', '+910000000703');
select tests.create_supabase_user('s70_mate', 's70_mate@example.test', '+910000000704');
select tests.create_supabase_user('s70_share', 's70_share@example.test', '+910000000705');
select tests.create_supabase_user('s70_late', 's70_late@example.test', '+910000000706');
select tests.create_supabase_user('s70_nogen', 's70_nogen@example.test', '+910000000707');
update public.users set status = 'active'
 where id in (select u.id from auth.users u where u.email like 's70\_%@example.test');

-- T1 ranks budget, location, property_type, furnishing, pets: weights
-- 26, 22, 18, 14, 10 (90 in all). Budget is a must-have. Nothing else is
-- answered, so no other factor counts.
insert into public.role_tenant (user_id, search_city, looking_for, budget_max_inr,
                                preferred_localities, furnishing_preference, pets)
values (tests.get_supabase_uid('s70_t1'), 'Pune', array['entire_home'], 30000,
        array['Kothrud'], array['semi_furnished'], 'dog');
insert into public.match_preferences (user_id, side, ranked, must_have)
values (tests.get_supabase_uid('s70_t1'), 'tenant',
        array['budget','location','property_type','furnishing','pets'], array['budget']);

-- Only a budget: one answered factor.
insert into public.role_tenant (user_id, search_city, budget_max_inr)
values (tests.get_supabase_uid('s70_thin'), 'Pune', 30000);
insert into public.role_tenant (user_id, search_city, looking_for)
values (tests.get_supabase_uid('s70_mate'), 'Pune', array['flatmate']),
       (tests.get_supabase_uid('s70_share'), 'Pune', array['shared_room']);
insert into public.role_tenant (user_id, search_city, move_in_date, move_in_flexibility)
values (tests.get_supabase_uid('s70_late'), 'Pune', private.ist_today() - 60, 'exact_date');
insert into public.role_tenant (user_id, search_city, household_type)
values (tests.get_supabase_uid('s70_nogen'), 'Pune', 'single');

create temp table s70_homes (k text primary key, id uuid, loc text, city text, rent int,
                             furn text, pets boolean, ptype text, privacy text,
                             avail date, who text[]) on commit drop;
insert into s70_homes values
  ('edge',    gen_random_uuid(), 'Kothrud', 'Pune',   30000, 'semi_furnished', true,  'apartment',    null, null, '{}'),
  ('over10',  gen_random_uuid(), 'Kothrud', 'Pune',   33000, 'semi_furnished', true,  'apartment',    null, null, '{}'),
  ('over11',  gen_random_uuid(), 'Kothrud', 'Pune',   33001, 'semi_furnished', true,  'apartment',    null, null, '{}'),
  ('baner',   gen_random_uuid(), 'Baner',   'Pune',   25000, 'furnished',      false, 'apartment',    null, null, '{}'),
  ('mumbai',  gen_random_uuid(), 'Andheri West', 'Mumbai', 25000, 'semi_furnished', true, 'apartment', null, null, '{}'),
  ('room2',   gen_random_uuid(), 'Baner',   'Pune',   12000, 'furnished',      false, 'room_in_2bhk', 'private', null, '{}'),
  ('room3sh', gen_random_uuid(), 'Baner',   'Pune',    9000, 'furnished',      false, 'room_in_3bhk', 'shared',  null, '{}'),
  ('soon',    gen_random_uuid(), 'Baner',   'Pune',   20000, 'furnished',      false, 'apartment',    null, private.ist_today() + 3, '{}'),
  ('now',     gen_random_uuid(), 'Baner',   'Pune',   20000, 'furnished',      false, 'apartment',    null, private.ist_today() - 10, '{}'),
  ('women',   gen_random_uuid(), 'Baner',   'Pune',   20000, 'furnished',      false, 'apartment',    null, null, array['female']);

insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing,
                               rent_inr, maintenance_inr, pets_allowed, bedroom_privacy,
                               available_from, preferred_tenants, status, published_at, published_until)
select id, tests.get_supabase_uid('s70_host'), 'S70 ' || k, loc, city, ptype::public.property_type,
       furn::public.furnishing, rent, 0, pets, privacy, avail, who,
       'published', now(), now() + interval '30 days'
  from s70_homes;

create temp table s70_fit on commit drop as
select u.who, h.k, f.score, f.band, f.misses_must, f.factors
  from (values ('s70_t1'), ('s70_thin'), ('s70_mate'), ('s70_share'), ('s70_late'), ('s70_nogen')) u(who)
  cross join s70_homes h
  cross join lateral private.flat_fit_as(tests.get_supabase_uid(u.who), array[h.id]) f;
grant select on s70_fit, s70_homes to public;

create or replace function pg_temp.credit(p_who text, p_k text, p_key text) returns numeric
language sql as $$
  select (e ->> 'credit')::numeric from s70_fit, jsonb_array_elements(factors) e
   where who = p_who and k = p_k and e ->> 'key' = p_key
$$;

-- 1-4) Exact percentages, worked by hand (weights 26/22/18/14/10 = 90).
select is((select score from s70_fit where who = 's70_t1' and k = 'edge'), 100,
  'rent exactly at the maximum, every answer met: 90/90 = 100%');
select is((select band from s70_fit where who = 's70_t1' and k = 'edge'), 'great', '100% is great');
select is((select score from s70_fit where who = 's70_t1' and k = 'over10'), 86,
  'exactly 10% over a must-have budget is half credit, not a miss: (13 + 64) / 90 = 85.6 -> 86%');
select is((select misses_must from s70_fit where who = 's70_t1' and k = 'over10'), false,
  'half credit on a must-have does not cap');
select is((select score from s70_fit where who = 's70_t1' and k = 'over11'), 49,
  'one rupee past 10% over a must-have budget: 77% capped at 49%');
select is((select band from s70_fit where who = 's70_t1' and k = 'over11'), 'misses_must',
  'the capped home is marked as missing a must-have');
select is((select score from s70_fit where who = 's70_t1' and k = 'baner'), 74,
  'same city not a picked area (0.4), more furnished (1), no pets (0): (26 + 8.8 + 18 + 14) / 90 = 74%');

-- 8-9) Not enough answers
select is((select score from s70_fit where who = 's70_thin' and k = 'edge'), null::integer,
  'one answered factor gives no %');
select is((select band from s70_fit where who = 's70_thin' and k = 'edge'), 'unknown',
  'one answered factor is "Not enough answers"');

-- 10-11) Room types
select is(pg_temp.credit('s70_mate', 'room2', 'property_type'), 1::numeric,
  'a flatmate seeker fits a room in a 2 BHK');
select is(pg_temp.credit('s70_share', 'room3sh', 'property_type'), 1::numeric,
  'a shared-room seeker fits a shared bedroom in a 3 BHK');

-- 12-13) Move-in date already past means today (India time)
select is(pg_temp.credit('s70_late', 'soon', 'move_in'), 0.5::numeric,
  'a move-in date 60 days ago vs a home free in 3 days (exact date): half, not 0');
select is(pg_temp.credit('s70_late', 'now', 'move_in'), 1::numeric,
  'a move-in date in the past vs a home free now: full');

-- 14) Gender unknown is not a clash
select is(pg_temp.credit('s70_nogen', 'women', 'household'), null::numeric,
  'a women-only home and a tenant who never said their gender: unknown, not 0');

-- 15-18) public.flat_fit: same numbers, city gate, no fake 0%
select tests.authenticate_as('s70_t1');
set local role authenticated;
select is((select score from public.flat_fit(array[(select id from s70_homes where k = 'over10')])), 86,
  'public.flat_fit returns the engine''s own %');
select is((select score from public.flat_fit(array[(select id from s70_homes where k = 'mumbai')])), 0,
  'a home in another city is 0%');
select is((select band from public.flat_fit(array[(select id from s70_homes where k = 'mumbai')])), 'low',
  'another city is low');

-- 18-20) deck_rank orders by the shown %
select is(
  (select array_agg(k order by d.rank_key desc)
     from public.deck_rank('listing', array(select id from s70_homes where k in ('baner','over11','edge','over10'))) d
     join s70_homes h on h.id = d.id),
  array['edge','over10','baner','over11'],
  'deck order follows the card %: 100, 86, 74, 49');
select is(
  (select (d.rank_key / 10000000) - 1
     from public.deck_rank('listing', array[(select id from s70_homes where k = 'over10')]) d),
  86, 'the leading part of rank_key is the card %');
reset role;

select tests.authenticate_as('s70_thin');
set local role authenticated;
select is((select score from public.flat_fit(array[(select id from s70_homes where k = 'edge')])), null::integer,
  'public.flat_fit keeps "not enough answers" as no %, never 0%');
select is((select band from public.flat_fit(array[(select id from s70_homes where k = 'edge')])), 'unknown',
  'and its band stays unknown');
select ok(
  (select rank_key from public.deck_rank('listing', array[(select id from s70_homes where k = 'edge')]))
    < 10000000,
  'a home with no % ranks below every scored home');
reset role;

select * from finish();
rollback;
