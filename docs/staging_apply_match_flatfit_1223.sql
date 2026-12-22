-- HOMIZI staging: flatmate fit accuracy (23 Dec 2026)
-- Paste into the staging SQL editor. Same as supabase/migrations/20261223140000_match_accuracy_flatfit.sql.
-- Run after 20261223130000_match_accuracy_engine (it does not touch flat_fit, fit_result or deck_rank). Safe to run twice.

-- =====================================================================
-- HOMIZI · Flatmate fit accuracy (the match % is the USP)
-- Migration: 20261223140000_match_accuracy_flatfit.sql
--
-- The model is written down in docs/matching_flatfit.md. This migration
-- fixes the accuracy bugs found in private.mate_direction,
-- public.flatmate_fit and public.flatmate_habit_compare:
--
--  1. "Not enough answers" showed as 0%. flatmate_fit turned a missing
--     score into 0 (coalesce). A pair with nothing comparable now has no
--     score (null) and band 'unknown', which the app shows as
--     "Not enough answers". Another city still shows 0% (the owner's
--     13 Dec rule), and is the only case that gives 0 without answers.
--  2. One answered factor gave a full %. A single shared answer (say both
--     speak Hindi) scored 100%. A pair now needs at least 3 known factors
--     across both directions; with fewer it has no score, unless a
--     must-have is clearly missed (a real answer: capped at 49). Any pair
--     with 3 or more known factors always gets a score.
--  2b. Older flatmates with only a roommate_profiles row (shown in the
--     flatmate list) got no score at all, so their deck card had no %
--     badge. flatmate_fit now accepts the same people the list shows, and
--     their roommate_profiles answers fill what the new tables lack.
--  3. Areas: a person with no areas picked counted as an 80% area match
--     (a missing answer counted as a match). No areas on either side is
--     now "unknown" and left out of the score. Cities are compared with
--     private.city_key ("Pune, Maharashtra" = "pune"), not raw text.
--  4. Move-in: a move-in date already in the past was compared as that
--     old date, so two people both moving "now" looked months apart.
--     A past date counts as today, and today is the India date
--     (Asia/Kolkata), not the server's UTC date.
--  5. Gender "Same as me": when the person had not given their own
--     gender, every flatmate was a must-have MISS (capped at 49%). It is
--     now unknown and left out.
--  6. Languages: a missing identity row compared as "no shared
--     language" (30% credit). It is now unknown.
--  7. Noise ("Partying and noise") was asked in the app but never stored
--     or scored. New columns: role_tenant_lifestyle.noise_level (my own
--     home: quiet / balanced / social) and
--     role_tenant_flatmate_wants.noise (what I want, 'any' = no
--     preference). It is a scored factor; the flatmate factor list in
--     match_preferences accepts 'noise'.
--  8. "Same as you" lines (flatmate_habit_compare) now cover exactly the
--     habits the score reads: food, smoking, drinking, sleep, guests,
--     cleanliness, work from home, cooking, pets and noise. 'social'
--     (introvert / extrovert) is not scored and is no longer compared.
--     Each entry also names the score factor it feeds ('factor').
--
-- Unchanged on purpose:
--  - flatmate_fit is SYMMETRIC: the shown score is the geometric mean of
--    A's wants vs B's habits and B's wants vs A's habits, capped at 49 if
--    either side misses a must-have. A sees for B exactly what B sees for
--    A. Each side sees only its OWN factor rows (its wants vs the other's
--    answers); the other person's wants stay private.
--  - Weights by rank (26, 22, 18, ... min 4; unranked 3) and the learned
--    0.6..1.4 multiplier. Weights are normalised over the answered
--    factors, so they never need to add up to 100.
--  - deck_rank's private.mutual_fit (order only) is not changed.
--
-- Safe to run twice. Nothing is deleted. NOT APPLIED to staging: Grok
-- applies docs/staging_apply_match_flatfit_1223.sql.
-- Tests: supabase/tests/S71_flatfit.sql and
-- supabase/tests/rules-engine/test-matching/flatfit.test.mjs.
-- =====================================================================

begin;

-- ── 1. Noise answers ─────────────────────────────────────────────────

alter table public.role_tenant_lifestyle
  add column if not exists noise_level text;
alter table public.role_tenant_flatmate_wants
  add column if not exists noise text not null default 'any';

do $$ begin
  alter table public.role_tenant_lifestyle
    add constraint rtl_noise_level
    check (noise_level is null or noise_level in ('quiet','balanced','social'));
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.role_tenant_flatmate_wants
    add constraint fw_noise check (noise in ('any','quiet','balanced','social'));
exception when duplicate_object then null; end $$;

alter table public.match_preferences drop constraint if exists mp_mate_factors;
alter table public.match_preferences
  add constraint mp_mate_factors check (side <> 'flatmate' or (ranked || must_have || flexible) <@ array[
      'budget','location','move_in','flatmate_gender','age','food','smoking','drinking',
      'pets','sleep','guests','cleanliness','work_style','cooking','language','noise']::text[]);

-- ── 2. Helpers ───────────────────────────────────────────────────────

create schema if not exists private;

-- A city's comparable key (same body as 20261219120000).
create or replace function private.city_key(p_city text)
returns text
language sql
immutable
set search_path = ''
as $f$
  select nullif(lower(btrim(split_part(btrim(coalesce(p_city, '')), ',', 1))), '')
$f$;
revoke all on function private.city_key(text) from public, anon, authenticated;

-- Today in India. Move-in dates are India calendar dates.
create or replace function private.today_ist()
returns date
language sql
stable
set search_path = ''
as $f$
  select (now() at time zone 'Asia/Kolkata')::date
$f$;
revoke all on function private.today_ist() from public, anon, authenticated;

-- A pair needs this many known factors (both directions together) to show a %.
create or replace function private.mate_min_answered()
returns integer
language sql
immutable
set search_path = ''
as $f$ select 3 $f$;
revoke all on function private.mate_min_answered() from public, anon, authenticated;

-- One answer from an older roommate_profiles column, which may be text or
-- a multi-select text[] (20261019103000): the first value.
create or replace function private.rp_one(p jsonb)
returns text
language sql
immutable
set search_path = ''
as $f$
  select case jsonb_typeof(p)
           when 'array' then nullif(btrim(p ->> 0), '')
           when 'string' then nullif(btrim(p #>> '{}'), '')
         end
$f$;
revoke all on function private.rp_one(jsonb) from public, anon, authenticated;

-- ── 3. One direction: a's wants against b's answers ─────────────────

create or replace function private.mate_direction(a uuid, b uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
declare
  ta public.role_tenant;  tb public.role_tenant;
  la public.role_tenant_lifestyle; lb public.role_tenant_lifestyle;
  ia public.account_identity; ib public.account_identity;
  wa public.role_tenant_flatmate_wants;
  ra public.roommate_profiles; rb public.roommate_profiles;
  rk text[]; mu text[];
  age_b int; pets_b text;
  move_a date; move_b date; today date := private.today_ist();
  areas_a text[]; areas_b text[];
  langs_a text[]; langs_b text[];
  inf text[] := '{}';
  fx jsonb;
  res jsonb;
  answered int;
begin
  select * into ta from public.role_tenant where user_id = a;
  select * into tb from public.role_tenant where user_id = b;
  select * into la from public.role_tenant_lifestyle where user_id = a;
  select * into lb from public.role_tenant_lifestyle where user_id = b;
  select * into ia from public.account_identity where user_id = a;
  select * into ib from public.account_identity where user_id = b;
  select * into wa from public.role_tenant_flatmate_wants where user_id = a;
  select * into ra from public.roommate_profiles where user_id = a;
  select * into rb from public.roommate_profiles where user_id = b;
  -- Older flatmates have only a roommate_profiles row (the flatmate list
  -- shows them too). Their answers there fill what the new tables lack,
  -- and only values the new tables accept are used.
  if ta.user_id is null and ra.user_id is not null then
    ta.user_id := a; ta.search_city := nullif(btrim(ra.city), '');
    ta.preferred_localities := ra.localities; ta.budget_min_inr := ra.budget_min_inr;
    ta.budget_max_inr := ra.budget_max_inr; ta.move_in_date := ra.move_in_date;
  end if;
  if tb.user_id is null and rb.user_id is not null then
    tb.user_id := b; tb.search_city := nullif(btrim(rb.city), '');
    tb.preferred_localities := rb.localities; tb.budget_min_inr := rb.budget_min_inr;
    tb.budget_max_inr := rb.budget_max_inr; tb.move_in_date := rb.move_in_date;
    tb.pets := case private.rp_one(to_jsonb(rb.pets)) when 'has' then 'other' when 'none' then 'none' end;
  end if;
  if la.user_id is null and ra.user_id is not null then
    la.user_id := ra.user_id;
    la.food := case when private.rp_one(to_jsonb(ra.food)) in ('veg','eggetarian','non_veg') then private.rp_one(to_jsonb(ra.food)) end;
    la.smoking := case private.rp_one(to_jsonb(ra.smoking)) when 'never' then 'no' when 'sometimes' then 'occasional'
                                  when 'regularly' then 'yes' end;
    la.sleep_schedule := case private.rp_one(to_jsonb(ra.sleep)) when 'early' then 'early_riser' when 'night' then 'night_owl'
                                       when 'flexible' then 'flexible' end;
    la.cleanliness := case when ra.cleanliness between 1 and 5 then ra.cleanliness end;
    la.guests := case private.rp_one(to_jsonb(ra.guests)) when 'rare' then 'rarely' when 'sometimes' then 'occasionally'
                                when 'often' then 'frequently' end;
    la.work_from_home := case ra.wfh when 'office' then 'never' when 'hybrid' then 'hybrid'
                                     when 'home' then 'always' end;
    -- roommate_profiles.social is the quiet / balanced / social home question
    la.noise_level := case when private.rp_one(to_jsonb(ra.social)) in ('quiet','balanced','social') then private.rp_one(to_jsonb(ra.social)) end;
  end if;
  if lb.user_id is null and rb.user_id is not null then
    lb.user_id := rb.user_id;
    lb.food := case when private.rp_one(to_jsonb(rb.food)) in ('veg','eggetarian','non_veg') then private.rp_one(to_jsonb(rb.food)) end;
    lb.smoking := case private.rp_one(to_jsonb(rb.smoking)) when 'never' then 'no' when 'sometimes' then 'occasional'
                                  when 'regularly' then 'yes' end;
    lb.sleep_schedule := case private.rp_one(to_jsonb(rb.sleep)) when 'early' then 'early_riser' when 'night' then 'night_owl'
                                       when 'flexible' then 'flexible' end;
    lb.cleanliness := case when rb.cleanliness between 1 and 5 then rb.cleanliness end;
    lb.guests := case private.rp_one(to_jsonb(rb.guests)) when 'rare' then 'rarely' when 'sometimes' then 'occasionally'
                                when 'often' then 'frequently' end;
    lb.work_from_home := case rb.wfh when 'office' then 'never' when 'hybrid' then 'hybrid'
                                     when 'home' then 'always' end;
    -- roommate_profiles.social is the quiet / balanced / social home question
    lb.noise_level := case when private.rp_one(to_jsonb(rb.social)) in ('quiet','balanced','social') then private.rp_one(to_jsonb(rb.social)) end;
  end if;
  if ia.gender is null and ra.gender in ('woman','man') then ia.gender := ra.gender; end if;
  if ib.gender is null and rb.gender in ('woman','man') then ib.gender := rb.gender; end if;
  if cardinality(coalesce(ia.languages, '{}')) = 0 and ra.user_id is not null then ia.languages := ra.languages; end if;
  if cardinality(coalesce(ib.languages, '{}')) = 0 and rb.user_id is not null then ib.languages := rb.languages; end if;
  if wa.user_id is null and ra.gender_preference in ('women','men','same') then
    wa.gender := ra.gender_preference;
  end if;
  select coalesce(m.ranked, '{}'), coalesce(m.must_have, '{}') into rk, mu
    from public.match_preferences m where m.user_id = a and m.side = 'flatmate';
  rk := coalesce(rk, array['budget','location','move_in','flatmate_gender','food',
                           'smoking','sleep','cleanliness','guests','drinking','pets','work_style']);
  mu := coalesce(mu, '{}');
  -- A factor the person RANKED but left as 'any' falls back to "someone
  -- like me", from their own habits, marked inferred.
  if 'sleep' = any(rk) and coalesce(wa.sleep,'any') = 'any' and la.sleep_schedule in ('early_riser','night_owl') then
    wa.sleep := la.sleep_schedule; inf := array_append(inf, 'sleep');
  end if;
  if 'guests' = any(rk) and coalesce(wa.guests,'any') = 'any' and la.guests in ('rarely','occasionally') then
    wa.guests := la.guests; inf := array_append(inf, 'guests');
  end if;
  if 'cleanliness' = any(rk) and wa.cleanliness_min is null and la.cleanliness is not null then
    wa.cleanliness_min := greatest(la.cleanliness - 1, 1); inf := array_append(inf, 'cleanliness');
  end if;
  if 'work_style' = any(rk) and coalesce(wa.work_style,'any') = 'any' and la.work_from_home is not null then
    wa.work_style := case la.work_from_home when 'never' then 'office' when 'always' then 'home' else 'hybrid' end;
    inf := array_append(inf, 'work_style');
  end if;
  if 'smoking' = any(rk) and coalesce(wa.smoking,'any') = 'any' and la.smoking = 'no' then
    wa.smoking := 'outside_only'; inf := array_append(inf, 'smoking');
  end if;
  if 'drinking' = any(rk) and coalesce(wa.drinking,'any') = 'any' and la.drinking = 'no' then
    wa.drinking := 'occasional_ok'; inf := array_append(inf, 'drinking');
  end if;
  if 'food' = any(rk) and coalesce(wa.food,'any') = 'any' and la.food in ('veg','vegan') then
    wa.food := 'eggetarian_ok'; inf := array_append(inf, 'food');
  end if;
  if 'noise' = any(rk) and coalesce(wa.noise,'any') = 'any' and la.noise_level = 'quiet' then
    wa.noise := 'quiet'; inf := array_append(inf, 'noise');
  end if;

  age_b := case when ib.date_of_birth is not null
                then extract(year from age(today, ib.date_of_birth))::int
                else rb.age::int end;
  pets_b := case when tb.pets in ('dog','cat','other') then 'has'
                 when tb.pets = 'none' then 'none' end;
  -- A move-in date already passed means "now".
  move_a := case when ta.move_in_date is not null then greatest(ta.move_in_date, today) end;
  move_b := case when tb.move_in_date is not null then greatest(tb.move_in_date, today) end;
  areas_a := array(select distinct lower(btrim(x)) from unnest(coalesce(ta.preferred_localities, '{}')) x
                    where nullif(btrim(x), '') is not null);
  areas_b := array(select distinct lower(btrim(x)) from unnest(coalesce(tb.preferred_localities, '{}')) x
                    where nullif(btrim(x), '') is not null);
  langs_a := array(select distinct lower(btrim(x)) from unnest(coalesce(ia.languages, '{}')) x
                    where nullif(btrim(x), '') is not null);
  langs_b := array(select distinct lower(btrim(x)) from unnest(coalesce(ib.languages, '{}')) x
                    where nullif(btrim(x), '') is not null);

  fx := jsonb_build_array(
    jsonb_build_object('key','budget','must','budget' = any(mu),
      'mine', jsonb_build_array(ta.budget_min_inr, ta.budget_max_inr),
      'theirs', jsonb_build_array(tb.budget_min_inr, tb.budget_max_inr),
      'credit', case when ta.budget_max_inr is null or tb.budget_max_inr is null then null
                     when greatest(coalesce(ta.budget_min_inr,0), coalesce(tb.budget_min_inr,0))
                          <= least(ta.budget_max_inr, tb.budget_max_inr) then 1
                     when greatest(coalesce(ta.budget_min_inr,0), coalesce(tb.budget_min_inr,0))
                          - least(ta.budget_max_inr, tb.budget_max_inr) <= 0.15 * ta.budget_max_inr then 0.5
                     else 0 end),
    jsonb_build_object('key','location','must','location' = any(mu),
      'mine', to_jsonb(ta.preferred_localities), 'theirs', to_jsonb(tb.preferred_localities),
      'credit', case when private.city_key(ta.search_city) is null or private.city_key(tb.search_city) is null then null
                     when private.city_key(ta.search_city) <> private.city_key(tb.search_city) then 0
                     when cardinality(areas_a) = 0 or cardinality(areas_b) = 0 then null
                     when areas_a && areas_b then 1
                     else 0.6 end),
    jsonb_build_object('key','move_in','must','move_in' = any(mu),
      'mine', ta.move_in_date, 'theirs', tb.move_in_date,
      'credit', case when move_a is null or move_b is null then null
                     when abs(move_a - move_b) <= 15 then 1
                     when abs(move_a - move_b) <= 45 then 0.5 else 0 end),
    -- a stated gender preference is always a must
    jsonb_build_object('key','flatmate_gender','must', coalesce(wa.gender,'any') <> 'any',
      'mine', wa.gender, 'theirs', ib.gender,
      'credit', case when coalesce(wa.gender,'any') = 'any' or ib.gender is null or ib.gender = 'undisclosed' then null
                     when wa.gender = 'same' and (ia.gender is null or ia.gender = 'undisclosed') then null
                     when (wa.gender = 'women' and ib.gender = 'woman')
                       or (wa.gender = 'men' and ib.gender = 'man')
                       or (wa.gender = 'same' and ib.gender = ia.gender) then 1
                     else 0 end),
    jsonb_build_object('key','age','must','age' = any(mu),
      'mine', jsonb_build_array(wa.age_min, wa.age_max), 'theirs', age_b,
      'credit', case when (wa.age_min is null and wa.age_max is null) or age_b is null then null
                     when age_b between coalesce(wa.age_min,18) and coalesce(wa.age_max,80) then 1
                     when age_b between coalesce(wa.age_min,18) - 3 and coalesce(wa.age_max,80) + 3 then 0.5
                     else 0 end),
    jsonb_build_object('key','food','must','food' = any(mu),
      'mine', wa.food, 'theirs', lb.food,
      'credit', case when coalesce(wa.food,'any') = 'any' or lb.food is null or lb.food = 'undisclosed' then null
                     when wa.food = 'veg_only' then case lb.food when 'veg' then 1 when 'vegan' then 1
                                                      when 'eggetarian' then 0.3 else 0 end
                     else case when lb.food in ('veg','vegan','eggetarian') then 1 else 0 end end),
    jsonb_build_object('key','smoking','must','smoking' = any(mu),
      'mine', wa.smoking, 'theirs', lb.smoking,
      'credit', case when coalesce(wa.smoking,'any') = 'any' or lb.smoking is null or lb.smoking = 'undisclosed' then null
                     when wa.smoking = 'never' then case lb.smoking when 'no' then 1 when 'occasional' then 0.3 else 0 end
                     else case lb.smoking when 'no' then 1 when 'occasional' then 0.7 else 0.4 end end),
    jsonb_build_object('key','drinking','must','drinking' = any(mu),
      'mine', wa.drinking, 'theirs', lb.drinking,
      'credit', case when coalesce(wa.drinking,'any') = 'any' or lb.drinking is null or lb.drinking = 'undisclosed' then null
                     when wa.drinking = 'never' then case lb.drinking when 'no' then 1 when 'occasional' then 0.3 else 0 end
                     else case lb.drinking when 'yes' then 0.5 else 1 end end),
    jsonb_build_object('key','pets','must','pets' = any(mu),
      'mine', wa.pets, 'theirs', pets_b,
      'credit', case when coalesce(wa.pets,'any') = 'any' or pets_b is null then null
                     when wa.pets = 'no_pets' then case when pets_b = 'none' then 1 else 0 end
                     else 1 end),
    jsonb_build_object('key','sleep','must','sleep' = any(mu),
      'mine', wa.sleep, 'theirs', lb.sleep_schedule,
      'credit', case when coalesce(wa.sleep,'any') = 'any' or lb.sleep_schedule is null then null
                     when lb.sleep_schedule = wa.sleep then 1
                     when lb.sleep_schedule = 'flexible' then 0.6 else 0 end),
    jsonb_build_object('key','guests','must','guests' = any(mu),
      'mine', wa.guests, 'theirs', lb.guests,
      'credit', case when coalesce(wa.guests,'any') = 'any' or lb.guests is null then null
                     when wa.guests = 'rarely' then case lb.guests when 'rarely' then 1 when 'occasionally' then 0.5 else 0 end
                     else case lb.guests when 'frequently' then 0.4 else 1 end end),
    jsonb_build_object('key','cleanliness','must','cleanliness' = any(mu),
      'mine', wa.cleanliness_min, 'theirs', lb.cleanliness,
      'credit', case when wa.cleanliness_min is null or lb.cleanliness is null then null
                     when lb.cleanliness >= wa.cleanliness_min then 1
                     when lb.cleanliness = wa.cleanliness_min - 1 then 0.5 else 0 end),
    jsonb_build_object('key','work_style','must','work_style' = any(mu),
      'mine', wa.work_style, 'theirs', lb.work_from_home,
      'credit', case when coalesce(wa.work_style,'any') = 'any' or lb.work_from_home is null then null
                     when (wa.work_style = 'office' and lb.work_from_home = 'never')
                       or (wa.work_style = 'home' and lb.work_from_home = 'always')
                       or (wa.work_style = 'hybrid' and lb.work_from_home = 'hybrid') then 1
                     when lb.work_from_home = 'hybrid' or wa.work_style = 'hybrid' then 0.5
                     else 0 end),
    jsonb_build_object('key','cooking','must','cooking' = any(mu),
      'mine', wa.cooking, 'theirs', lb.cooking,
      'credit', case when coalesce(wa.cooking,'any') = 'any' or lb.cooking is null then null
                     when wa.cooking = 'cook_together' then case lb.cooking when 'prefer_not' then 0.5 else 1 end
                     else 1 end),
    jsonb_build_object('key','noise','must','noise' = any(mu),
      'mine', wa.noise, 'theirs', lb.noise_level,
      'credit', case when coalesce(wa.noise,'any') = 'any' or lb.noise_level is null then null
                     when wa.noise = 'quiet' then case lb.noise_level when 'quiet' then 1 when 'balanced' then 0.5 else 0 end
                     when wa.noise = 'balanced' then case lb.noise_level when 'social' then 0.5 else 1 end
                     else 1 end),
    jsonb_build_object('key','language','must','language' = any(mu),
      'mine', to_jsonb(ia.languages), 'theirs', to_jsonb(ib.languages),
      'credit', case when cardinality(langs_a) = 0 or cardinality(langs_b) = 0 then null
                     when langs_a && langs_b then 1 else 0.3 end)
  );
  fx := (select jsonb_agg(e || jsonb_build_object('weight', private.fit_weight(rk, e->>'key') * private.learned_multiplier(a, 'flatmate', e->>'key'),
                                                   'learned', private.learned_multiplier(a, 'flatmate', e->>'key'),
                                                   'inferred', (e->>'key') = any(inf)))
           from jsonb_array_elements(fx) e);
  res := private.fit_result(fx);
  answered := (select count(*)::int from jsonb_array_elements(fx) e where e->>'credit' is not null);
  -- The minimum-data rule is applied per pair in flatmate_fit.
  return res || jsonb_build_object('answered', answered);
end;
$f$;

revoke all on function private.mate_direction(uuid, uuid) from public, anon, authenticated;

-- ── 4. The one flatmate score per pair (symmetric) ──────────────────

create or replace function public.flatmate_fit(p_user_ids uuid[])
returns table (user_id uuid, score integer, band text, estimated boolean,
               misses_must boolean, my_side integer, their_side integer, factors jsonb)
language plpgsql stable security definer set search_path = '' as $f$
declare
  me uuid := auth.uid();
  other uuid;
  mine jsonb; theirs jsonb;
  s1 int; s2 int; m int;
  city_me text; city_other text;
begin
  if me is null then return; end if;
  select private.city_key(coalesce(nullif(btrim(t.search_city), ''), nullif(btrim(ai.current_city), ''), nullif(btrim(rp.city), '')))
    into city_me
    from (select me as u) x
    left join public.role_tenant t on t.user_id = x.u
    left join public.account_identity ai on ai.user_id = x.u
    left join public.roommate_profiles rp on rp.user_id = x.u;
  foreach other in array coalesce(p_user_ids, '{}') loop
    continue when other is null or other = me;
    -- only people who chose to be found as a flatmate, never a blocked pair
    -- (the same people the flatmate list shows: a role_tenant opt-in, or
    -- an older roommate_profiles opt-in; a roommate_profiles opt-out wins)
    continue when not (
      exists (select 1 from public.role_tenant t
               where t.user_id = other
                 and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false))
      or exists (select 1 from public.roommate_profiles rp
                  where rp.user_id = other and rp.discoverable is true and rp.open_to_flatmates is true));
    continue when exists (select 1 from public.roommate_profiles rp
                           where rp.user_id = other
                             and (rp.discoverable is not true or rp.open_to_flatmates is not true));
    continue when exists (select 1 from public.blocks bl
                           where (bl.blocker_id = me and bl.blocked_user_id = other)
                              or (bl.blocker_id = other and bl.blocked_user_id = me));
    mine   := private.mate_direction(me, other);
    theirs := private.mate_direction(other, me);
    s1 := (mine->>'score')::int;
    s2 := (theirs->>'score')::int;
    -- Minimum data: the pair needs at least 3 factors known across both
    -- directions. Fewer is "Not enough answers", unless a must-have is
    -- clearly missed (a real answer, capped at 49).
    if coalesce((mine->>'answered')::int, 0) + coalesce((theirs->>'answered')::int, 0)
         < private.mate_min_answered()
       and not coalesce((mine->>'misses_must')::boolean, false)
       and not coalesce((theirs->>'misses_must')::boolean, false) then
      s1 := null; s2 := null;
    end if;
    -- Geometric mean: the same both ways, and one bad side pulls it down.
    m := case when s1 is null then s2 when s2 is null then s1
              else round(sqrt(s1::numeric * s2))::int end;
    user_id     := other;
    my_side     := s1;
    their_side  := s2;
    misses_must := coalesce((mine->>'misses_must')::boolean, false)
                or coalesce((theirs->>'misses_must')::boolean, false);
    score       := case when misses_must then least(m, 49) else m end;
    estimated   := coalesce((mine->>'estimated')::boolean, true)
                or coalesce((theirs->>'estimated')::boolean, true)
                or s1 is null or s2 is null;
    select private.city_key(coalesce(nullif(btrim(t.search_city), ''), nullif(btrim(ai.current_city), ''), nullif(btrim(rp.city), '')))
      into city_other
      from (select other as u) x
      left join public.role_tenant t on t.user_id = x.u
      left join public.account_identity ai on ai.user_id = x.u
      left join public.roommate_profiles rp on rp.user_id = x.u;
    -- Another city: nothing comparable, 0% (13 Dec rule). Unknown city:
    -- the factors decide.
    if city_me is not null and city_other is not null and city_me <> city_other then
      score := 0;
      misses_must := false;
      estimated := false;
    end if;
    -- No score is "Not enough answers", never 0%.
    band        := case when score is null then 'unknown'
                        when score = 0 then 'low'
                        when misses_must then 'misses_must'
                        when score >= 85 then 'great' when score >= 70 then 'good'
                        when score >= 50 then 'partial' else 'low' end;
    if score is null then
      estimated := true;
    end if;
    -- Only MY side's factor detail is returned: what I want vs who they
    -- are. Their wants stay private.
    factors     := coalesce(mine->'factors', '[]'::jsonb);
    return next;
  end loop;
end;
$f$;

revoke all on function public.flatmate_fit(uuid[]) from public, anon;
grant execute on function public.flatmate_fit(uuid[]) to authenticated;

-- ── 5. "Same as you": exactly the habits the score reads ────────────

-- { "<key>": { "same": bool, "mine": text, "factor": text } } for each
-- habit both people answered. Keys are the profile's habit keys; 'factor'
-- is the flatmate_fit factor the habit feeds. Never for yourself or a
-- blocked pair. Unanswered or "undisclosed" on either side is left out.
create or replace function public.flatmate_habit_compare(p_user uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $f$
declare
  me uuid := (select auth.uid());
  a public.role_tenant_lifestyle;
  b public.role_tenant_lifestyle;
  pets_a text; pets_b text;
  res jsonb := '{}'::jsonb;
  pair record;
begin
  if me is null or p_user is null or p_user = me then
    return '{}'::jsonb;
  end if;
  if exists (
    select 1 from public.blocks bl
     where (bl.blocker_id = me and bl.blocked_user_id = p_user)
        or (bl.blocker_id = p_user and bl.blocked_user_id = me)
  ) then
    return '{}'::jsonb;
  end if;
  select * into a from public.role_tenant_lifestyle where user_id = me;
  select * into b from public.role_tenant_lifestyle where user_id = p_user;
  if a.user_id is null or b.user_id is null then
    return '{}'::jsonb;
  end if;
  -- Pets as the score reads them: has pets or not (not which pet).
  select case when t.pets in ('dog','cat','other') then 'has_pets' when t.pets = 'none' then 'no_pets' end
    into pets_a from public.role_tenant t where t.user_id = me;
  select case when t.pets in ('dog','cat','other') then 'has_pets' when t.pets = 'none' then 'no_pets' end
    into pets_b from public.role_tenant t where t.user_id = p_user;
  for pair in
    select v.k, v.factor, v.mine, v.theirs from (values
      ('food', 'food', a.food, b.food),
      ('smoking', 'smoking', a.smoking, b.smoking),
      ('drinking', 'drinking', a.drinking, b.drinking),
      ('sleep', 'sleep', a.sleep_schedule, b.sleep_schedule),
      ('guests', 'guests', a.guests, b.guests),
      ('wfh', 'work_style', a.work_from_home, b.work_from_home),
      ('cooking', 'cooking', a.cooking, b.cooking),
      ('cleanliness', 'cleanliness', a.cleanliness::text, b.cleanliness::text),
      ('pets', 'pets', pets_a, pets_b),
      ('noise', 'noise', a.noise_level, b.noise_level)
    ) v(k, factor, mine, theirs)
  loop
    continue when nullif(btrim(coalesce(pair.mine, '')), '') is null
               or nullif(btrim(coalesce(pair.theirs, '')), '') is null
               or lower(pair.mine) = 'undisclosed'
               or lower(pair.theirs) = 'undisclosed';
    res := res || jsonb_build_object(pair.k, jsonb_build_object(
      'same', lower(btrim(pair.mine)) = lower(btrim(pair.theirs)),
      'mine', btrim(pair.mine),
      'factor', pair.factor));
  end loop;
  return res;
end;
$f$;

revoke all on function public.flatmate_habit_compare(uuid) from public, anon;
grant execute on function public.flatmate_habit_compare(uuid) to authenticated;

commit;

-- Check: select * from public.flatmate_fit(array['<flatmate uuid>']::uuid[]);
