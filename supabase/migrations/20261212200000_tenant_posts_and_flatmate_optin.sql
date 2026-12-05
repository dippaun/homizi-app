-- Tenant "looking for a place" posts, and the flatmate opt-in question.
--
-- Approved by Deep:
--   "Yes, make the database change for tenant posts"
--   "Yes, add the flatmate opt-in question for tenants"
--
-- 1. A tenant could not create their post. listing_requirements only lets a
--    client write a few columns, and the app's form fills many more. Two
--    SECURITY DEFINER functions, scoped to auth.uid(), now create, update
--    and delete a tenant's own post. Publishing still goes through the
--    existing publish_requirement(). Nothing is defaulted: every answer the
--    form asks must arrive in the payload, and the server rejects a post
--    that is missing one.
-- 2. "Let other seekers find me as a flatmate" (discoverable_as_flatmate)
--    was asked only when a tenant picked "A flatmate". It is now asked of
--    whole-home tenants too. It has no default; the tenant answers it.

begin;

-- ── 1. Own post: create, update, delete ─────────────────────────────

create or replace function public.save_my_requirement(p_id uuid, p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  uid     uuid := auth.uid();
  k       text;
  o       public.listing_requirements;
  m       public.listing_requirements;
  v_id    uuid;
  v_city  text;
  v_saved text;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if not exists (
    select 1 from public.account_roles
     where user_id = uid and role = 'tenant'
  ) then
    return jsonb_build_object('ok', false, 'error', 'not_tenant');
  end if;
  if p_row is null or jsonb_typeof(p_row) <> 'object' then
    return jsonb_build_object('ok', false, 'error', 'incomplete');
  end if;

  -- Every answer must be sent. Nothing is filled in on the server.
  foreach k in array array[
    'city', 'localities', 'budget_min_inr', 'budget_max_inr',
    'occupancy', 'lease_months', 'cleanliness', 'discoverable'
  ] loop
    if not (p_row ? k) or jsonb_typeof(p_row -> k) = 'null' then
      return jsonb_build_object('ok', false, 'error', 'missing_answer', 'field', k);
    end if;
  end loop;

  begin
    v_city := btrim(p_row ->> 'city');
    if v_city = ''
       or jsonb_typeof(p_row -> 'localities') <> 'array'
       or jsonb_array_length(p_row -> 'localities') < 1 then
      return jsonb_build_object('ok', false, 'error', 'incomplete');
    end if;

    -- Same city only: a post is for the city the tenant searches in.
    select nullif(btrim(search_city), '') into v_saved
      from public.role_tenant where user_id = uid;
    if v_saved is not null
       and lower(split_part(v_city, ',', 1)) <> lower(split_part(v_saved, ',', 1)) then
      return jsonb_build_object('ok', false, 'error', 'other_city');
    end if;

    -- Which post: the one named, else the tenant's existing one.
    if p_id is not null then
      select * into o from public.listing_requirements where id = p_id;
      if found and o.user_id <> uid then
        return jsonb_build_object('ok', false, 'error', 'not_owner');
      end if;
    end if;
    if o.id is null then
      select * into o from public.listing_requirements
       where user_id = uid order by updated_at desc limit 1;
    end if;

    if o.id is null then
      insert into public.listing_requirements (
        id, user_id, city, localities, budget_min_inr, budget_max_inr,
        occupancy, lease_months, cleanliness
      ) values (
        coalesce(p_id, gen_random_uuid()), uid, v_city,
        array(select jsonb_array_elements_text(p_row -> 'localities')),
        (p_row ->> 'budget_min_inr')::integer,
        (p_row ->> 'budget_max_inr')::integer,
        (p_row ->> 'occupancy')::smallint,
        (p_row ->> 'lease_months')::smallint,
        (p_row ->> 'cleanliness')::smallint
      ) returning * into o;
    end if;
    v_id := o.id;

    -- Keys that are not sent keep their saved value. Ownership and status
    -- cannot be written from the payload.
    m := jsonb_populate_record(o, p_row - 'id' - 'user_id' - 'status'
                                    - 'created_at' - 'updated_at' - 'expires_at');
    update public.listing_requirements set
      city = v_city,
      localities = m.localities,
      budget_min_inr = m.budget_min_inr,
      budget_max_inr = m.budget_max_inr,
      move_in_date = m.move_in_date,
      occupancy = m.occupancy,
      property_types = m.property_types,
      furnishing = m.furnishing,
      lifestyle = m.lifestyle,
      seeker_kind = m.seeker_kind,
      lease_months = m.lease_months,
      room_type = m.room_type,
      parking_need = m.parking_need,
      preferred_floor = m.preferred_floor,
      lift_needed = m.lift_needed,
      pets = m.pets,
      food_habit = m.food_habit,
      smoking = m.smoking,
      drinking = m.drinking,
      gender_preference = m.gender_preference,
      occupancy_preference = m.occupancy_preference,
      profession = m.profession,
      work_location = m.work_location,
      commute = m.commute,
      guests_policy = m.guests_policy,
      amenities = m.amenities,
      about_me = m.about_me,
      discoverable = m.discoverable,
      sleep_schedule = m.sleep_schedule,
      cleanliness = m.cleanliness,
      social_style = m.social_style,
      work_from_home = m.work_from_home,
      cooking = m.cooking,
      languages = m.languages,
      hobbies = m.hobbies,
      flatmate_note = m.flatmate_note,
      wizard_step = m.wizard_step
     where id = v_id and user_id = uid;
  exception
    when others then
      return jsonb_build_object('ok', false, 'error', 'invalid', 'detail', sqlerrm);
  end;

  return jsonb_build_object('ok', true, 'requirement_id', v_id);
end;
$$;

create or replace function public.delete_my_requirement(p_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  uid uuid := auth.uid();
  n   integer;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_id is not null
     and exists (select 1 from public.listing_requirements
                  where id = p_id and user_id <> uid) then
    return jsonb_build_object('ok', false, 'error', 'not_owner');
  end if;
  delete from public.listing_requirements
   where user_id = uid and (p_id is null or id = p_id);
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'deleted', n);
end;
$$;

revoke all on function public.save_my_requirement(uuid, jsonb) from public, anon;
revoke all on function public.delete_my_requirement(uuid) from public, anon;
grant execute on function public.save_my_requirement(uuid, jsonb) to authenticated;
grant execute on function public.delete_my_requirement(uuid) to authenticated;

-- ── 2. Flatmate opt-in for whole-home tenants ───────────────────────

update public.registration_fields
   set show_if = '{"field":"looking_for","any_of":["entire_home","flatmate"]}'::jsonb
 where field_key = 'discoverable_as_flatmate'
   and step_key = 'tenant_flatmate';

commit;
