-- =====================================================================
-- HOMIZI · No suggested answers, and parking in the rules engine
-- Migration: 20261212120000_rules_parking_no_defaults.sql
-- Needs:     20261210100000_trim_unused_signup_questions.sql
--
-- NOT APPLIED. Deep applies this. Additive only.
--
-- 1. default_rule is cleared. Sign-up does not pre-select a chip.
--    An unanswered question stays out of flat_fit / flatmate_fit.
-- 2. Parking (none / bike / car / both) is asked of a tenant and scored
--    by flat_fit only when both sides have answered. The listing value
--    is the wizard:parking feature the editor already stores.
--    Learned weights still multiply the factor. The device does not score.
-- =====================================================================

begin;

alter table public.role_tenant
  add column if not exists parking_pref text;

do $$ begin
  alter table public.role_tenant
    add constraint rt_parking_pref
    check (parking_pref is null or parking_pref in ('none','bike','car','both'));
exception when duplicate_object then null; end $$;

update public.registration_fields
   set default_rule = null
 where default_rule is not null;

insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private, default_rule)
values (
  'parking_pref', 'tenant_search', 20,
  'Parking you need',
  'Leave this blank if it does not matter. It is left out of the score until you pick.',
  'select'::public.registration_input,
  'role_tenant', 'parking_pref',
  jsonb_build_array(
    jsonb_build_object('value','none','label','None'),
    jsonb_build_object('value','bike','label','Bike'),
    jsonb_build_object('value','car','label','Car'),
    jsonb_build_object('value','both','label','Bike and car')
  ),
  '{tenant}'::public.registration_role[],
  '{}'::public.registration_role[],
  null, null, null, true, null
)
on conflict (field_key) do update set
  step_key = excluded.step_key,
  sort_order = excluded.sort_order,
  label = excluded.label,
  help_text = excluded.help_text,
  input_type = excluded.input_type,
  store_table = excluded.store_table,
  store_column = excluded.store_column,
  options = excluded.options,
  asked_for = excluded.asked_for,
  required_for = excluded.required_for,
  show_if = excluded.show_if,
  validation = excluded.validation,
  default_rule = null;

-- flat_fit from 20261210100000, plus the parking factor.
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
  park text;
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

    park := null;
    select nullif(btrim(f.value), '') into park
      from public.property_features f
     where f.property_id = p.id and f.feature_key = 'wizard:parking'
     limit 1;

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
      -- parking: exact kind. Bike or car also matches a home with both.
      -- Left out of the score when either side has not answered.
      jsonb_build_object('key','parking','must', false,
        'mine', t.parking_pref, 'theirs', park,
        'credit', case
          when t.parking_pref is null or park is null then null
          when t.parking_pref = park then 1
          when park = 'both' and t.parking_pref in ('bike','car') then 1
          else 0 end),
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
$function$;

commit;
