-- ONE office/college place per person (HOM-93 plan, DRAFT, not applied).
--
-- Single source: public.account_offices, the row with is_primary = true. It
-- already holds the place, coordinates, travel mode and longest trip, and the
-- rules engine (registration_fields 'office', commute_mode, commute_max_minutes),
-- flat_fit_as, get_my_account and member_profile already read it. This adds the
-- one missing piece, the company or college NAME, and one writer.
--
-- Additive only: nothing is dropped. role_tenant.organisation_name and
-- profiles.company_name stay as read-only mirrors kept in step by triggers, so
-- every old screen and view keeps working until the Dart release ships. The
-- scoring functions (flat_fit, flatmate_fit, seeker_fit_for_host) are NOT touched.
-- Rollback: supabase/rollback/20261215120000_one_office_source_down.sql


-- 1. The company or college name lives on the office row.
alter table public.account_offices
  add column if not exists organisation_name text;
alter table public.account_offices
  drop constraint if exists ao_org;
alter table public.account_offices
  add constraint ao_org check (organisation_name is null
    or (char_length(btrim(organisation_name)) between 2 and 120));

-- 2. Backfill from the duplicates. Nothing is invented: only a name somebody
--    typed, copied onto that person's existing primary office. The newest
--    non-empty value wins (role_tenant.updated_at vs profiles.updated_at).
--    Every person whose two copies disagree is listed in
--    private.office_backfill_conflicts (today: 0 of 23).
create table if not exists private.office_backfill_conflicts (
  user_id uuid primary key,
  role_tenant_value text,
  role_tenant_updated_at timestamptz,
  profiles_value text,
  profiles_updated_at timestamptz,
  chosen text,
  logged_at timestamptz not null default now()
);

with cand as (
  select o.user_id,
         nullif(btrim(rt.organisation_name), '') as rt_val, rt.updated_at as rt_at,
         nullif(btrim(p.company_name), '')       as pf_val, p.updated_at  as pf_at
    from public.account_offices o
    left join public.role_tenant rt on rt.user_id = o.user_id
    left join public.profiles p     on p.user_id  = o.user_id
   where o.is_primary and o.organisation_name is null
), pick as (
  select c.*,
         case when rt_val is null then pf_val
              when pf_val is null then rt_val
              when pf_at > rt_at then pf_val
              else rt_val end as chosen
    from cand c
   where rt_val is not null or pf_val is not null
), logged as (
  insert into private.office_backfill_conflicts
    (user_id, role_tenant_value, role_tenant_updated_at, profiles_value, profiles_updated_at, chosen)
  select user_id, rt_val, rt_at, pf_val, pf_at, chosen
    from pick
   where rt_val is not null and pf_val is not null
     and lower(rt_val) <> lower(pf_val)
  on conflict (user_id) do nothing
)
update public.account_offices o
   set organisation_name = left(pick.chosen, 120)
  from pick
 where o.user_id = pick.user_id and o.is_primary
   and char_length(pick.chosen) >= 2;

-- 3. The engine's own question "Company or college" now points at the one place.
--    asked_for is NOT changed, so sign-up asks exactly what it asked before.
update public.registration_fields
   set store_table = 'account_offices', store_column = 'organisation_name'
 where field_key = 'organisation_name';

-- 4. The single writer. NULL means "leave as it is"; '' on the name clears it.
--    A new place drops the old coordinates and place id unless new ones come
--    with it, so a commute is never measured to a place the person left.
create or replace function public.save_my_office(
  p_area text default null,
  p_place_id text default null,
  p_latitude double precision default null,
  p_longitude double precision default null,
  p_organisation_name text default null,
  p_transport_mode text default null,
  p_max_commute_minutes integer default null,
  p_show_on_profile boolean default null
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
declare
  uid uuid := auth.uid();
  o public.account_offices;
  v_area text := nullif(left(btrim(coalesce(p_area, '')), 120), '');
  v_org text;
  v_label text;
  v_moved boolean;
begin
  if uid is null then raise exception 'not signed in' using errcode = '42501'; end if;
  if p_area is not null and (v_area is null or char_length(v_area) < 2) then
    raise exception 'The place needs at least 2 letters' using errcode = '22023';
  end if;
  if p_organisation_name is not null then
    v_org := nullif(left(btrim(p_organisation_name), 120), '');
    if v_org is not null and char_length(v_org) < 2 then
      raise exception 'The company or college name needs at least 2 letters' using errcode = '22023';
    end if;
  end if;
  if (p_latitude is null) <> (p_longitude is null) then
    raise exception 'Send both latitude and longitude, or neither' using errcode = '22023';
  end if;
  if p_latitude is not null and (p_latitude not between -90 and 90 or p_longitude not between -180 and 180) then
    raise exception 'That location is not valid' using errcode = '22023';
  end if;
  if p_transport_mode is not null and p_transport_mode not in ('car','two_wheeler','public_transport','walk') then
    raise exception 'Unknown way of travelling' using errcode = '22023';
  end if;
  if p_max_commute_minutes is not null and p_max_commute_minutes not in (15, 30, 45, 60) then
    raise exception 'Longest trip must be 15, 30, 45 or 60 minutes' using errcode = '22023';
  end if;

  select * into o from public.account_offices where user_id = uid and is_primary for update;

  if not found then
    if v_area is null then
      raise exception 'Add your office or college place first' using errcode = '22023';
    end if;
    v_label := case when v_area ~* '(universit|college|school|institute)'
                      or coalesce(v_org, '') ~* '(universit|college|school|institute)'
                    then 'College' else 'Office' end;
    -- transport_mode and max_commute_minutes are NOT NULL today, so a first row
    -- takes the column defaults when the person has not answered them yet.
    -- See the plan: this is the one place a default still exists.
    insert into public.account_offices
      (user_id, label, area, place_id, latitude, longitude, organisation_name,
       transport_mode, max_commute_minutes, is_primary, show_on_profile)
    values
      (uid, v_label, v_area, nullif(btrim(p_place_id), ''), p_latitude, p_longitude, v_org,
       coalesce(p_transport_mode, 'two_wheeler'), coalesce(p_max_commute_minutes, 30), true,
       coalesce(p_show_on_profile, true))
    returning * into o;
  else
    v_moved := v_area is not null and lower(v_area) <> lower(btrim(o.area));
    v_label := case when coalesce(v_area, o.area) ~* '(universit|college|school|institute)'
                      or coalesce(case when p_organisation_name is null then o.organisation_name else v_org end, '')
                         ~* '(universit|college|school|institute)'
                    then 'College' else 'Office' end;
    update public.account_offices set
      area      = coalesce(v_area, area),
      label     = v_label,
      place_id  = case when p_latitude is not null then nullif(btrim(p_place_id), '')
                       when v_moved then null else place_id end,
      latitude  = case when p_latitude is not null then p_latitude
                       when v_moved then null else latitude end,
      longitude = case when p_latitude is not null then p_longitude
                       when v_moved then null else longitude end,
      organisation_name   = case when p_organisation_name is null then organisation_name else v_org end,
      transport_mode      = coalesce(p_transport_mode, transport_mode),
      max_commute_minutes = coalesce(p_max_commute_minutes, max_commute_minutes),
      show_on_profile     = coalesce(p_show_on_profile, show_on_profile)
     where id = o.id
    returning * into o;
  end if;

  -- Travel mode and longest trip both answered: the one-time "ask again"
  -- prompt (section 7) is done for good.
  if p_transport_mode is not null and p_max_commute_minutes is not null then
    update public.member_app_state set value = 'done'
     where user_id = uid and key = 'homizi.commute_reask' and value <> 'done';
  end if;

  return jsonb_build_object(
    'id', o.id, 'area', o.area, 'organisation_name', o.organisation_name, 'label', o.label,
    'latitude', o.latitude, 'longitude', o.longitude, 'place_id', o.place_id,
    'transport_mode', o.transport_mode, 'max_commute_minutes', o.max_commute_minutes,
    'has_coordinates', o.latitude is not null);
end;
$$;
revoke all on function public.save_my_office(text, text, double precision, double precision, text, text, integer, boolean) from public, anon;
grant execute on function public.save_my_office(text, text, double precision, double precision, text, text, integer, boolean) to authenticated;

-- 5. Sign-up and profile edits go through the single writer.
CREATE OR REPLACE FUNCTION public.save_linked_registration_answer(p_role registration_role, p_field text, p_value jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  uid uuid := auth.uid();
  f public.registration_fields;
  v_text text;
  v_bool boolean;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  select * into f from public.registration_fields where field_key = p_field;
  if not found or not (p_role = any (f.asked_for)) then
    raise exception 'This question is not asked for %', p_role using errcode = '22023';
  end if;
  if not public.registration_condition(f.show_if) then
    raise exception 'This question does not apply to your answers' using errcode = '22023';
  end if;
  perform public.start_role_registration(p_role);
  v_text := nullif(btrim(p_value #>> '{}'), '');
  if p_value = 'null'::jsonb then
    v_text := null;
  end if;

  if f.store_table = 'account_consents' then
    v_bool := p_value = 'true'::jsonb;
    if v_bool then
      insert into public.account_consents (user_id, consent, policy_version)
      values (uid, f.store_column::public.consent_kind, '2026-10-17-dpdp')
      on conflict (user_id, consent, policy_version) do update
        set withdrawn_at = null;
    end if;
  elsif f.store_table = 'account_offices' then
    -- One writer for the office or college: public.save_my_office. The answer
    -- is the place as text, or an object from the place picker with
    -- place_id, latitude and longitude. A new place never keeps old coordinates.
    if f.store_column = 'organisation_name' then
      if p_value = 'null'::jsonb or v_text is null then
        perform public.save_my_office(p_organisation_name => '');
      else
        perform public.save_my_office(p_organisation_name => v_text);
      end if;
    else
      if jsonb_typeof(p_value) = 'object' then
        v_text := nullif(btrim(p_value ->> 'area'), '');
      end if;
      if v_text is null or char_length(v_text) < 2 then
        raise exception '"%" is required', f.label using errcode = '22023';
      end if;
      if jsonb_typeof(p_value) = 'object' then
        perform public.save_my_office(
          p_area      => v_text,
          p_place_id  => nullif(btrim(p_value ->> 'place_id'), ''),
          p_latitude  => (p_value ->> 'latitude')::double precision,
          p_longitude => (p_value ->> 'longitude')::double precision);
      else
        perform public.save_my_office(p_area => v_text);
      end if;
    end if;
  elsif f.store_table = 'account_contacts' and f.store_column = 'mobile' then
    v_text := regexp_replace(coalesce(v_text, ''), '\D', '', 'g');
    if length(v_text) = 10 then
      v_text := '91' || v_text;
    end if;
    if v_text !~ '^91[6-9][0-9]{9}$' then
      raise exception '"%" needs an Indian mobile', f.label using errcode = '22023';
    end if;
    update public.account_contacts
       set mobile = '+' || v_text, updated_at = now()
     where user_id = uid;
  elsif f.store_table = 'identity_checks' and f.input_type = 'kyc' then
    if v_text is null or v_text not in ('pending', 'verified') then
      v_text := 'pending';
    end if;
    update public.identity_checks
       set status = v_text::public.kyc_status
     where user_id = uid;
  elsif f.input_type = 'photo' then
    if v_text is null or char_length(v_text) < 2 then
      raise exception '"%" is required', f.label using errcode = '22023';
    end if;
    execute format(
      'update public.%I set %I = $1 where user_id = $2',
      f.store_table, f.store_column
    ) using v_text, uid;
  else
    if v_text is null and f.input_type <> 'toggle' then
      raise exception '"%" is required', f.label using errcode = '22023';
    end if;
    if f.input_type = 'toggle' then
      execute format(
        'update public.%I set %I = $1 where user_id = $2',
        f.store_table, f.store_column
      ) using coalesce(p_value = 'true'::jsonb, false), uid;
    else
      execute format(
        'update public.%I set %I = $1 where user_id = $2',
        f.store_table, f.store_column
      ) using v_text, uid;
    end if;
  end if;

  insert into public.registration_events (user_id, role, field_key, kind)
  values (uid, p_role, p_field, 'answered');
  return public.get_registration_plan(p_role);
end;
$function$;

-- 6. Old writers keep working during the rollout. Both directions only act when
--    the value really differs, so they settle after one hop.
create or replace function private.office_org_to_legacy() returns trigger
language plpgsql security definer set search_path to 'public', 'pg_temp' as $$
begin
  if new.is_primary and new.organisation_name is distinct from old.organisation_name then
    update public.role_tenant set organisation_name = new.organisation_name
     where user_id = new.user_id and organisation_name is distinct from new.organisation_name;
    update public.profiles set company_name = new.organisation_name
     where user_id = new.user_id and company_name is distinct from new.organisation_name
       and exists (select 1 from public.role_tenant r where r.user_id = new.user_id);
  end if;
  return new;
end $$;

create or replace function private.legacy_org_to_office() returns trigger
language plpgsql security definer set search_path to 'public', 'pg_temp' as $$
declare v_new text; v_uid uuid;
begin
  if tg_table_name = 'role_tenant' then
    v_new := nullif(btrim(new.organisation_name), ''); v_uid := new.user_id;
  else
    v_new := nullif(btrim(new.company_name), ''); v_uid := new.user_id;
    -- profiles.company_name of an owner, PG owner or broker is a business name.
    if not exists (select 1 from public.role_tenant r where r.user_id = v_uid) then
      return new;
    end if;
  end if;
  if v_new is not null and char_length(v_new) >= 2 then
    update public.account_offices set organisation_name = left(v_new, 120)
     where user_id = v_uid and is_primary and organisation_name is distinct from left(v_new, 120);
  end if;
  return new;
end $$;

drop trigger if exists account_offices_org_to_legacy on public.account_offices;
create trigger account_offices_org_to_legacy
  after update of organisation_name on public.account_offices
  for each row execute function private.office_org_to_legacy();

drop trigger if exists role_tenant_org_to_office on public.role_tenant;
create trigger role_tenant_org_to_office
  after insert or update of organisation_name on public.role_tenant
  for each row execute function private.legacy_org_to_office();

drop trigger if exists profiles_company_to_office on public.profiles;
create trigger profiles_company_to_office
  after insert or update of company_name on public.profiles
  for each row execute function private.legacy_org_to_office();


-- 7. Ask once more. 11 primary offices still hold the column defaults
--    (two_wheeler + 30 min), so the data cannot show whether the person chose
--    them. Deep (15 Dec 2026): ask those people their travel mode and longest
--    trip once. The flag lives in the existing per-person table
--    member_app_state (key homizi.commute_reask): 'pending' makes the app show
--    a one-time prompt; save_my_office sets 'done' once both answers arrive,
--    and the app never asks again. No new column, nothing nullable, no value
--    invented, scoring unchanged.
insert into public.member_app_state (user_id, key, value)
select o.user_id, 'homizi.commute_reask', 'pending'
  from public.account_offices o
 where o.is_primary
   and o.transport_mode = 'two_wheeler'
   and o.max_commute_minutes = 30
on conflict (user_id, key) do nothing;
