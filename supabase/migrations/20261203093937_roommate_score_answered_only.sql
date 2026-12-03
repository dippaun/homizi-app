-- roommate_score_answered_only
-- Approved by Deep (t204s1825): score roommates only on questions both people
-- answered. A factor is left out (no points, not a match or mismatch, and no
-- 'why this match' reason) when either person has no answer (null, empty, or
-- never asked). The percent is then earned / max of the included factors,
-- rounded. If they share no answered factor, the score is 0 (the pair is still
-- listed when they are in the same city). Factor weights and the returned
-- shape (score, rows, highlights; row key/label/ok/detail/points/max) are
-- unchanged. Wrappers already read this function's score, so they are not
-- replaced.

create or replace function public._roommate_compatibility_detail(p_a uuid, p_b uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public'
as $function$
declare
  l public.roommate_profiles;
  r public.roommate_profiles;
  v_city integer;
  v_locality integer;
  v_budget integer;
  v_move integer;
  v_gender integer;
  v_occupancy integer;
  v_food integer;
  v_smoking integer;
  v_pets integer;
  v_sleep integer;
  v_clean integer;
  v_social integer;
  v_wfh integer;
  v_cooking integer;
  v_guests integer;
  v_languages integer;
  v_hobbies integer;
  v_thoughts integer;
  v_food_conflict boolean;
  v_smoke_conflict boolean;
  v_pet_conflict boolean;
  v_rows jsonb := '[]'::jsonb;
  v_highlights jsonb := '[]'::jsonb;
  v_score integer;
  v_label text;
  v_days integer;
  v_earned integer := 0;
  v_max integer := 0;
begin
  l := private.roommate_card_row(p_a);
  r := private.roommate_card_row(p_b);
  if l.user_id is null or r.user_id is null then
    return jsonb_build_object('score', 0, 'rows', '[]'::jsonb, 'highlights', '[]'::jsonb);
  end if;

  if lower(btrim(coalesce(l.city, ''))) <> ''
     and lower(btrim(coalesce(r.city, ''))) <> '' then
    v_city := case
      when lower(btrim(l.city)) = lower(btrim(r.city)) then 12
      else 0
    end;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('city', 'City', v_city, 12,
        case when v_city = 12 then 'Same city.' else 'Different cities.' end)
    );
    v_earned := v_earned + v_city;
    v_max := v_max + 12;
    if v_city = 12 then
      v_highlights := v_highlights || jsonb_build_array(
        'You both look in ' || btrim(l.city) || '.'
      );
    end if;
  end if;

  if cardinality(public._roommate_norm_values(l.localities)) > 0
     and cardinality(public._roommate_norm_values(r.localities)) > 0 then
    v_locality := public._roommate_locality_points(l.city, r.city, l.localities, r.localities);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('locality', 'Locality', v_locality, 10, case v_locality
        when 10 then 'Shared locality.'
        when 6 then 'Locality not set.'
        when 4 then 'Same city, different localities.'
        else 'No shared locality.'
      end)
    );
    v_earned := v_earned + v_locality;
    v_max := v_max + 10;
    select btrim(left_item) into v_label
    from unnest(l.localities) as left_item
    where btrim(left_item) <> ''
      and exists (
        select 1 from unnest(r.localities) as right_item
        where lower(btrim(right_item)) = lower(btrim(left_item))
          and btrim(right_item) <> ''
      )
    limit 1;
    if v_label is not null then
      v_highlights := v_highlights || jsonb_build_array('You both named ' || v_label || '.');
    end if;
  end if;

  if (l.budget_min_inr is not null or l.budget_max_inr is not null)
     and (r.budget_min_inr is not null or r.budget_max_inr is not null) then
    v_budget := public._roommate_budget_points(
      l.budget_min_inr, l.budget_max_inr, r.budget_min_inr, r.budget_max_inr
    );
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('budget', 'Budget', v_budget, 12, case
        when v_budget = 12 then 'Budgets overlap.'
        when v_budget = 6 then 'Budgets are close.'
        else 'Budgets do not overlap.'
      end)
    );
    v_earned := v_earned + v_budget;
    v_max := v_max + 12;
    if v_budget = 12 then
      v_highlights := v_highlights || jsonb_build_array('You both fit an overlapping budget.');
    end if;
  end if;

  if l.move_in_date is not null and r.move_in_date is not null then
    v_days := abs(l.move_in_date - r.move_in_date);
    v_move := case when v_days <= 30 then 8 when v_days <= 60 then 4 else 0 end;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('move_in', 'Move-in', v_move, 8, case
        when v_move = 8 then 'Move-in dates are within a month.'
        when v_move = 4 then 'Move-in dates are within two months.'
        else 'Move-in dates are far apart.'
      end)
    );
    v_earned := v_earned + v_move;
    v_max := v_max + 8;
    if v_move = 8 then
      v_highlights := v_highlights || jsonb_build_array(
        'You both want to move within a month of each other.'
      );
    end if;
  end if;

  if lower(btrim(coalesce(l.gender_preference, ''))) <> ''
     and lower(btrim(coalesce(r.gender_preference, ''))) <> '' then
    if public._roommate_accepts(l.gender_preference, l.gender, r.gender)
       and public._roommate_accepts(r.gender_preference, r.gender, l.gender) then
      v_gender := 8;
    else
      v_gender := 0;
    end if;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('gender', 'Gender preference', v_gender, 8,
        case when v_gender = 8 then 'Gender preferences fit.' else 'A gender preference does not fit.' end)
    );
    v_earned := v_earned + v_gender;
    v_max := v_max + 8;
  end if;

  if lower(btrim(coalesce(l.occupancy, ''))) <> ''
     and lower(btrim(coalesce(r.occupancy, ''))) <> '' then
    if lower(btrim(l.occupancy)) = 'any'
       or lower(btrim(r.occupancy)) = 'any'
       or lower(btrim(l.occupancy)) = lower(btrim(r.occupancy)) then
      v_occupancy := 4;
    else
      v_occupancy := 0;
    end if;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('occupancy', 'Occupancy', v_occupancy, 4,
        case when v_occupancy = 4 then 'Occupancy preferences fit.' else 'Occupancy preferences differ.' end)
    );
    v_earned := v_earned + v_occupancy;
    v_max := v_max + 4;
  end if;

  if cardinality(public._roommate_norm_values(l.food)) > 0
     and cardinality(public._roommate_norm_values(r.food)) > 0 then
    v_food_conflict := public._roommate_any_conflict(l.food, r.food, 'food');
    v_food := case
      when v_food_conflict and (l.food_dealbreaker or r.food_dealbreaker) then 0
      else 2
    end;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('food', 'Food', v_food, 2,
        case when v_food = 2 then 'Food habits fit.' else 'A food dealbreaker conflicts.' end)
    );
    v_earned := v_earned + v_food;
    v_max := v_max + 2;
  end if;

  if cardinality(public._roommate_norm_values(l.smoking)) > 0
     and cardinality(public._roommate_norm_values(r.smoking)) > 0 then
    v_smoke_conflict := public._roommate_any_conflict(l.smoking, r.smoking, 'smoking');
    v_smoking := case
      when v_smoke_conflict and (l.smoking_dealbreaker or r.smoking_dealbreaker) then 0
      else 2
    end;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('smoking', 'Smoking', v_smoking, 2,
        case when v_smoking = 2 then 'Smoking habits fit.' else 'A smoking dealbreaker conflicts.' end)
    );
    v_earned := v_earned + v_smoking;
    v_max := v_max + 2;
  end if;

  if cardinality(public._roommate_norm_values(l.pets)) > 0
     and cardinality(public._roommate_norm_values(r.pets)) > 0 then
    v_pet_conflict := public._roommate_any_conflict(l.pets, r.pets, 'pets');
    v_pets := case
      when v_pet_conflict and (l.pets_dealbreaker or r.pets_dealbreaker) then 0
      else 2
    end;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('pets', 'Pets', v_pets, 2,
        case when v_pets = 2 then 'Pet habits fit.' else 'A pet dealbreaker conflicts.' end)
    );
    v_earned := v_earned + v_pets;
    v_max := v_max + 2;
  end if;

  if cardinality(public._roommate_norm_values(l.sleep)) > 0
     and cardinality(public._roommate_norm_values(r.sleep)) > 0 then
    v_sleep := public._roommate_scale_any(l.sleep, r.sleep, array['early', 'flexible', 'night'], 5, 3, 0, 3);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('sleep', 'Sleep', v_sleep, 5, case
        when v_sleep = 5 then 'Sleep schedules match.'
        when v_sleep = 0 then 'Sleep schedules differ.'
        else 'Sleep schedules are close or not set.'
      end)
    );
    v_earned := v_earned + v_sleep;
    v_max := v_max + 5;
    v_label := null;
    select item into v_label
    from unnest(public._roommate_norm_values(l.sleep)) as item
    where item in (select unnest(public._roommate_norm_values(r.sleep)))
    limit 1;
    if v_label is not null and v_label in ('early', 'flexible', 'night') then
      v_highlights := v_highlights || jsonb_build_array(
        case v_label
          when 'early' then 'You both keep early hours.'
          when 'night' then 'You both keep late hours.'
          else 'You both keep flexible hours.'
        end
      );
    end if;
  end if;

  if l.cleanliness between 1 and 5 and r.cleanliness between 1 and 5 then
    v_clean := case abs(l.cleanliness - r.cleanliness)
      when 0 then 5
      when 1 then 3
      when 2 then 1
      else 0
    end;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('cleanliness', 'Cleanliness', v_clean, 5, case
        when v_clean = 5 then 'Cleanliness matches.'
        when v_clean = 0 then 'Cleanliness is far apart.'
        else 'Cleanliness is close or not set.'
      end)
    );
    v_earned := v_earned + v_clean;
    v_max := v_max + 5;
    if l.cleanliness >= 4 and r.cleanliness >= 4
       and abs(l.cleanliness - r.cleanliness) <= 1 then
      v_highlights := v_highlights || jsonb_build_array('You both like a tidy home.');
    end if;
  end if;

  if cardinality(public._roommate_norm_values(l.social)) > 0
     and cardinality(public._roommate_norm_values(r.social)) > 0 then
    v_social := public._roommate_scale_any(l.social, r.social, array['quiet', 'balanced', 'social'], 5, 3, 0, 3);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('social', 'Social', v_social, 5, case
        when v_social = 5 then 'Social levels match.'
        when v_social = 0 then 'Social levels differ.'
        else 'Social levels are close or not set.'
      end)
    );
    v_earned := v_earned + v_social;
    v_max := v_max + 5;
    v_label := null;
    select item into v_label
    from unnest(public._roommate_norm_values(l.social)) as item
    where item in (select unnest(public._roommate_norm_values(r.social)))
    limit 1;
    if v_label is not null and v_label in ('quiet', 'balanced', 'social') then
      v_highlights := v_highlights || jsonb_build_array(
        case v_label
          when 'quiet' then 'You both want a quiet home.'
          when 'social' then 'You both want a social home.'
          else 'You both want a balanced home.'
        end
      );
    end if;
  end if;

  if lower(btrim(coalesce(l.wfh, ''))) <> ''
     and lower(btrim(coalesce(r.wfh, ''))) <> '' then
    if lower(btrim(l.wfh)) = lower(btrim(r.wfh)) then
      v_wfh := 4;
    elsif lower(btrim(l.wfh)) = 'hybrid' or lower(btrim(r.wfh)) = 'hybrid' then
      v_wfh := 2;
    else
      v_wfh := 0;
    end if;
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('wfh', 'Work from home', v_wfh, 4, case
        when v_wfh = 4 then 'Work styles match.'
        when v_wfh = 0 then 'Work styles differ.'
        else 'Work styles are close or not set.'
      end)
    );
    v_earned := v_earned + v_wfh;
    v_max := v_max + 4;
    if v_wfh = 4 then
      v_highlights := v_highlights || jsonb_build_array(
        case lower(btrim(l.wfh))
          when 'home' then 'You both work from home.'
          when 'office' then 'You both work from an office.'
          else 'You both work a hybrid week.'
        end
      );
    end if;
  end if;

  if cardinality(public._roommate_norm_values(l.cooking)) > 0
     and cardinality(public._roommate_norm_values(r.cooking)) > 0 then
    v_cooking := public._roommate_scale_any(l.cooking, r.cooking, array['rarely', 'sometimes', 'often'], 4, 2, 0, 2);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('cooking', 'Cooking', v_cooking, 4, case
        when v_cooking = 4 then 'Cooking habits match.'
        when v_cooking = 0 then 'Cooking habits differ.'
        else 'Cooking habits are close or not set.'
      end)
    );
    v_earned := v_earned + v_cooking;
    v_max := v_max + 4;
  end if;

  if cardinality(public._roommate_norm_values(l.guests)) > 0
     and cardinality(public._roommate_norm_values(r.guests)) > 0 then
    v_guests := public._roommate_scale_any(l.guests, r.guests, array['rare', 'sometimes', 'often'], 4, 2, 0, 2);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('guests', 'Guests', v_guests, 4, case
        when v_guests = 4 then 'Guest habits match.'
        when v_guests = 0 then 'Guest habits differ.'
        else 'Guest habits are close or not set.'
      end)
    );
    v_earned := v_earned + v_guests;
    v_max := v_max + 4;
  end if;

  if cardinality(public._roommate_norm_values(l.languages)) > 0
     and cardinality(public._roommate_norm_values(r.languages)) > 0 then
    v_languages := public._roommate_list_points(l.languages, r.languages);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('languages', 'Languages', v_languages, 4, case
        when v_languages = 4 then 'You share a language.'
        else 'No shared language.'
      end)
    );
    v_earned := v_earned + v_languages;
    v_max := v_max + 4;
    for v_label in
      select btrim(left_item)
      from unnest(l.languages) as left_item
      where btrim(left_item) <> ''
        and lower(btrim(left_item)) in (
          select lower(btrim(right_item))
          from unnest(r.languages) as right_item
          where btrim(right_item) <> ''
        )
      limit 2
    loop
      v_highlights := v_highlights || jsonb_build_array('You both speak ' || v_label || '.');
    end loop;
  end if;

  if cardinality(public._roommate_norm_values(l.hobbies)) > 0
     and cardinality(public._roommate_norm_values(r.hobbies)) > 0 then
    v_hobbies := public._roommate_list_points(l.hobbies, r.hobbies);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('hobbies', 'Hobbies', v_hobbies, 4, case
        when v_hobbies = 4 then 'You share a hobby.'
        else 'No shared hobby.'
      end)
    );
    v_earned := v_earned + v_hobbies;
    v_max := v_max + 4;
    for v_label in
      select btrim(left_item)
      from unnest(l.hobbies) as left_item
      where btrim(left_item) <> ''
        and lower(btrim(left_item)) in (
          select lower(btrim(right_item))
          from unnest(r.hobbies) as right_item
          where btrim(right_item) <> ''
        )
      limit 2
    loop
      v_highlights := v_highlights || jsonb_build_array('You both enjoy ' || v_label || '.');
    end loop;
  end if;

  if coalesce(array_length(public._roommate_thought_tokens(l.thoughts), 1), 0) > 0
     and coalesce(array_length(public._roommate_thought_tokens(r.thoughts), 1), 0) > 0 then
    v_thoughts := public._roommate_thought_points(l.thoughts, r.thoughts);
    v_rows := v_rows || jsonb_build_array(
      public._roommate_row('thoughts', 'Flatmate notes', v_thoughts, 5, case
        when v_thoughts = 5 then 'Flatmate notes overlap.'
        when v_thoughts = 3 then 'Flatmate notes share a little.'
        else 'Flatmate notes do not overlap.'
      end)
    );
    v_earned := v_earned + v_thoughts;
    v_max := v_max + 5;
  end if;

  if v_max = 0 then
    v_score := 0;
  else
    v_score := round((v_earned::numeric * 100) / v_max)::integer;
  end if;
  if v_score < 0 then
    v_score := 0;
  elsif v_score > 100 then
    v_score := 100;
  end if;
  return jsonb_build_object('score', v_score, 'rows', v_rows, 'highlights', v_highlights);
end;
$function$;

revoke all on function public._roommate_compatibility_detail(uuid, uuid) from public, anon, authenticated;
grant execute on function public._roommate_compatibility_detail(uuid, uuid) to service_role;
