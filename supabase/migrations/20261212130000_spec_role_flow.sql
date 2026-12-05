-- =====================================================================
-- HOMIZI · Spec role-flow questions
-- Migration: 20261212130000_spec_role_flow.sql
-- Needs:     20261210100000_trim_unused_signup_questions.sql
--            (hosted as version 20261204163836)
--            20261212120000_rules_parking_no_defaults.sql
--
-- NOT APPLIED. Additive: new step, new columns, new fields, and
-- sort-order updates. Nothing is dropped or deleted.
--
-- get_registration_plan reads these rows, so the app asks them in
-- this order and does not hard-code the questions.
--
-- Tenant: what they want, budget and move-in, how they live,
-- office commute, then roommate-finder preferences.
-- Owner, after a listing is posted: accurate matching, and only
-- when they say yes, family/bachelor, smoker, drinker, late coming.
-- Broker: what they list, and for a shared room the persons leaving
-- and the persons required.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Columns
-- ---------------------------------------------------------------------
alter table public.role_owner
  add column if not exists accurate_matching boolean,
  add column if not exists looking_for text,
  add column if not exists smoker_allowed boolean,
  add column if not exists drinker_allowed boolean,
  add column if not exists late_coming_allowed boolean;

do $$ begin
  alter table public.role_owner
    add constraint ro_looking_for
    check (looking_for is null or looking_for in ('family', 'bachelor'));
exception when duplicate_object then null; end $$;

alter table public.role_broker
  add column if not exists listing_kind text,
  add column if not exists someone_leaving boolean,
  add column if not exists persons_leaving smallint,
  add column if not exists persons_required smallint;

do $$ begin
  alter table public.role_broker
    add constraint rb_listing_kind
    check (listing_kind is null or listing_kind in ('shared_room', 'full_flat', 'rowhouse', 'bungalow'));
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.role_broker
    add constraint rb_persons_leaving
    check (persons_leaving is null or persons_leaving between 1 and 4);
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.role_broker
    add constraint rb_persons_required
    check (persons_required is null or persons_required between 1 and 4);
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------
-- Step order. Commute is its own step, after how they live.
-- ---------------------------------------------------------------------
insert into public.registration_steps (step_key, sort_order, title, subtitle, asked_for, is_shared)
values
 ('tenant_commute', 130, 'Office commute', 'From your office or college', '{tenant}', false),
 ('owner_match', 215, 'Accurate matching', 'Asked after you post a listing', '{owner}', false),
 ('broker_listing', 405, 'What you list', null, '{broker}', false)
on conflict (step_key) do update set
  sort_order = excluded.sort_order,
  title = excluded.title,
  subtitle = excluded.subtitle,
  asked_for = excluded.asked_for;

update public.registration_steps
   set sort_order = 100, title = 'What are you looking for?'
 where step_key = 'tenant_search';
update public.registration_steps
   set sort_order = 110, title = 'Budget and move-in'
 where step_key = 'tenant_budget';
update public.registration_steps
   set sort_order = 120, title = 'How you live',
       subtitle = 'Food, smoking, drinking, pets, and cooking'
 where step_key = 'tenant_lifestyle';
update public.registration_steps
   set sort_order = 140, title = 'Roommate finder',
       subtitle = 'What you want in a flatmate'
 where step_key = 'tenant_flatmate_wants';

-- Home search, in the spec's order.
update public.registration_fields set sort_order = 1 where field_key = 'looking_for';
update public.registration_fields set sort_order = 2 where field_key = 'preferred_localities';
update public.registration_fields set sort_order = 3 where field_key = 'bhk_preference';
update public.registration_fields set sort_order = 4 where field_key = 'furnishing_preference';
update public.registration_fields set step_key = 'tenant_search', sort_order = 5
 where field_key = 'wanted_amenities';
update public.registration_fields set sort_order = 1 where field_key = 'budget_max';
update public.registration_fields set sort_order = 2 where field_key = 'budget_min';
update public.registration_fields set sort_order = 3 where field_key = 'move_in_date';
update public.registration_fields set sort_order = 4 where field_key = 'move_in_flexibility';

-- Habits are asked of every tenant. Unanswered ones stay out of the score.
update public.registration_fields
   set show_if = null,
       asked_for = case
         when 'tenant' = any (asked_for) then asked_for
         else asked_for || '{tenant}'::public.registration_role[]
       end
 where field_key in ('food', 'smoking', 'drinking', 'pets', 'cooking', 'cleanliness', 'sleep_schedule');

update public.registration_fields set sort_order = 1 where field_key = 'food';
update public.registration_fields set sort_order = 2 where field_key = 'smoking';
update public.registration_fields set sort_order = 3 where field_key = 'drinking';
update public.registration_fields set sort_order = 4 where field_key = 'pets';
update public.registration_fields set sort_order = 5 where field_key = 'cooking';
update public.registration_fields set sort_order = 6 where field_key = 'cleanliness';
update public.registration_fields set sort_order = 7 where field_key = 'sleep_schedule';

-- Office, then the commute limit. No suggested answer.
update public.registration_fields
   set step_key = 'tenant_commute', sort_order = 1, show_if = null
 where field_key = 'office';
update public.registration_fields
   set step_key = 'tenant_commute', sort_order = 2, show_if = null
 where field_key = 'commute_mode';
update public.registration_fields
   set step_key = 'tenant_commute', sort_order = 3, show_if = null
 where field_key = 'commute_max_minutes';

-- ---------------------------------------------------------------------
-- Owner: accurate matching, then the four preferences.
-- ---------------------------------------------------------------------
insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private, default_rule)
values
 ('owner_accurate_matching', 'owner_match', 1, 'Accurate matching?',
  'Yes asks who you want to rent to. No publishes the listing as it is.',
  'toggle', 'role_owner', 'accurate_matching',
  null, '{owner}', '{owner}', null, null, null, true, null),
 ('owner_looking_for', 'owner_match', 2, 'Looking for',
  null, 'select', 'role_owner', 'looking_for',
  jsonb_build_array(
    jsonb_build_object('value', 'family', 'label', 'Family'),
    jsonb_build_object('value', 'bachelor', 'label', 'Bachelor')
  ),
  '{owner}', '{}', '{"field":"owner_accurate_matching","equals":true}'::jsonb, null, null, true, null),
 ('owner_smoker_allowed', 'owner_match', 3, 'Smoker allowed?',
  null, 'toggle', 'role_owner', 'smoker_allowed',
  null, '{owner}', '{}', '{"field":"owner_accurate_matching","equals":true}'::jsonb, null, null, true, null),
 ('owner_drinker_allowed', 'owner_match', 4, 'Drinker allowed?',
  null, 'toggle', 'role_owner', 'drinker_allowed',
  null, '{owner}', '{}', '{"field":"owner_accurate_matching","equals":true}'::jsonb, null, null, true, null),
 ('owner_late_coming_allowed', 'owner_match', 5, 'Late coming allowed?',
  null, 'toggle', 'role_owner', 'late_coming_allowed',
  null, '{owner}', '{}', '{"field":"owner_accurate_matching","equals":true}'::jsonb, null, null, true, null)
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
  default_rule = null;

-- ---------------------------------------------------------------------
-- Broker: listing kind, then shared-room persons.
-- ---------------------------------------------------------------------
insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private, default_rule)
values
 ('broker_listing_kind', 'broker_listing', 1, 'What do you want to list?',
  null, 'select', 'role_broker', 'listing_kind',
  jsonb_build_array(
    jsonb_build_object('value', 'shared_room', 'label', 'Shared room'),
    jsonb_build_object('value', 'full_flat', 'label', 'Full flat'),
    jsonb_build_object('value', 'rowhouse', 'label', 'Row house'),
    jsonb_build_object('value', 'bungalow', 'label', 'Bungalow')
  ),
  '{broker}', '{broker}', null, null, null, true, null),
 ('broker_someone_leaving', 'broker_listing', 2, 'Is someone leaving this shared room?',
  null, 'toggle', 'role_broker', 'someone_leaving',
  null, '{broker}', '{}', '{"field":"broker_listing_kind","equals":"shared_room"}'::jsonb, null, null, true, null),
 ('broker_persons_leaving', 'broker_listing', 3, 'Persons leaving',
  '1 to 4', 'number', 'role_broker', 'persons_leaving',
  null, '{broker}', '{}',
  '{"all":[{"field":"broker_listing_kind","equals":"shared_room"},{"field":"broker_someone_leaving","equals":true}]}'::jsonb,
  null, '{"min":1,"max":4}'::jsonb, true, null),
 ('broker_persons_required', 'broker_listing', 4, 'Persons required',
  '1 to 4', 'number', 'role_broker', 'persons_required',
  null, '{broker}', '{}', '{"field":"broker_listing_kind","equals":"shared_room"}'::jsonb,
  null, '{"min":1,"max":4}'::jsonb, true, null)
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
  default_rule = null;

commit;
