-- =====================================================================
-- HOMIZI · Question rules, smart defaults, step tracking, learned weights
-- Migration: 20261209100000_question_rules_and_learning.sql
-- Needs:     20261128165931_central_registration.sql (on staging)
--            20261208100000_matching_single_source.sql (not yet applied)
--
-- What it fixes
--   1. The server already knows which question to ask which role
--      (registration_steps / registration_fields / get_registration_plan),
--      but the app's sign-up screens are hard-coded and use the plan only
--      to look for gaps. This adds one write path (save_registration_answer)
--      so the app can render every step from the plan.
--   2. No defaults. Fields can now carry a default_rule. Example: "Flatmate
--      gender" starts on the person's own gender ("Women only" for a woman)
--      until they pick something, and "City you want to live in" starts on
--      the city they live in.
--   3. Gender was hidden: it sat in the first step but depended on
--      "looking for", which is asked later, so it was never shown. It is
--      now always shown and required for tenants ("Prefer not to say" is
--      allowed).
--   4. A tenant who already has a place to share was asked BHK, furnishing
--      and deposit for a home they are not searching for. Those now skip.
--   5. Flatmate wishes move to role_tenant_flatmate_wants (one step, "Your
--      ideal flatmate"); the five old dealbreaker switches are retired.
--   6. Every answer is logged (registration_events), so staff can see
--      where people stop (registration_funnel).
--   7. Learning: each like or pass stores the match breakdown at that
--      moment (match_signals). From 10 signals (at least 3 likes and 3
--      passes) each factor's weight moves between 0.6x and 1.4x, toward
--      what the person actually likes. Must-haves are never changed. The
--      person can reset it.
-- Safe to run twice. Nothing is deleted.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- 1. Catalog columns
-- ---------------------------------------------------------------------
alter table public.registration_fields add column if not exists default_rule text;
alter table public.registration_fields drop constraint if exists rf_default_rule;
alter table public.registration_fields add constraint rf_default_rule check (
  default_rule is null or default_rule in (
    'gender_from_profile',   -- woman -> 'women', man -> 'men'; else no default
    'city_from_profile',     -- account_identity.current_city
    'cities_from_profile',   -- [current_city]
    'yes', 'no'));

alter table public.registration_fields drop constraint if exists rf_table;
alter table public.registration_fields add constraint rf_table check (store_table in (
  'account_identity','account_contacts','account_consents','identity_checks','account_offices',
  'role_tenant','role_tenant_lifestyle','role_tenant_flatmate_wants',
  'role_owner','role_pg_owner','role_broker'));

-- ---------------------------------------------------------------------
-- 2. Catalog changes
-- ---------------------------------------------------------------------
create or replace function pg_temp.o(variadic v text[]) returns jsonb language sql as $$
  -- pairs: value, label, value, label ...
  select jsonb_agg(jsonb_build_object('value', v[i], 'label', v[i + 1]) order by i)
    from generate_subscripts(v, 1) i where i % 2 = 1 $$;

-- 2a. Gender: always shown, required for tenants, human labels.
update public.registration_fields
   set show_if = null, required_if = null, required_for = '{tenant}',
       help_text = 'Used for PGs and flatmate matches. Never used to rank homes.',
       options = pg_temp.o('woman','Woman','man','Man','non_binary','Non-binary','undisclosed','Prefer not to say')
 where field_key = 'gender';

update public.registration_fields
   set options = pg_temp.o('veg','Veg','eggetarian','Eggetarian','non_veg','Non-veg','vegan','Vegan','undisclosed','Prefer not to say')
 where field_key = 'food';
update public.registration_fields
   set options = pg_temp.o('1rk','1 RK','1bhk','1 BHK','2bhk','2 BHK','3bhk','3 BHK','4bhk_plus','4+ BHK')
 where field_key = 'bhk_preference';
update public.registration_fields
   set options = pg_temp.o('entire_home','A whole home','private_room','A private room','shared_room','A shared room',
                           'pg','A PG','flatmate','A flatmate')
 where field_key = 'looking_for';

-- 2b. Defaults
update public.registration_fields set default_rule = 'city_from_profile'   where field_key = 'search_city';
update public.registration_fields set default_rule = 'cities_from_profile' where field_key in ('broker_cities','pg_cities');
update public.registration_fields set default_rule = 'yes'                 where field_key = 'discoverable_as_flatmate';

-- 2c. "Already have a place" moves up, right after "looking for", so the
--     home-search questions can skip for people who are not searching.
update public.registration_fields set step_key = 'tenant_search', sort_order = 2 where field_key = 'has_place_to_share';
update public.registration_fields set step_key = 'tenant_search', sort_order = 3 where field_key = 'place_is';
update public.registration_fields set step_key = 'tenant_search', sort_order = 4 where field_key = 'agreement_permits_sharing';
update public.registration_fields set sort_order = 5 where field_key = 'search_city';
update public.registration_fields set sort_order = 6 where field_key = 'preferred_localities';
update public.registration_fields set sort_order = 7,
       show_if = '{"all":[{"field":"looking_for","any_of":["entire_home"]},{"unless":{"field":"has_place_to_share","equals":true}}]}'
 where field_key = 'bhk_preference';
update public.registration_fields set sort_order = 8,
       show_if = '{"all":[{"field":"looking_for","any_of":["entire_home","private_room"]},{"unless":{"field":"has_place_to_share","equals":true}}]}'
 where field_key = 'furnishing_preference';
update public.registration_fields
   set show_if = '{"all":[{"field":"looking_for","any_of":["entire_home","private_room","shared_room"]},{"unless":{"field":"has_place_to_share","equals":true}}]}'
 where field_key = 'max_deposit_months';

-- 2d. Retire the old flatmate switches (columns stay for history).
update public.registration_fields set asked_for = '{}', required_for = '{}'
 where field_key in ('flatmate_gender_pref','food_dealbreaker','smoking_dealbreaker',
                     'drinking_dealbreaker','pets_dealbreaker');

-- 2e. New: amenities and cleaning style (columns from 20261208).
insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private)
values
 ('wanted_amenities','tenant_search',9,'Must-have amenities','Pick up to 8','multi_select','role_tenant','wanted_amenities',
   pg_temp.o('lift','Lift','parking','Parking','power_backup','Power backup','wifi','Wi-Fi','ac','AC',
             'washing_machine','Washing machine','gym','Gym','security','Security','gas_pipeline','Piped gas','balcony','Balcony'),
   '{tenant}','{}','{"unless":{"field":"has_place_to_share","equals":true}}',null,'{"max_items":8}',true),
 ('cleaning_style','tenant_lifestyle',15,'Who cleans the home?',null,'select','role_tenant_lifestyle','cleaning_style',
   pg_temp.o('myself','I clean my own space','shared','We share the cleaning','house_help','House help'),
   '{tenant}','{}','{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,true)
on conflict (field_key) do update set
  step_key = excluded.step_key, sort_order = excluded.sort_order, label = excluded.label,
  help_text = excluded.help_text, input_type = excluded.input_type, store_table = excluded.store_table,
  store_column = excluded.store_column, options = excluded.options, asked_for = excluded.asked_for,
  required_for = excluded.required_for, show_if = excluded.show_if, validation = excluded.validation;

-- 2f. New step: "Your ideal flatmate"
insert into public.registration_steps (step_key, sort_order, title, subtitle, asked_for, is_shared)
values ('tenant_flatmate_wants', 135, 'Your ideal flatmate',
        'We filled in what we could from your profile. Change anything.', '{tenant}', false)
on conflict (step_key) do update set sort_order = excluded.sort_order, title = excluded.title,
  subtitle = excluded.subtitle, asked_for = excluded.asked_for;

insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private, default_rule)
select k, 'tenant_flatmate_wants', s, lbl, hlp, inp::public.registration_input,
       'role_tenant_flatmate_wants', col, opt, '{tenant}', '{}',
       '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}'::jsonb,
       null, val, true, dr
  from (values
   ('mate_gender', 1, 'Flatmate gender', 'Starts on your own gender. Pick "Anyone" if it does not matter.', 'select', 'gender',
      pg_temp.o('women','Women only','men','Men only','same','Same as me','any','Anyone'), null::jsonb, 'gender_from_profile'),
   ('mate_age_min', 2, 'Youngest age', null, 'number', 'age_min', null, '{"min":18,"max":80}'::jsonb, null),
   ('mate_age_max', 3, 'Oldest age',   null, 'number', 'age_max', null, '{"min":18,"max":80}'::jsonb, null),
   ('mate_food', 4, 'Their food habits', null, 'select', 'food',
      pg_temp.o('any','No preference','veg_only','Veg only','eggetarian_ok','Veg or eggetarian'), null, null),
   ('mate_smoking', 5, 'Smoking', null, 'select', 'smoking',
      pg_temp.o('any','No preference','outside_only','Only outside','never','Non-smoker'), null, null),
   ('mate_drinking', 6, 'Drinking', null, 'select', 'drinking',
      pg_temp.o('any','No preference','occasional_ok','Occasionally is fine','never','Non-drinker'), null, null),
   ('mate_pets', 7, 'Pets', null, 'select', 'pets',
      pg_temp.o('any','No preference','no_pets','No pets','loves_pets','Pet lover welcome'), null, null),
   ('mate_sleep', 8, 'Sleep schedule', null, 'select', 'sleep',
      pg_temp.o('any','No preference','early_riser','Early riser','night_owl','Night owl'), null, null),
   ('mate_guests', 9, 'Guests over', null, 'select', 'guests',
      pg_temp.o('any','No preference','occasionally','Occasionally','rarely','Rarely'), null, null),
   ('mate_cleanliness_min', 10, 'At least this tidy (1–5)', null, 'rating', 'cleanliness_min', null, '{"min":1,"max":5}'::jsonb, null),
   ('mate_work_style', 11, 'Works from', null, 'select', 'work_style',
      pg_temp.o('any','No preference','office','Office','hybrid','Hybrid','home','Home'), null, null),
   ('mate_cooking', 12, 'Cooking', null, 'select', 'cooking',
      pg_temp.o('any','No preference','cook_together','Cook together','separate','Cook separately'), null, null)
  ) v(k, s, lbl, hlp, inp, col, opt, val, dr)
on conflict (field_key) do update set
  step_key = excluded.step_key, sort_order = excluded.sort_order, label = excluded.label,
  help_text = excluded.help_text, input_type = excluded.input_type, store_table = excluded.store_table,
  store_column = excluded.store_column, options = excluded.options, asked_for = excluded.asked_for,
  required_for = excluded.required_for, show_if = excluded.show_if, validation = excluded.validation,
  default_rule = excluded.default_rule;

-- ---------------------------------------------------------------------
-- 3. Step log: one row per answer, so staff can see where people stop
-- ---------------------------------------------------------------------
create table if not exists public.registration_events (
  id        bigint generated always as identity primary key,
  user_id   uuid not null references public.users (id) on delete cascade,
  role      public.registration_role not null,
  field_key text not null references public.registration_fields (field_key),
  kind      text not null check (kind in ('answered','default_accepted','default_changed','skipped')),
  at        timestamptz not null default now()
);
create index if not exists registration_events_user on public.registration_events (user_id, field_key);
create index if not exists registration_events_field on public.registration_events (role, field_key, at);
alter table public.registration_events enable row level security;
drop policy if exists re_own on public.registration_events;
create policy re_own on public.registration_events for select to authenticated
  using (user_id = (select auth.uid()) or public.is_staff());
revoke insert, update, delete on public.registration_events from authenticated, anon;

-- ---------------------------------------------------------------------
-- 4. Engine
-- ---------------------------------------------------------------------

-- Conditions gain "unless" (true when the inner condition is false OR
-- unanswered) and "any" (OR). Existing forms are unchanged.
create or replace function public.registration_condition(p_cond jsonb)
returns boolean
language plpgsql stable
set search_path = public, pg_temp
as $$
declare
  v jsonb;
  c jsonb;
begin
  if p_cond is null then return true; end if;
  if p_cond ? 'all' then
    for c in select * from jsonb_array_elements(p_cond -> 'all') loop
      if not public.registration_condition(c) then return false; end if;
    end loop;
    return true;
  end if;
  if p_cond ? 'any' then
    for c in select * from jsonb_array_elements(p_cond -> 'any') loop
      if public.registration_condition(c) then return true; end if;
    end loop;
    return false;
  end if;
  if p_cond ? 'unless' then
    return not public.registration_condition(p_cond -> 'unless');
  end if;

  v := public.registration_value(p_cond ->> 'field');
  if v is null then return false; end if;
  if jsonb_typeof(v) <> 'array' then v := jsonb_build_array(v); end if;

  if p_cond ? 'any_of' then
    return exists (select 1 from jsonb_array_elements(v) a
                    where a in (select * from jsonb_array_elements(p_cond -> 'any_of')));
  elsif p_cond ? 'not_in' then
    return not exists (select 1 from jsonb_array_elements(v) a
                        where a in (select * from jsonb_array_elements(p_cond -> 'not_in')));
  elsif p_cond ? 'equals' then
    return v @> jsonb_build_array(p_cond -> 'equals');
  end if;
  return true;
end;
$$;

-- The value a field starts on, and where it came from.
create or replace function public.registration_default(p_field text)
returns jsonb
language plpgsql stable
set search_path = public, pg_temp
as $$
declare
  rule text;
  ai   public.account_identity;
begin
  select default_rule into rule from public.registration_fields where field_key = p_field;
  if rule is null or auth.uid() is null then return null; end if;
  select * into ai from public.account_identity where user_id = auth.uid();
  return case rule
    when 'gender_from_profile' then
      case ai.gender when 'woman' then jsonb_build_object('value', 'women', 'source', 'Your profile: Woman')
                     when 'man'   then jsonb_build_object('value', 'men',   'source', 'Your profile: Man') end
    when 'city_from_profile' then
      case when nullif(btrim(ai.current_city), '') is not null
           then jsonb_build_object('value', ai.current_city, 'source', 'The city you live in') end
    when 'cities_from_profile' then
      case when nullif(btrim(ai.current_city), '') is not null
           then jsonb_build_object('value', jsonb_build_array(ai.current_city), 'source', 'The city you live in') end
    when 'yes' then jsonb_build_object('value', true,  'source', 'Recommended')
    when 'no'  then jsonb_build_object('value', false, 'source', 'Recommended')
  end;
end;
$$;

-- One field's state for the signed-in user:
--   answered  = the person gave or confirmed an answer
--   prefilled = not answered yet, but a default is ready to confirm
--   empty     = nothing yet
-- A stored 'any' that nobody chose (the column default) is not an answer.
create or replace function public.registration_field_state(p_field text)
returns jsonb
language plpgsql stable
set search_path = public, pg_temp
as $$
declare
  val jsonb := public.registration_value(p_field);
  def jsonb := public.registration_default(p_field);
  confirmed boolean;
begin
  confirmed := exists (select 1 from public.registration_events e
                        where e.user_id = auth.uid() and e.field_key = p_field
                          and e.kind <> 'skipped');
  if val = '"any"'::jsonb and not confirmed then val := null; end if;
  return jsonb_build_object(
    'value', val,
    'default', def -> 'value',
    'default_source', def ->> 'source',
    'state', case when val is not null then 'answered'
                  when def is not null then 'prefilled'
                  else 'empty' end);
end;
$$;

-- What the stepper renders. Same shape as before, plus per field:
-- state, default, default_source; and at the top: next, progress.
create or replace function public.get_registration_plan(p_role public.registration_role)
returns jsonb
language plpgsql stable
set search_path = public, pg_temp
as $$
declare
  s      public.registration_steps;
  f      public.registration_fields;
  steps  jsonb := '[]';
  fields jsonb;
  req    boolean;
  st     jsonb;
  done   boolean;
  nxt    jsonb;
  total  int := 0;
  ok     int := 0;
begin
  for s in select * from public.registration_steps
            where p_role = any (asked_for) order by sort_order loop
    fields := '[]';
    done := true;
    for f in select * from public.registration_fields
              where step_key = s.step_key and p_role = any (asked_for)
              order by sort_order, field_key loop
      continue when not public.registration_condition(f.show_if);
      req := p_role = any (f.required_for) and public.registration_condition(f.required_if);
      st  := public.registration_field_state(f.field_key);
      total := total + 1;
      if st ->> 'state' = 'answered' then ok := ok + 1; end if;
      if req and st ->> 'state' <> 'answered' then done := false; end if;
      if nxt is null and f.input_type not in ('consent','kyc','photo','phone','email')
         and (st ->> 'state' = 'prefilled' or (req and st ->> 'state' = 'empty')) then
        nxt := jsonb_build_object('step', s.step_key, 'key', f.field_key);
      end if;
      fields := fields || jsonb_build_object(
        'key', f.field_key, 'label', f.label, 'help', f.help_text,
        'input', f.input_type, 'options', f.options, 'validation', f.validation,
        'required', req, 'value', st -> 'value', 'state', st ->> 'state',
        'default', st -> 'default', 'default_source', st ->> 'default_source');
    end loop;
    continue when jsonb_array_length(fields) = 0;
    steps := steps || jsonb_build_object(
      'step', s.step_key, 'title', s.title, 'subtitle', s.subtitle,
      'shared', s.is_shared, 'complete', done, 'fields', fields);
  end loop;

  return jsonb_build_object(
    'role', p_role,
    'status', (select status from public.account_roles where user_id = auth.uid() and role = p_role),
    'next', nxt,
    'progress', jsonb_build_object('answered', ok, 'total', total),
    'steps', steps,
    'documents', coalesce((
      select jsonb_agg(jsonb_build_object(
               'type', d.doc_type, 'label', d.label, 'accepted', d.accepted,
               'required', d.required, 'any_of_group', d.any_of_group,
               'uploaded', exists (select 1 from public.role_documents r
                                    where r.user_id = auth.uid() and r.role = p_role
                                      and r.doc_type = d.doc_type
                                      and r.status in ('uploaded','under_review','verified')))
             order by d.required desc, d.doc_type)
        from public.registration_documents d
       where d.role = p_role and public.registration_condition(d.show_if)), '[]'));
end;
$$;

-- The ONE way the app saves a sign-up answer. Checks that this role is
-- asked this question right now, that the answer is one of the options,
-- writes it to its single home, logs the step, and returns the new plan.
-- Errors are raised, never hidden: the app must show them.
-- p_value null = skip an optional question (column goes back to its default).
-- p_accepted_default = the person pressed Continue on a pre-filled answer.
create or replace function public.save_registration_answer(
  p_role public.registration_role,
  p_field text,
  p_value jsonb,
  p_accepted_default boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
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
    raise exception 'Save "%" on its own screen', f.label using errcode = '22023';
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
    if p_value is null then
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
$$;

-- Staff: where do people stop? One row per question, in order.
create or replace function public.registration_funnel(p_role public.registration_role, p_days int default 30)
returns table (step_key text, field_key text, label text, people_answered bigint,
               defaults_kept bigint, defaults_changed bigint, skipped bigint, started bigint, submitted bigint)
language plpgsql stable security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_staff() then raise exception 'staff only' using errcode = '42501'; end if;
  return query
    with ev as (select * from public.registration_events e
                 where e.role = p_role and e.at > now() - make_interval(days => p_days))
    select f.step_key, f.field_key, f.label,
           (select count(distinct ev.user_id) from ev where ev.field_key = f.field_key and ev.kind <> 'skipped'),
           (select count(*) from ev where ev.field_key = f.field_key and ev.kind = 'default_accepted'),
           (select count(*) from ev where ev.field_key = f.field_key and ev.kind = 'default_changed'),
           (select count(*) from ev where ev.field_key = f.field_key and ev.kind = 'skipped'),
           (select count(*) from public.account_roles r where r.role = p_role),
           (select count(*) from public.account_roles r where r.role = p_role and r.status::text <> 'in_progress')
      from public.registration_fields f
      join public.registration_steps s on s.step_key = f.step_key
     where p_role = any (f.asked_for)
     order by s.sort_order, f.sort_order, f.field_key;
end;
$$;

-- ---------------------------------------------------------------------
-- 5. Learning from likes and passes
-- ---------------------------------------------------------------------
create table if not exists public.match_signals (
  user_id    uuid not null references public.users (id) on delete cascade,
  side       text not null check (side in ('tenant','flatmate')),
  target_id  uuid not null,
  action     text not null check (action in ('like','pass')),
  score      integer,
  factors    jsonb not null default '[]',
  created_at timestamptz not null default now(),
  primary key (user_id, side, target_id)
);
alter table public.match_signals enable row level security;
drop policy if exists ms_own on public.match_signals;
create policy ms_own on public.match_signals for select to authenticated
  using (user_id = (select auth.uid()));
revoke insert, update, delete on public.match_signals from authenticated, anon;

-- The model. Per person and side, per factor (must-haves excluded):
--   lift   = average fit in liked cards - average fit in passed cards
--   trust  = n / (n + 20)              (few signals -> stays near 1.0)
--   weight = clamp(1 + 0.8 * lift * trust, 0.6, 1.4)
-- Needs at least 10 signals with that factor, 3 likes and 3 passes.
create or replace function private.relearn(p_user uuid, p_side text)
returns void language sql volatile security definer set search_path = '' as $f$
  delete from public.learned_weights where user_id = p_user and side = p_side;
  with f as (
    select s.action, e ->> 'key' k, (e ->> 'credit')::numeric c
      from public.match_signals s
     cross join jsonb_array_elements(s.factors) e
     where s.user_id = p_user and s.side = p_side
       and e ->> 'credit' is not null
       and not coalesce((e ->> 'must')::boolean, false)
  ), g as (
    select k,
           count(*) filter (where action = 'like') nl,
           count(*) filter (where action = 'pass') np,
           avg(c) filter (where action = 'like') al,
           avg(c) filter (where action = 'pass') ap
      from f group by k
  )
  insert into public.learned_weights (user_id, side, factor, multiplier, evidence, updated_at)
  select p_user, p_side, k,
         case when nl >= 3 and np >= 3 and nl + np >= 10
              then greatest(0.6, least(1.4, round(1 + 0.8 * (al - ap) * ((nl + np)::numeric / (nl + np + 20)), 2)))
              else 1.0 end,
         (nl + np)::int, now()
    from g
  ;
$f$;

-- Every like or pass on a home or a flatmate stores the breakdown as it
-- was when the person decided. Undo (unlike) removes it. A failure here
-- never blocks the like itself.
create or replace function private.capture_match_signal()
returns trigger language plpgsql security definer set search_path = '' as $f$
declare
  r     record;
  me    uuid := coalesce(new.actor_user_id, old.actor_user_id);
  tgt   uuid := coalesce(new.target_id, old.target_id);
  ttype text := coalesce(new.target_type, old.target_type)::text;
  sd    text := case ttype when 'property' then 'tenant' when 'user' then 'flatmate' end;
  fx    jsonb;
begin
  if sd is null then return null; end if;
  -- undo: a like/pass row deleted, or changed into something else
  if tg_op = 'DELETE' or new.action::text not in ('like','pass') then
    if tg_op <> 'INSERT' and old.action::text in ('like','pass') then
      delete from public.match_signals where user_id = me and side = sd and target_id = tgt;
      perform private.relearn(me, sd);
    end if;
    return null;               -- a 'save' never touches the signal
  end if;
  if auth.uid() is distinct from me then return null; end if;   -- only the person's own taps
  begin
    if sd = 'tenant' then
      select * into r from public.flat_fit(array[tgt]) limit 1;
      if r.listing_id is null then return null; end if;
      insert into public.match_signals (user_id, side, target_id, action, score, factors)
      values (me, sd, tgt, new.action::text, r.score, r.factors)
      on conflict (user_id, side, target_id) do update
        set action = excluded.action, score = excluded.score, factors = excluded.factors, created_at = now();
    else
      fx := private.mate_direction(me, tgt);
      insert into public.match_signals (user_id, side, target_id, action, score, factors)
      values (me, sd, tgt, new.action::text, (fx ->> 'score')::int, coalesce(fx -> 'factors', '[]'))
      on conflict (user_id, side, target_id) do update
        set action = excluded.action, score = excluded.score, factors = excluded.factors, created_at = now();
    end if;
    perform private.relearn(me, sd);
  exception when others then
    raise warning 'capture_match_signal skipped: %', sqlerrm;
  end;
  return null;
end;
$f$;

drop trigger if exists interests_capture_signal on public.interests;
create trigger interests_capture_signal
  after insert or update of action or delete on public.interests
  for each row execute function private.capture_match_signal();

-- "Reset what Homizi learned" in Priorities.
create or replace function public.reset_learned_weights()
returns void language sql volatile security definer set search_path = '' as $f$
  delete from public.learned_weights where user_id = auth.uid();
  delete from public.match_signals   where user_id = auth.uid();
$f$;

-- What Homizi learned, for the "Why this %" sheet and Priorities.
create or replace function public.my_learned_weights()
returns table (side text, factor text, multiplier numeric, evidence integer)
language sql stable security definer set search_path = '' as $f$
  select w.side, w.factor, w.multiplier, w.evidence
    from public.learned_weights w
   where w.user_id = auth.uid()
   order by w.side, abs(w.multiplier - 1) desc, w.factor
$f$;

-- ---------------------------------------------------------------------
-- 6. Grants
-- ---------------------------------------------------------------------
revoke all on function public.registration_default(text)      from public, anon;
revoke all on function public.registration_field_state(text)  from public, anon;
revoke all on function public.save_registration_answer(public.registration_role, text, jsonb, boolean) from public, anon;
revoke all on function public.registration_funnel(public.registration_role, int) from public, anon;
revoke all on function public.reset_learned_weights()          from public, anon;
revoke all on function public.my_learned_weights()             from public, anon;
grant execute on function public.registration_default(text)     to authenticated;
grant execute on function public.registration_field_state(text) to authenticated;
grant execute on function public.save_registration_answer(public.registration_role, text, jsonb, boolean) to authenticated;
grant execute on function public.registration_funnel(public.registration_role, int) to authenticated;
grant execute on function public.reset_learned_weights()         to authenticated;
grant execute on function public.my_learned_weights()            to authenticated;
revoke all on function private.relearn(uuid, text)               from public, anon, authenticated;
revoke all on function private.capture_match_signal()            from public, anon, authenticated;

commit;
