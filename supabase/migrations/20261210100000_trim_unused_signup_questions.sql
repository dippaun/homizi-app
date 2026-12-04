-- =====================================================================
-- HOMIZI · Trim sign-up to what the match score uses
-- Migration: 20261210100000_trim_unused_signup_questions.sql
-- Needs:     20261209100000_question_rules_and_learning.sql
--
-- NOT APPLIED. Needs Deep's explicit "yes" for this exact file.
--
-- Why: sign-up asks 173 role-questions; 83 distinct fields are never read
-- by flat_fit (homes) or flatmate_fit (flatmates). Deep (4 Dec 2026):
-- "it asks for unnecessary datas and shows un necessary details".
--
-- What it changes (question rules only; no answer is deleted):
--   1. registration_fields.asked_for / required_for: a question stops being
--      asked for a role when neither flat_fit nor flatmate_fit reads it and
--      it is not needed to sign in, to post a listing, or for the legal
--      consents. get_registration_plan and submit_role_registration both
--      read asked_for, so the plan and the submit check stay in step.
--   2. Food (own habit) is asked of every tenant. flat_fit scores it for
--      homes, but it was only shown when "looking for" had a room/PG/flatmate.
--   3. Commute: the office question no longer depends on Occupation (which
--      is dropped), and the two commute inputs the score uses but never
--      asked (travel mode, longest trip) become plan questions, saved on the
--      person's primary office row.
--   4. Budget: flat_fit (homes) now also uses the minimum. A home cheaper
--      than the minimum scores 0.5 instead of 1. Flatmates already compare
--      both ranges (min and max).
--   5. Dealbreakers: stay retired (asked_for empty, not read by either fit).
--      Must-haves come only from Priorities.
--
-- Kept although not scored (reasons in /workspace/homizi/trim_plan.xlsx):
--   mobile (sign-in + OTP), Terms / Privacy / contact-sharing consents,
--   Name on your profile, profile photo, city you live in (default for the
--   search city), "already have a place" + "that place is" + agreement
--   (shared-room publish check), discoverable as flatmate (who appears in
--   flatmate_fit), host identity check (KYC, consent, selfie) for owner,
--   PG owner and broker.
--
-- Safe to run twice.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- 1. Stop asking unused questions
-- ---------------------------------------------------------------------
-- 1a. Every role.
update public.registration_fields
   set asked_for = '{}', required_for = '{}'
 where field_key in (
   'email',              -- private contact, not scored, not needed to sign in
   'whatsapp_opt_in',
   'first_name',         -- "Name on your profile" is the displayed name
   'surname',
   'show_age');

-- 1b. Tenant: not read by flat_fit / flatmate_fit.
update public.registration_fields
   set asked_for = array_remove(asked_for, 'tenant'::public.registration_role),
       required_for = array_remove(required_for, 'tenant'::public.registration_role)
 where field_key in (
   'max_deposit_months', 'stay_duration', 'occupation_type', 'organisation_name',
   'show_organisation', 'occupants_count', 'vehicle', 'about_me',
   'social_style', 'hobbies', 'cleaning_style',
   'kyc', 'consent_kyc', 'selfie');   -- optional tenant badge; shared-room publish asks KYC itself

-- 1c. Owner, PG owner, broker: none of their role questions is read by
--     flat_fit / flatmate_fit. Listing details (title, rent, city, area,
--     photos) are collected by the listing editor, which the publish guard
--     checks (listing_publish_issue).
update public.registration_fields
   set asked_for = array_remove(asked_for, 'owner'::public.registration_role),
       required_for = array_remove(required_for, 'owner'::public.registration_role)
 where field_key in (
   'date_of_birth', 'gender', 'languages',
   'owner_type', 'relation_to_property', 'owner_company_name', 'owner_company_reg',
   'owner_gst', 'properties_count', 'managed_by', 'preferred_tenant_types',
   'owner_response_time', 'contact_hours', 'owner_bio');

update public.registration_fields
   set asked_for = array_remove(asked_for, 'pg_owner'::public.registration_role),
       required_for = array_remove(required_for, 'pg_owner'::public.registration_role)
 where field_key in (
   'date_of_birth', 'gender', 'languages',
   'operator_type', 'pg_business_name', 'pg_legal_name', 'pg_gst', 'property_holding',
   'pg_count', 'total_beds', 'pg_cities', 'pg_localities', 'pg_for', 'sharing_types',
   'meals_provided', 'meal_type', 'pg_services', 'manager_name', 'manager_mobile',
   'gate_closing_time', 'visitors_policy', 'notice_period_days', 'security_deposit_months',
   'lock_in_months', 'pg_smoking_allowed', 'pg_drinking_allowed', 'preferred_residents',
   'pg_response_time');

update public.registration_fields
   set asked_for = array_remove(asked_for, 'broker'::public.registration_role),
       required_for = array_remove(required_for, 'broker'::public.registration_role)
 where field_key in (
   'date_of_birth', 'gender', 'languages',
   'broker_type', 'agency_name', 'office_address', 'years_experience', 'team_size',
   'broker_gst', 'broker_website', 'broker_cities', 'broker_localities', 'deals_in',
   'commission_model', 'commission_value', 'commission_charged_to',
   'rera_registered', 'rera_number', 'rera_state', 'rera_valid_till');

-- 1d. Dealbreakers and the old flatmate gender switch: stay retired.
update public.registration_fields
   set asked_for = '{}', required_for = '{}'
 where field_key in ('flatmate_gender_pref', 'food_dealbreaker', 'smoking_dealbreaker',
                     'drinking_dealbreaker', 'pets_dealbreaker');

-- ---------------------------------------------------------------------
-- 2. Ask what the score uses but sign-up skipped
-- ---------------------------------------------------------------------
-- 2a. Food (own habit) for every tenant: flat_fit food factor.
update public.registration_fields
   set show_if = null
 where field_key = 'food';

-- 2b. Office for every tenant (it depended on Occupation, now dropped).
update public.registration_fields
   set show_if = null, sort_order = 1,
       help_text = 'Used for your commute time to each home.'
 where field_key = 'office';

-- 2c. The two commute inputs: travel mode and longest trip.
insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private)
values
 ('commute_mode', 'tenant_about', 2, 'How do you usually travel?',
  'Used to estimate your commute time.', 'select', 'account_offices', 'transport_mode',
  '[{"value":"two_wheeler","label":"Two wheeler"},{"value":"car","label":"Car"},
    {"value":"public_transport","label":"Public transport"},{"value":"walk","label":"Walk"}]'::jsonb,
  '{tenant}', '{}', '{"field":"office","not_in":[""]}', null, null, false),
 ('commute_max_minutes', 'tenant_about', 3, 'Longest trip you are happy with',
  'Homes within this time score full for Commute.', 'select', 'account_offices', 'max_commute_minutes',
  '[{"value":"15","label":"15 min"},{"value":"30","label":"30 min"},
    {"value":"45","label":"45 min"},{"value":"60","label":"60 min"}]'::jsonb,
  '{tenant}', '{}', '{"field":"office","not_in":[""]}', null, null, false)
on conflict (field_key) do update set
  step_key = excluded.step_key, sort_order = excluded.sort_order, label = excluded.label,
  help_text = excluded.help_text, input_type = excluded.input_type,
  store_table = excluded.store_table, store_column = excluded.store_column,
  options = excluded.options, asked_for = excluded.asked_for,
  required_for = excluded.required_for, show_if = excluded.show_if;

-- ---------------------------------------------------------------------
-- 3. save_registration_answer: allow the two commute questions to write
--    the primary office row (account_offices). Everything else unchanged.
-- ---------------------------------------------------------------------
create or replace function public.save_registration_answer(p_role registration_role, p_field text, p_value jsonb, p_accepted_default boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid  uuid := auth.uid();
  f    public.registration_fields;
  req  boolean;
  def  jsonb;
  kind text;
  bad  jsonb;
  num  numeric;
begin
  if uid is null then raise exception 'not signed in' using errcode = '42501'; end if;
  select * into f from public.registration_fields where field_key = p_field;
  if not found or not (p_role = any (f.asked_for)) then
    raise exception 'This question is not asked for %', p_role using errcode = '22023';
  end if;
  if not public.registration_condition(f.show_if) then
    raise exception 'This question does not apply to your answers' using errcode = '22023';
  end if;
  if f.store_table not in ('account_identity','role_tenant','role_tenant_lifestyle',
                           'role_tenant_flatmate_wants','role_owner','role_pg_owner','role_broker')
     or f.input_type in ('photo','kyc','consent','place') then
    -- Commute travel mode and longest trip live on the primary office row.
    if not (f.store_table = 'account_offices'
            and f.field_key in ('commute_mode','commute_max_minutes')) then
      raise exception 'Save "%" on its own screen', f.label using errcode = '22023';
    end if;
  end if;

  if p_value = 'null'::jsonb then p_value := null; end if;
  req := p_role = any (f.required_for) and public.registration_condition(f.required_if);
  if p_value is null and req then
    raise exception '"%" is required', f.label using errcode = '22023';
  end if;

  -- answer checks
  if p_value is not null then
    if f.input_type = 'select' and not exists (
         select 1 from jsonb_array_elements(f.options) o where o -> 'value' = p_value) then
      raise exception '"%" is not an option for "%"', p_value #>> '{}', f.label using errcode = '22023';
    end if;
    if f.input_type in ('multi_select','locality_multi','city_multi') then
      if jsonb_typeof(p_value) <> 'array' then
        raise exception '"%" needs a list', f.label using errcode = '22023';
      end if;
      if f.input_type = 'multi_select' then
        select a into bad from jsonb_array_elements(p_value) a
         where not exists (select 1 from jsonb_array_elements(f.options) o where o -> 'value' = a) limit 1;
        if bad is not null then
          raise exception '"%" is not an option for "%"', bad #>> '{}', f.label using errcode = '22023';
        end if;
      end if;
      if (f.validation ->> 'max_items') is not null
         and jsonb_array_length(p_value) > (f.validation ->> 'max_items')::int then
        raise exception 'Pick at most % for "%"', f.validation ->> 'max_items', f.label using errcode = '22023';
      end if;
      if req and jsonb_array_length(p_value) = 0 then
        raise exception '"%" is required', f.label using errcode = '22023';
      end if;
    end if;
    if f.input_type in ('number','money','rating') then
      begin
        num := (p_value #>> '{}')::numeric;
      exception when others then
        raise exception '"%" needs a number', f.label using errcode = '22023';
      end;
      if (f.validation ->> 'min') is not null and num < (f.validation ->> 'min')::numeric
         or (f.validation ->> 'max') is not null and num > (f.validation ->> 'max')::numeric then
        raise exception '"%" must be between % and %', f.label,
          coalesce(f.validation ->> 'min', '…'), coalesce(f.validation ->> 'max', '…') using errcode = '22023';
      end if;
    end if;
    if f.input_type = 'toggle' and jsonb_typeof(p_value) <> 'boolean' then
      raise exception '"%" needs yes or no', f.label using errcode = '22023';
    end if;
  end if;

  -- make sure the row exists, then write the one column
  perform public.start_role_registration(p_role);
  if f.store_table = 'role_tenant_flatmate_wants' then
    insert into public.role_tenant_flatmate_wants (user_id) values (uid) on conflict do nothing;
  end if;
  begin
    if f.store_table = 'account_offices' then
      -- Only the primary office row; skipping keeps the saved value.
      if p_value is not null then
        execute format('update public.account_offices set %I = (select r.%I from jsonb_populate_record(null::public.account_offices, $2) r) where user_id = $1 and is_primary',
                       f.store_column, f.store_column)
          using uid, jsonb_build_object(f.store_column, p_value);
      end if;
    elsif p_value is null then
      execute format('update public.%I set %I = default where user_id = $1', f.store_table, f.store_column)
        using uid;
    else
      execute format('update public.%I set %I = (select r.%I from jsonb_populate_record(null::public.%I, $2) r) where user_id = $1',
                     f.store_table, f.store_column, f.store_column, f.store_table)
        using uid, jsonb_build_object(f.store_column, p_value);
    end if;
  exception
    when check_violation or invalid_text_representation or datetime_field_overflow
      or invalid_datetime_format or numeric_value_out_of_range then
      raise exception 'That answer is not allowed for "%"', f.label using errcode = '22023';
  end;

  def := public.registration_default(p_field);
  kind := case when p_value is null then 'skipped'
               when p_accepted_default then 'default_accepted'
               when def is not null and def -> 'value' is distinct from p_value then 'default_changed'
               else 'answered' end;
  insert into public.registration_events (user_id, role, field_key, kind) values (uid, p_role, p_field, kind);

  return public.get_registration_plan(p_role);
end;
$function$

;

-- ---------------------------------------------------------------------
-- 4. flat_fit (homes): Budget uses the minimum as well as the maximum.
--    Only the budget credit changes; weights, learning and other factors
--    are the live definition.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.flat_fit(p_listing_ids uuid[])
 RETURNS TABLE(listing_id uuid, score integer, band text, estimated boolean, misses_must boolean, factors jsonb)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  t  public.role_tenant;
  l  public.role_tenant_lifestyle;
  ai public.account_identity;
  o  public.account_offices;
  rk text[];
  mu text[];
  p  record;
  bd int;
  r  jsonb;
  fx jsonb;
begin
  if me is null then return; end if;
  select * into t from public.role_tenant where user_id = me;
  if t.user_id is null then return; end if;
  select * into l  from public.role_tenant_lifestyle where user_id = me;
  select * into ai from public.account_identity where user_id = me;
  select * into o  from public.account_offices where user_id = me
    order by is_primary desc, updated_at desc limit 1;
  select coalesce(m.ranked, '{}'), coalesce(m.must_have, '{}') into rk, mu
    from public.match_preferences m where m.user_id = me and m.side = 'tenant';
  rk := coalesce(rk, array['budget','location','commute','move_in','property_type',
                           'furnishing','bhk','food','pets']);
  mu := coalesce(mu, '{}');

  for p in
    select pr.* from public.properties pr
     where pr.id = any(p_listing_ids)
       and (pr.status = 'published' or pr.host_user_id = me)
  loop
    select nullif(regexp_replace(f.value, '\D', '', 'g'), '')::int into bd
      from public.property_features f
     where f.property_id = p.id and f.feature_key = 'bedrooms';

    fx := jsonb_build_array(
      -- budget: rent + maintenance against the tenant's minimum and maximum
      jsonb_build_object('key','budget','must','budget' = any(mu),
        'mine', jsonb_build_array(t.budget_min_inr, t.budget_max_inr),
        'theirs', p.rent_inr + p.maintenance_inr,
        'credit', case when t.budget_max_inr is null then null
                       -- minimum: a home cheaper than the tenant's minimum is only a partial
                       when t.budget_min_inr is not null
                            and p.rent_inr + p.maintenance_inr < t.budget_min_inr then 0.5
                       when p.rent_inr + p.maintenance_inr <= t.budget_max_inr then 1
                       when p.rent_inr + p.maintenance_inr <= t.budget_max_inr * 1.10 then 0.5
                       when p.rent_inr + p.maintenance_inr <= t.budget_max_inr * 1.20 then 0.2
                       else 0 end),
      -- location: preferred area > same city > other city
      jsonb_build_object('key','location','must','location' = any(mu),
        'mine', to_jsonb(t.preferred_localities), 'theirs', p.locality,
        'credit', case when cardinality(t.preferred_localities) = 0 then null
                       when lower(btrim(p.locality)) = any(
                              array(select lower(btrim(x)) from unnest(t.preferred_localities) x)) then 1
                       when lower(btrim(p.city)) = lower(btrim(coalesce(t.search_city, ''))) then 0.4
                       else 0 end),
      -- commute: straight-line estimate from the primary office
      jsonb_build_object('key','commute','must','commute' = any(mu),
        'mine', o.max_commute_minutes,
        'theirs', case when o.latitude is not null and p.approx_latitude is not null then
                    private.commute_minutes(private.km(o.latitude, o.longitude,
                      p.approx_latitude::float8, p.approx_longitude::float8), o.transport_mode) end,
        'credit', case when o.latitude is null or p.approx_latitude is null then null
                       when private.commute_minutes(private.km(o.latitude, o.longitude,
                              p.approx_latitude::float8, p.approx_longitude::float8), o.transport_mode)
                            <= o.max_commute_minutes then 1
                       when private.commute_minutes(private.km(o.latitude, o.longitude,
                              p.approx_latitude::float8, p.approx_longitude::float8), o.transport_mode)
                            <= o.max_commute_minutes + 15 then 0.5
                       else 0 end),
      -- move-in: available on time, with the tenant's flexibility
      jsonb_build_object('key','move_in','must','move_in' = any(mu),
        'mine', t.move_in_date, 'theirs', p.available_from,
        'credit', case when t.move_in_date is null then null
                       when coalesce(p.available_from, current_date) - t.move_in_date
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end then 1
                       when coalesce(p.available_from, current_date) - t.move_in_date
                            <= case t.move_in_flexibility when 'exact_date' then 0
                                 when 'within_15_days' then 15 when 'within_30_days' then 30
                                 when 'flexible' then 60 else 7 end + 15 then 0.5
                       else 0 end),
      -- kind of home
      jsonb_build_object('key','property_type','must','property_type' = any(mu),
        'mine', to_jsonb(t.looking_for), 'theirs', p.property_type,
        'credit', case when cardinality(t.looking_for) = 0 then null
                       when ('entire_home' = any(t.looking_for)
                              and p.property_type::text in ('apartment','independent_house','villa','studio'))
                         or ('private_room' = any(t.looking_for) and p.property_type::text = 'private_room')
                         or ('shared_room'  = any(t.looking_for) and p.property_type::text = 'shared_room')
                         or ('pg'           = any(t.looking_for) and p.property_type::text = 'pg')
                         or ('flatmate'     = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room')) then 1
                       else 0 end),
      -- BHK: whole homes only
      jsonb_build_object('key','bhk','must','bhk' = any(mu),
        'mine', to_jsonb(t.bhk_preference), 'theirs', case when p.property_type::text = 'studio' then 0 else bd end,
        'credit', case when cardinality(t.bhk_preference) = 0
                         or p.property_type::text not in ('apartment','independent_house','villa','studio')
                         or (bd is null and p.property_type::text <> 'studio') then null
                       when (case when p.property_type::text = 'studio' then 0 else least(bd, 4) end)
                            = any(array(select case x when '1rk' then 0 when '1bhk' then 1 when '2bhk' then 2
                                                      when '3bhk' then 3 else 4 end
                                          from unnest(t.bhk_preference) x)) then 1
                       when exists (select 1 from unnest(t.bhk_preference) x
                                     where abs((case x when '1rk' then 0 when '1bhk' then 1 when '2bhk' then 2
                                                       when '3bhk' then 3 else 4 end)
                                               - (case when p.property_type::text = 'studio' then 0 else least(bd, 4) end)) = 1)
                         then 0.5
                       else 0 end),
      -- furnishing: exact = full, one step away = half
      jsonb_build_object('key','furnishing','must','furnishing' = any(mu),
        'mine', to_jsonb(t.furnishing_preference), 'theirs', p.furnishing,
        'credit', case when cardinality(t.furnishing_preference) = 0 then null
                       when p.furnishing::text = any(t.furnishing_preference) then 1
                       when p.furnishing::text = 'semi_furnished'
                         or 'semi_furnished' = any(t.furnishing_preference) then 0.5
                       else 0 end),
      -- food: only a non-veg eater needs "non-veg allowed"
      jsonb_build_object('key','food','must','food' = any(mu),
        'mine', l.food, 'theirs', p.non_veg_allowed,
        'credit', case when l.food is null or l.food = 'undisclosed' then null
                       when l.food = 'non_veg' then case when coalesce(p.non_veg_allowed, false) then 1 else 0 end
                       else 1 end),
      -- pets: only a pet owner needs "pets allowed"
      jsonb_build_object('key','pets','must','pets' = any(mu),
        'mine', t.pets, 'theirs', p.pets_allowed,
        'credit', case when t.pets is null then null
                       when t.pets in ('dog','cat','other') then case when coalesce(p.pets_allowed, false) then 1 else 0 end
                       else 1 end),
      -- household: the listing's own rule; always a must
      jsonb_build_object('key','household','must', true,
        'mine', t.household_type, 'theirs', to_jsonb(p.preferred_tenants),
        'credit', case when cardinality(p.preferred_tenants) = 0 or 'any' = any(p.preferred_tenants) then null
                       when t.household_type is null then null
                       when ('family' = any(p.preferred_tenants) and t.household_type in ('couple','family'))
                         or ('bachelors' = any(p.preferred_tenants) and t.household_type in ('single','friends_group'))
                         or ('female' = any(p.preferred_tenants) and ai.gender = 'woman'
                              and t.household_type in ('single','friends_group')) then 1
                       else 0 end),
      -- amenities: share of wanted amenities the home has
      jsonb_build_object('key','amenities','must','amenities' = any(mu),
        'mine', to_jsonb(t.wanted_amenities),
        'credit', case when cardinality(t.wanted_amenities) = 0 then null
                       else (select count(*) from public.property_features f
                              where f.property_id = p.id
                                and f.feature_key = any(array(select 'amenity:' || lower(btrim(x))
                                                                from unnest(t.wanted_amenities) x)))::numeric
                            / cardinality(t.wanted_amenities) end),
      -- verified: only scored when the tenant ranked it
      jsonb_build_object('key','verified','must','verified' = any(mu),
        'theirs', p.listing_verified,
        'credit', case when not ('verified' = any(rk)) then null
                       when coalesce(p.listing_verified, false) then 1 else 0 end)
    );

    -- add weights from the tenant's own ranking
    fx := (select jsonb_agg(e || jsonb_build_object('weight', private.fit_weight(rk, e->>'key') * private.learned_multiplier(me, 'tenant', e->>'key'),
                                                       'learned', private.learned_multiplier(me, 'tenant', e->>'key')))
             from jsonb_array_elements(fx) e);
    r := private.fit_result(fx, o.id is not null and o.place_id is null);

    listing_id  := p.id;
    score       := (r->>'score')::int;
    band        := r->>'band';
    estimated   := (r->>'estimated')::boolean;
    misses_must := (r->>'misses_must')::boolean;
    factors     := r->'factors';
    return next;
  end loop;
end;
$function$
;

commit;
