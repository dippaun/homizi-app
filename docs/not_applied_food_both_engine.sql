-- NOT APPLIED. Do not run supabase db push or execute this file unless Deep says yes.
--
-- Food "Both" means the person eats vegetarian and non-vegetarian food.
-- It is stored on the person's own habit: role_tenant_lifestyle.food.
-- The flatmate want (role_tenant_flatmate_wants.food) stays any / veg_only /
-- eggetarian_ok. A want cannot be "both".
--
-- flatmate_fit food factor, after this file:
--   want any, and either side's own habit is both, and the other person's diet
--     is known (not null or undisclosed): credit 1 (full).
--   want any, and neither side is both: still null (gap, excluded), unchanged.
--   want veg_only and the other person is both: credit 0 (not a match),
--     because both includes non-veg.
--   want eggetarian_ok and the other person is both: credit 0 (not a match).
--   A veg or vegan viewer whose ranked food want is any is still inferred to
--     eggetarian_ok. Own habit "both" does not trigger that inference.
-- flat_fit (homes) is not changed. A stored lifestyle "both" already falls
--   through to credit 1 there, even when the listing disallows non-veg.

alter table public.role_tenant_lifestyle drop constraint if exists rtl_food;
alter table public.role_tenant_lifestyle
  add constraint rtl_food check (
    food is null
    or food in ('veg', 'eggetarian', 'non_veg', 'vegan', 'both', 'undisclosed')
  );

do $$
begin
  if to_regclass('public.registration_fields') is null then
    return;
  end if;
  update public.registration_fields
     set options = '[
       {"value":"veg","label":"Veg"},
       {"value":"eggetarian","label":"Eggetarian"},
       {"value":"non_veg","label":"Non-veg"},
       {"value":"vegan","label":"Vegan"},
       {"value":"both","label":"Both (veg + non-veg)"},
       {"value":"undisclosed","label":"Prefer not to say"}
     ]'::jsonb
   where field_key = 'food';
end $$;

create or replace function private.mate_direction(a uuid, b uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $f$
declare
  ta public.role_tenant;  tb public.role_tenant;
  la public.role_tenant_lifestyle; lb public.role_tenant_lifestyle;
  ia public.account_identity; ib public.account_identity;
  wa public.role_tenant_flatmate_wants;
  rk text[]; mu text[];
  age_b int; pets_b text;
  inf text[] := '{}';
  fx jsonb;
begin
  select * into ta from public.role_tenant where user_id = a;
  select * into tb from public.role_tenant where user_id = b;
  select * into la from public.role_tenant_lifestyle where user_id = a;
  select * into lb from public.role_tenant_lifestyle where user_id = b;
  select * into ia from public.account_identity where user_id = a;
  select * into ib from public.account_identity where user_id = b;
  select * into wa from public.role_tenant_flatmate_wants where user_id = a;
  select coalesce(m.ranked, '{}'), coalesce(m.must_have, '{}') into rk, mu
    from public.match_preferences m where m.user_id = a and m.side = 'flatmate';
  rk := coalesce(rk, array['budget','location','move_in','flatmate_gender','food',
                           'smoking','sleep','cleanliness','guests','drinking','pets','work_style']);
  mu := coalesce(mu, '{}');
  -- A factor the person RANKED but left as 'any' falls back to "someone
  -- like me", taken from their own habits. It is marked inferred so the app
  -- can say "Based on your own habits. Set what you want."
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

  age_b := case when ib.date_of_birth is not null
                then extract(year from age(current_date, ib.date_of_birth))::int end;
  pets_b := case when tb.pets in ('dog','cat','other') then 'has'
                 when tb.pets = 'none' then 'none' end;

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
      'credit', case when ta.search_city is null or tb.search_city is null then null
                     when lower(btrim(ta.search_city)) <> lower(btrim(tb.search_city)) then 0
                     when cardinality(ta.preferred_localities) = 0 or cardinality(tb.preferred_localities) = 0 then 0.8
                     when array(select lower(btrim(x)) from unnest(ta.preferred_localities) x)
                          && array(select lower(btrim(x)) from unnest(tb.preferred_localities) x) then 1
                     else 0.6 end),
    jsonb_build_object('key','move_in','must','move_in' = any(mu),
      'mine', ta.move_in_date, 'theirs', tb.move_in_date,
      'credit', case when ta.move_in_date is null or tb.move_in_date is null then null
                     when abs(ta.move_in_date - tb.move_in_date) <= 15 then 1
                     when abs(ta.move_in_date - tb.move_in_date) <= 45 then 0.5 else 0 end),
    -- a stated gender preference is always a must
    jsonb_build_object('key','flatmate_gender','must', coalesce(wa.gender,'any') <> 'any',
      'mine', wa.gender, 'theirs', ib.gender,
      'credit', case when coalesce(wa.gender,'any') = 'any' or ib.gender is null or ib.gender = 'undisclosed' then null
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
      'credit', case
                     -- Unknown peer diet stays out of the score.
                     when lb.food is null or lb.food = 'undisclosed' then null
                     -- Want "any": full only when either person's own habit is
                     -- Both (eats veg and non-veg) and the peer diet is known.
                     -- Otherwise "any" stays a gap, as before.
                     when coalesce(wa.food,'any') = 'any' then
                       case when la.food = 'both' or lb.food = 'both' then 1 else null end
                     when wa.food = 'veg_only' then case lb.food when 'veg' then 1 when 'vegan' then 1
                                                      when 'eggetarian' then 0.3 else 0 end
                     -- eggetarian_ok: veg, vegan, eggetarian. Both includes non-veg, so 0.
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
    jsonb_build_object('key','language','must','language' = any(mu),
      'mine', to_jsonb(ia.languages), 'theirs', to_jsonb(ib.languages),
      'credit', case when cardinality(ia.languages) = 0 or cardinality(ib.languages) = 0 then null
                     when ia.languages && ib.languages then 1 else 0.3 end)
  );
  fx := (select jsonb_agg(e || jsonb_build_object('weight', private.fit_weight(rk, e->>'key') * private.learned_multiplier(a, 'flatmate', e->>'key'),
                                                   'learned', private.learned_multiplier(a, 'flatmate', e->>'key'),
                                                   'inferred', (e->>'key') = any(inf)))
           from jsonb_array_elements(fx) e);
  return private.fit_result(fx);
end;
$f$;

