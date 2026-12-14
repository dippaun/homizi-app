-- HOM-83: friendly match reasons are Dart-only. Scores, bands and weights must
-- not move. The rules engine returns structured factors and no reason text;
-- this test pins both facts so a later edit that adds text or shifts a score
-- shows up here. No SQL migration goes with this change.
begin;
create extension if not exists pgtap;
select plan(11);

-- private.fit_result: fixed inputs, fixed outputs (checked against the live
-- database on 15 Dec 2026).
create temp table s47 as
select private.fit_result('[{"key":"budget","weight":10,"credit":1},{"key":"location","weight":6,"credit":0.4},{"key":"pets","weight":4,"credit":null}]'::jsonb) a,
       private.fit_result('[{"key":"pets","weight":5,"credit":0,"must":true},{"key":"budget","weight":10,"credit":1}]'::jsonb) b,
       private.fit_result('[{"key":"budget","weight":10,"credit":1},{"key":"food","weight":8,"credit":1}]'::jsonb, true) c,
       private.fit_result('[{"key":"budget","weight":10,"credit":null}]'::jsonb) d;

select is((select (a ->> 'score')::int from s47), 78, 'weighted score is unchanged (10x1 + 6x0.4 over 16)');
select is((select a ->> 'band' from s47), 'good', 'band is unchanged');
select is((select (b ->> 'score')::int from s47), 49, 'a must-have miss still caps the score at 49');
select is((select b ->> 'band' from s47), 'misses_must', 'a must-have miss still has its own band');
select is((select (c ->> 'estimated')::boolean from s47), true, 'an approximate input is still marked estimated');
select is((select a -> 'factors' -> 2 ->> 'state' from s47), 'gap', 'an unanswered factor is still a gap, left out of the score');
select is((select (d ->> 'score') from s47), null, 'nothing answered still gives no score');

-- The engine returns values and states, never sentences.
select ok(not exists (
  select 1
    from s47, lateral (values (a), (b), (c), (d)) r(j),
         jsonb_array_elements(r.j -> 'factors') e,
         jsonb_object_keys(e) k
   where k in ('reason', 'reasons', 'explanation', 'text', 'label', 'note', 'message')),
  'fit_result factors carry no reason text');

-- flat_fit_as against a real home: the credits a friendly reason is built from.
select tests.create_supabase_user('s47_host');
select tests.create_supabase_user('s47_tenant');
insert into public.role_tenant (user_id, search_city, looking_for, budget_max_inr, preferred_localities)
values (tests.get_supabase_uid('s47_tenant'), 'Pune', array['entire_home'], 25000, array['Kothrud']);

create temp table s47_ids as
select gen_random_uuid() id, 'Kothrud' loc, 14500 rent
union all select gen_random_uuid(), 'Baner', 26000;

insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status)
select id, tests.get_supabase_uid('s47_host'), 'S47 ' || loc, loc, 'Pune', 'apartment'::public.property_type,
       (enum_range(null::public.furnishing))[1], rent, 'published'
  from s47_ids;

create temp table s47_fit as
select i.loc, f.factors
  from s47_ids i
  cross join lateral private.flat_fit_as(tests.get_supabase_uid('s47_tenant'), array[i.id]) f;

select is((select (e ->> 'credit')::numeric from s47_fit, jsonb_array_elements(factors) e
            where loc = 'Kothrud' and e ->> 'key' = 'budget'), 1::numeric,
  'budget: under the maximum is full credit');
select is((select (e ->> 'credit')::numeric from s47_fit, jsonb_array_elements(factors) e
            where loc = 'Baner' and e ->> 'key' = 'budget'), 0.5::numeric,
  'budget: up to 10% over is half credit');
select is((select (e ->> 'credit')::numeric from s47_fit, jsonb_array_elements(factors) e
            where loc = 'Baner' and e ->> 'key' = 'location'), 0.4::numeric,
  'location: same city, not a picked area is 0.4');

select * from finish();
rollback;
