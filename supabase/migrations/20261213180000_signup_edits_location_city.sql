-- Sign-up edits from Deep's review of the flow diagrams (12 Dec 2026).
--
-- Everyone
--   * "City you live in" and "City you want to live in" are no longer asked.
--     The app reads the phone's location (mandatory) and saves the city with
--     save_my_location_city().
--   * "Send updates on WhatsApp" is asked of every role, optional.
-- Tenant (looking for a home)
--   * One rent question: "Rent up to (₹)". The minimum is no longer asked.
--   * "My rental agreement or owner allows a flatmate" is no longer asked.
-- Flatmate (role page "Looking for a flatmate": looking_for = ['flatmate'])
--   * The flat questions are hidden: I am looking for, preferred areas,
--     amenities, parking, rent, move-in, household, pets, office commute,
--     and the flatmate age range.
--
-- "Flatmate only" means looking_for holds 'flatmate' and no home type.
-- A tenant who has not answered looking_for yet still sees every question,
-- as before.
--
-- Not applied to the hosted project until Deep says yes.

do $$
declare
  flatmate_only constant jsonb := '{"all": [
      {"field": "looking_for", "any_of": ["flatmate"]},
      {"unless": {"field": "looking_for", "any_of": ["entire_home", "private_room", "shared_room", "pg"]}}
    ]}';
  hide_for_flatmate constant jsonb := jsonb_build_object('unless', flatmate_only);
begin
  -- City comes from the location, never a question.
  update public.registration_fields
     set asked_for = '{}', required_for = '{}'
   where field_key in ('current_city', 'search_city');

  -- WhatsApp updates: every role, optional.
  update public.registration_fields
     set asked_for = '{tenant,owner,pg_owner,broker}', required_for = '{}'
   where field_key = 'whatsapp_opt_in';

  -- One rent question.
  update public.registration_fields
     set label = 'Rent up to (₹)'
   where field_key = 'budget_max';
  update public.registration_fields
     set asked_for = '{}', required_for = '{}'
   where field_key = 'budget_min';

  -- The agreement question goes for everyone.
  update public.registration_fields
     set asked_for = '{}', required_for = '{}'
   where field_key = 'agreement_permits_sharing';

  -- Hidden for flatmate-only seekers, kept for home seekers.
  -- (Added to the pasted SQL: skip a row that already carries this hide
  -- rule, so applying the file twice never nests it.)
  update public.registration_fields
     set show_if = case
           when show_if is null then hide_for_flatmate
           else jsonb_build_object('all', jsonb_build_array(show_if, hide_for_flatmate))
         end
   where field_key in (
     'looking_for', 'preferred_localities', 'wanted_amenities', 'parking_pref',
     'budget_max', 'move_in_date', 'move_in_flexibility',
     'household_type', 'pets',
     'office', 'commute_mode', 'commute_max_minutes',
     'mate_age_min', 'mate_age_max'
   )
     and coalesce(show_if::text, '') not like '%' || hide_for_flatmate::text || '%';
end $$;

-- Saves the city read from the phone's location for the signed-in account.
-- Writes the city they live in and, for a tenant, the city they search in
-- when that is still empty. No coordinates are stored. p_role starts that
-- role's registration first, so the tenant row exists.
create or replace function public.save_my_location_city(
  p_city text,
  p_role public.registration_role default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  uid uuid := auth.uid();
  city text := nullif(btrim(p_city), '');
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if city is null or length(city) > 80 then
    raise exception 'A city name is needed' using errcode = '22023';
  end if;
  if p_role is not null then
    perform public.start_role_registration(p_role);
  end if;
  insert into public.account_identity (user_id, current_city)
  values (uid, city)
  on conflict (user_id) do update
    set current_city = excluded.current_city, updated_at = now();
  update public.role_tenant
     set search_city = city
   where user_id = uid
     and coalesce(btrim(search_city), '') = '';
end;
$$;

revoke all on function public.save_my_location_city(text, public.registration_role) from public, anon;
grant execute on function public.save_my_location_city(text, public.registration_role) to authenticated;

-- ---------------------------------------------------------------------
-- Added to the pasted SQL: one mismatch with the live schema.
--
-- shared_room_publish_check() (20261213100000) kept a tenant's room share
-- as a draft until role_tenant.agreement_permits_sharing was true for a
-- rented place. That answer was only ever collected by the sign-up
-- question dropped above, so a tenant who rents could never publish a room
-- share and the app saved it as a draft without saying why. The host flow
-- still makes a roomie confirm "my rental agreement permits me to share
-- this home" before it publishes (host_onboarding.dart), so the server
-- check no longer asks for the dropped answer. Everything else in the
-- check is unchanged: tenant registration and place_is stay required.
-- ---------------------------------------------------------------------
create or replace function public.shared_room_publish_check()
returns jsonb
language plpgsql
stable
set search_path to 'public', 'pg_temp'
as $$
declare
  uid uuid := auth.uid();
  missing text[] := '{}';
  t public.role_tenant;
begin
  select * into t from public.role_tenant where user_id = uid;
  if not exists (
    select 1 from public.account_roles
     where user_id = uid and role = 'tenant' and status = 'active'
  ) then
    missing := missing || 'tenant_registration'::text;
  end if;
  if t.place_is is null then
    missing := missing || 'place_is'::text;
  end if;
  return jsonb_build_object('ok', cardinality(missing) = 0, 'missing', to_jsonb(missing));
end;
$$;
