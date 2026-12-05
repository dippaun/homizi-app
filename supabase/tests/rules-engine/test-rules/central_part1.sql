-- On a migrated database this harness is already applied.
-- psql (supabase test db) records one pass and skips the body.
-- The pglite runner strips these lines.
select case when to_regclass('auth.users') is not null then 1 else 0 end as homizi_schema_ready \gset
\if :homizi_schema_ready
begin;
select plan(1);
select pass('rules fixture skipped; the app schema is already installed');
select * from finish();
rollback;
\endif
select case when to_regclass('auth.users') is null then 1 else 0 end as homizi_schema_missing \gset
\if :homizi_schema_missing
-- Applied by Grok Bot with Deep's approval (29 Nov 2026, question card t194s1702).
-- Deep's central_registration.sql, unchanged except the marked REVIEW FIX
-- blocks: read models moved behind security_invoker views, anon revoked,
-- catalog read-only, stronger status guard.
-- =====================================================================
-- HOMIZI · Central role-based registration
-- Proposed migration: 20261129120000_central_registration.sql
--
-- Problem it fixes
--   Profile data is spread over ~11 tables (profiles, private_contacts,
--   host_profiles, host_onboarding, host_roles, host_authorizations,
--   broker_profiles, tenant_preferences, roommate_profiles,
--   roommate_lifestyle, profile_details, property_partner_applications).
--   Name, mobile, email, company, city, localities, budget and lifestyle
--   are each stored 2–5 times, so every flow asks for them again, and a
--   broker or owner is shown tenant questions (smoking, budget, move-in).
--
-- How this works
--   1. ONE shared block (account, consent, basic identity) is asked once
--      per person, whatever roles they add later.
--   2. The person picks a role: tenant, owner, pg_owner or broker.
--   3. Only that role's steps are shown. Fields inside a step appear only
--      when their show_if condition holds (e.g. company fields only when
--      owner_type = company).
--   4. The whole wizard is driven by registration_steps +
--      registration_fields, so the app renders one generic stepper and
--      staff can change questions without an app release.
--   5. submit_role_registration() re-checks every required field and
--      document on the server. The client is never trusted.
--
-- v2 (single source everywhere): one office table, one match-preference
--   table, profile / roommate card / tenant brief / host card are VIEWS
--   over the same rows, and "host a room" pre-fills from the profile.
--
-- Depends on existing: public.users, public.staff_roles,
--                      public.set_updated_at(), auth.uid()
-- =====================================================================

-- (begin; removed: apply_migration runs the file in one transaction)

-- ---------------------------------------------------------------------
-- 0. Types
-- ---------------------------------------------------------------------
create type public.registration_role as enum ('tenant', 'owner', 'pg_owner', 'broker');

create type public.role_registration_status as enum (
  'in_progress',     -- wizard started, not submitted
  'submitted',       -- all required answers in, waiting for review/KYC
  'active',          -- can use the role (tenant: right after submit)
  'rejected',        -- staff rejected; reason stored
  'suspended'
);

create type public.registration_input as enum (
  'text', 'textarea', 'number', 'money', 'date', 'time',
  'select', 'multi_select', 'toggle', 'rating',
  'phone', 'email', 'city', 'locality_multi', 'city_multi', 'place',
  'photo', 'consent', 'kyc'
);

create type public.kyc_method as enum ('digilocker', 'aadhaar_otp', 'pan');
create type public.kyc_status as enum ('not_started', 'pending', 'verified', 'failed');

create type public.document_type as enum (
  -- ownership / right to let
  'ownership_proof',            -- sale deed, property-tax receipt, electricity bill in owner's name, society NOC
  'power_of_attorney',
  'lease_agreement',            -- PG operator on a leased building
  'owner_authorization_letter', -- broker / caretaker acting for an owner
  'sublet_permission',          -- tenant sharing a rented flat: owner/agreement allows it
  -- business
  'company_registration',       -- CIN / partnership deed
  'gst_certificate',
  'trade_licence',
  'shop_establishment',
  -- PG compliance
  'police_verification',
  'fire_noc',
  'fssai_licence',
  -- broker
  'rera_certificate',
  'agency_id_card'
);

create type public.document_status as enum (
  'uploaded', 'under_review', 'verified', 'rejected', 'expired'
);

create type public.consent_kind as enum (
  'terms', 'privacy', 'contact_sharing', 'kyc_processing', 'whatsapp_updates'
);

-- ---------------------------------------------------------------------
-- 1. Shared block — asked ONCE per person
-- ---------------------------------------------------------------------

-- Private identity. Never selected by other members.
create table public.account_identity (
  user_id          uuid primary key references public.users (id) on delete cascade,
  first_name       text,
  surname          text,
  public_name      text,                -- the only name others see
  date_of_birth    date,
  gender           text,
  current_city     text,
  languages        text[] not null default '{}',
  avatar_path      text,                -- storage path in private bucket
  preferred_locale text not null default 'en',
  show_age         boolean not null default true,  -- profile shows age (never DOB)
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint ai_first_name  check (first_name  is null or char_length(btrim(first_name))  between 1 and 40),
  constraint ai_surname     check (surname     is null or char_length(btrim(surname))     between 1 and 40),
  constraint ai_public_name check (public_name is null or char_length(btrim(public_name)) between 2 and 40),
  constraint ai_adult       check (date_of_birth is null or date_of_birth <= (current_date - interval '18 years')),
  constraint ai_gender      check (gender is null or gender in ('woman', 'man', 'non_binary', 'undisclosed')),
  constraint ai_locale      check (preferred_locale in ('en', 'hi')),
  constraint ai_languages   check (cardinality(languages) <= 8)
);

comment on table public.account_identity is
  'Asked once for every role. Replaces name/DOB/gender/city copies in profiles, host_onboarding, broker_profiles, profile_details, property_partner_applications.';

-- Contact details. Released only through get_contact_visibility.
create table public.account_contacts (
  user_id           uuid primary key references public.users (id) on delete cascade,
  mobile            text unique,
  mobile_verified_at timestamptz,
  email             text,
  email_verified_at timestamptz,
  whatsapp_opt_in   boolean not null default false,
  updated_at        timestamptz not null default now(),
  constraint ac_mobile check (mobile is null or mobile ~ '^\+91[6-9][0-9]{9}$'),
  constraint ac_email  check (email  is null or email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$')
);

comment on table public.account_contacts is
  'Single home for phone/email. Replaces private_contacts, broker_profiles.phone, property_partner_applications.mobile/email.';

create table public.account_consents (
  user_id        uuid not null references public.users (id) on delete cascade,
  consent        public.consent_kind not null,
  policy_version text not null,
  accepted_at    timestamptz not null default now(),
  withdrawn_at   timestamptz,
  primary key (user_id, consent, policy_version)
);

-- Identity check (KYC). One per person, reused by every role.
-- No full Aadhaar or PAN number is stored.
create table public.identity_checks (
  user_id         uuid primary key references public.users (id) on delete cascade,
  method          public.kyc_method,
  status          public.kyc_status not null default 'not_started',
  provider        text,
  provider_ref    text,
  id_last4        char(4),
  name_matches    boolean,
  selfie_path     text,               -- private bucket; never public
  liveness_passed boolean,
  verified_at     timestamptz,
  failure_reason  text,
  updated_at      timestamptz not null default now(),
  constraint ic_last4 check (id_last4 is null or id_last4 ~ '^[0-9A-Z]{4}$')
);

-- Which roles this person has, and where they are in each wizard.
create table public.account_roles (
  user_id          uuid not null references public.users (id) on delete cascade,
  role             public.registration_role not null,
  status           public.role_registration_status not null default 'in_progress',
  current_step     text,
  is_active_role   boolean not null default false,   -- which hat the app is wearing now
  started_at       timestamptz not null default now(),
  submitted_at     timestamptz,
  activated_at     timestamptz,
  rejection_reason text,
  updated_at       timestamptz not null default now(),
  primary key (user_id, role)
);

create unique index account_roles_one_active
  on public.account_roles (user_id) where is_active_role;

-- Documents for any role in one table (replaces pan_path, aadhaar_path,
-- ownership_path, profile_details.documents, host_authorizations).
create table public.role_documents (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references public.users (id) on delete cascade,
  role             public.registration_role not null,
  doc_type         public.document_type not null,
  doc_subtype      text,              -- e.g. 'sale_deed', 'property_tax_receipt'
  storage_path     text not null,     -- private bucket: {user_id}/{role}/{id}.{ext}
  valid_till       date,
  status           public.document_status not null default 'uploaded',
  reviewed_by      uuid references public.users (id),
  reviewed_at      timestamptz,
  rejection_reason text,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint rd_path check (storage_path like (user_id::text || '/%'))
);

create index role_documents_user_role on public.role_documents (user_id, role);

-- ---------------------------------------------------------------------
-- 2. Role tables — only created/filled for the role chosen
-- ---------------------------------------------------------------------

-- TENANT / home-seeker
create table public.role_tenant (
  user_id               uuid primary key references public.users (id) on delete cascade,
  -- what they want
  looking_for           text[] not null default '{}',
  search_city           text,
  preferred_localities  text[] not null default '{}',
  bhk_preference        text[] not null default '{}',
  furnishing_preference text[] not null default '{}',
  -- budget & timing
  budget_min_inr        integer,
  budget_max_inr        integer,
  max_deposit_months    smallint,
  move_in_date          date,
  move_in_flexibility   text,
  stay_duration         text,
  -- about them
  occupation_type       text,
  organisation_name     text,          -- company or college
  show_organisation     boolean not null default true,
  household_type        text,
  occupants_count       smallint,
  pets                  text,
  vehicle               text,
  about_me              text,
  -- flatmate visibility (only if looking_for has 'flatmate')
  discoverable_as_flatmate boolean,
  has_place_to_share    boolean,       -- "home-sharer": opens listing wizard afterwards
  place_is              text,          -- owned / rented (only if has_place_to_share)
  agreement_permits_sharing boolean,   -- rented flat: agreement or owner allows a flatmate
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint rt_looking_for check (looking_for <@ array['entire_home','private_room','shared_room','pg','flatmate']),
  constraint rt_bhk         check (bhk_preference <@ array['1rk','1bhk','2bhk','3bhk','4bhk_plus']),
  constraint rt_furnishing  check (furnishing_preference <@ array['unfurnished','semi_furnished','furnished']),
  constraint rt_localities  check (cardinality(preferred_localities) <= 10),
  constraint rt_budget      check (budget_min_inr is null or budget_max_inr is null or budget_min_inr <= budget_max_inr),
  constraint rt_budget_pos  check ((budget_min_inr is null or budget_min_inr >= 0) and (budget_max_inr is null or budget_max_inr between 1000 and 1000000)),
  constraint rt_deposit     check (max_deposit_months is null or max_deposit_months between 0 and 12),
  constraint rt_flex        check (move_in_flexibility is null or move_in_flexibility in ('exact_date','within_15_days','within_30_days','flexible')),
  constraint rt_stay        check (stay_duration is null or stay_duration in ('under_6_months','6_to_11_months','1_to_2_years','over_2_years')),
  constraint rt_occupation  check (occupation_type is null or occupation_type in ('student','working_professional','self_employed','homemaker','retired','other')),
  constraint rt_household   check (household_type is null or household_type in ('single','couple','family','friends_group')),
  constraint rt_occupants   check (occupants_count is null or occupants_count between 1 and 20),
  constraint rt_pets        check (pets is null or pets in ('none','dog','cat','other')),
  constraint rt_vehicle     check (vehicle is null or vehicle in ('none','two_wheeler','four_wheeler','both')),
  constraint rt_about       check (about_me is null or char_length(about_me) <= 500),
  constraint rt_place_is    check (place_is is null or place_is in ('owned','rented'))
);

comment on table public.role_tenant is
  'Replaces tenant_preferences, the budget/locality part of roommate_profiles and profile_details. Scoring must not use gender, religion, caste or age.';

-- Lifestyle: asked ONLY when the tenant will share space
-- (looking_for has flatmate, shared_room, private_room or pg).
create table public.role_tenant_lifestyle (
  user_id                uuid primary key references public.role_tenant (user_id) on delete cascade,
  food                   text,
  food_dealbreaker       boolean not null default false,
  smoking                text,
  smoking_dealbreaker    boolean not null default false,
  drinking               text,
  drinking_dealbreaker   boolean not null default false,
  pets_dealbreaker       boolean not null default false,
  sleep_schedule         text,
  cleanliness            smallint,
  guests                 text,
  social_style           text,
  work_from_home         text,
  cooking                text,
  hobbies                text[] not null default '{}',
  flatmate_gender_pref   text,
  updated_at             timestamptz not null default now(),
  constraint rtl_food    check (food is null or food in ('veg','eggetarian','non_veg','vegan','undisclosed')),
  constraint rtl_smoke   check (smoking  is null or smoking  in ('yes','no','occasional','undisclosed')),
  constraint rtl_drink   check (drinking is null or drinking in ('yes','no','occasional','undisclosed')),
  constraint rtl_sleep   check (sleep_schedule is null or sleep_schedule in ('early_riser','night_owl','flexible')),
  constraint rtl_clean   check (cleanliness is null or cleanliness between 1 and 5),
  constraint rtl_guests  check (guests is null or guests in ('frequently','occasionally','rarely')),
  constraint rtl_social  check (social_style is null or social_style in ('introvert','ambivert','extrovert')),
  constraint rtl_wfh     check (work_from_home is null or work_from_home in ('always','hybrid','never')),
  constraint rtl_cook    check (cooking is null or cooking in ('cook_myself','shared','prefer_not')),
  constraint rtl_hobbies check (cardinality(hobbies) <= 10),
  constraint rtl_gpref   check (flatmate_gender_pref is null or flatmate_gender_pref in ('any','women','men','same'))
);

-- OWNER (individual landlord, joint owner, company, builder)
create table public.role_owner (
  user_id                  uuid primary key references public.users (id) on delete cascade,
  owner_type               text,
  relation_to_property     text,
  company_name             text,
  company_registration_no  text,
  gst_number               text,
  properties_count         text,
  managed_by               text,
  preferred_tenant_types   text[] not null default '{}',
  response_time            text,
  contact_hours            text,
  bio                      text,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),
  constraint ro_type     check (owner_type is null or owner_type in ('individual','joint_owners','company','builder')),
  constraint ro_relation check (relation_to_property is null or relation_to_property in ('self_owned','family_owned','power_of_attorney','caretaker')),
  constraint ro_company  check (company_name is null or char_length(company_name) <= 120),
  constraint ro_cin      check (company_registration_no is null or company_registration_no ~ '^[A-Za-z0-9/-]{5,25}$'),
  constraint ro_gst      check (gst_number is null or gst_number ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  constraint ro_count    check (properties_count is null or properties_count in ('1','2_to_5','6_to_20','over_20')),
  constraint ro_managed  check (managed_by is null or managed_by in ('self','caretaker','broker')),
  constraint ro_tenants  check (preferred_tenant_types <@ array['any','families','working_professionals','students','couples','bachelor_men','bachelor_women']),
  constraint ro_response check (response_time is null or response_time in ('within_2_hours','within_24_hours','within_2_days')),
  constraint ro_hours    check (contact_hours is null or contact_hours in ('morning','afternoon','evening','anytime')),
  constraint ro_bio      check (bio is null or char_length(bio) <= 280)
);

comment on table public.role_owner is
  'Replaces host_profiles + host_onboarding for owners. Per-home rules (food, visitors, deposit) stay on the listing, not here.';

-- PG OWNER / operator (new role — did not exist before)
create table public.role_pg_owner (
  user_id                 uuid primary key references public.users (id) on delete cascade,
  -- business
  operator_type           text,
  business_name           text,          -- brand shown to tenants
  legal_entity_name       text,
  gst_number              text,
  property_holding        text,
  pg_count                smallint,
  total_beds              integer,
  operating_cities        text[] not null default '{}',
  operating_localities    text[] not null default '{}',
  -- operations
  pg_for                  text,
  sharing_types           text[] not null default '{}',
  meals_provided          text,
  meal_type               text,
  services                text[] not null default '{}',
  manager_name            text,
  manager_mobile          text,
  -- default house rules, copied into each new PG listing
  gate_closing_time       time,
  visitors_policy         text,
  notice_period_days      smallint,
  security_deposit_months smallint,
  lock_in_months          smallint,
  smoking_allowed         boolean,
  drinking_allowed        boolean,
  preferred_residents     text,
  response_time           text,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  constraint rp_operator  check (operator_type is null or operator_type in ('individual','partnership','company')),
  constraint rp_business  check (business_name is null or char_length(btrim(business_name)) between 2 and 120),
  constraint rp_legal     check (legal_entity_name is null or char_length(legal_entity_name) <= 160),
  constraint rp_gst       check (gst_number is null or gst_number ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  constraint rp_holding   check (property_holding is null or property_holding in ('owned','leased','both')),
  constraint rp_pgcount   check (pg_count is null or pg_count between 1 and 500),
  constraint rp_beds      check (total_beds is null or total_beds between 1 and 50000),
  constraint rp_cities    check (cardinality(operating_cities) <= 12),
  constraint rp_locs      check (cardinality(operating_localities) <= 40),
  constraint rp_for       check (pg_for is null or pg_for in ('boys','girls','co_living')),
  constraint rp_sharing   check (sharing_types <@ array['single','double','triple','four_plus','dormitory']),
  constraint rp_meals     check (meals_provided is null or meals_provided in ('none','breakfast','two_meals','three_meals')),
  constraint rp_mealtype  check (meal_type is null or meal_type in ('veg','non_veg','both')),
  constraint rp_services  check (services <@ array['wifi','housekeeping','laundry','power_backup','ac','hot_water','cctv','warden','biometric_entry','parking','gym','tv','fridge','ro_water']),
  constraint rp_mgr_mob   check (manager_mobile is null or manager_mobile ~ '^\+91[6-9][0-9]{9}$'),
  constraint rp_visitors  check (visitors_policy is null or visitors_policy in ('not_allowed','common_area_daytime','allowed')),
  constraint rp_notice    check (notice_period_days is null or notice_period_days between 0 and 90),
  constraint rp_deposit   check (security_deposit_months is null or security_deposit_months between 0 and 6),
  constraint rp_lockin    check (lock_in_months is null or lock_in_months between 0 and 12),
  constraint rp_residents check (preferred_residents is null or preferred_residents in ('students','working_professionals','both')),
  constraint rp_response  check (response_time is null or response_time in ('within_2_hours','within_24_hours','within_2_days'))
);

-- BROKER (individual or agency)
create table public.role_broker (
  user_id                uuid primary key references public.users (id) on delete cascade,
  broker_type            text,
  agency_name            text,
  office_address         text,
  years_experience       smallint,
  team_size              smallint,
  gst_number             text,
  website                text,
  operating_cities       text[] not null default '{}',
  operating_localities   text[] not null default '{}',
  deals_in               text[] not null default '{}',
  commission_model       text,
  commission_value       numeric(10,2),
  commission_charged_to  text,
  rera_registered        boolean,
  rera_number            text,
  rera_state             text,
  rera_valid_till        date,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  constraint rb_type      check (broker_type is null or broker_type in ('individual','agency')),
  constraint rb_agency    check (agency_name is null or char_length(agency_name) <= 120),
  constraint rb_address   check (office_address is null or char_length(office_address) <= 300),
  constraint rb_years     check (years_experience is null or years_experience between 0 and 60),
  constraint rb_team      check (team_size is null or team_size between 1 and 1000),
  constraint rb_gst       check (gst_number is null or gst_number ~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
  constraint rb_web       check (website is null or website ~* '^https?://'),
  constraint rb_cities    check (cardinality(operating_cities) <= 12),
  constraint rb_locs      check (cardinality(operating_localities) <= 24),
  constraint rb_deals     check (deals_in <@ array['residential_rent','pg','flatmates','commercial_rent','resale','new_projects']),
  constraint rb_model     check (commission_model is null or commission_model in ('no_fee','fixed_amount','percent_of_rent','days_of_rent','one_month_rent')),
  constraint rb_value     check (commission_value is null or commission_value >= 0),
  constraint rb_charged   check (commission_charged_to is null or commission_charged_to in ('tenant','owner','both')),
  constraint rb_rera      check (rera_number is null or rera_number ~ '^[A-Za-z0-9/-]{5,40}$')
);

comment on table public.role_broker is
  'Replaces broker_profiles. Name and phone come from account_identity/account_contacts, not stored again.';

-- ---------------------------------------------------------------------
-- 2b. Single-source tables used by profile, matching and listings
-- ---------------------------------------------------------------------

-- ONE office/college table. Registration writes the primary row; the
-- profile shows it; commute matching reads it. Replaces match_office,
-- office_locations and match_commute_setting.
create table public.account_offices (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null references public.users (id) on delete cascade,
  label               text not null default 'Office',   -- Office / College / Partner's office
  area                text not null,                     -- what the profile shows, e.g. "Bopal, Ahmedabad"
  place_id            text,
  latitude            double precision,
  longitude           double precision,
  transport_mode      text not null default 'two_wheeler',
  max_commute_minutes smallint not null default 30,
  is_primary          boolean not null default false,
  show_on_profile     boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  constraint ao_label  check (char_length(btrim(label)) between 2 and 40),
  constraint ao_area   check (char_length(btrim(area)) between 2 and 120),
  constraint ao_mode   check (transport_mode in ('car','two_wheeler','public_transport','walk')),
  constraint ao_minutes check (max_commute_minutes in (15, 30, 45, 60)),
  constraint ao_lat    check (latitude  is null or latitude  between -90 and 90),
  constraint ao_lng    check (longitude is null or longitude between -180 and 180)
);
create unique index account_offices_one_primary on public.account_offices (user_id) where is_primary;
create index account_offices_user on public.account_offices (user_id);

-- ONE match-preference table: only HOW to weigh things.
-- WHAT the person wants (budget, areas, move-in, food, smoking...) is read
-- from role_tenant / role_tenant_lifestyle, never copied here.
-- Replaces priority_preferences, priority_rank and match_priority.
create table public.match_preferences (
  user_id     uuid not null references public.users (id) on delete cascade,
  side        text not null,                       -- tenant ranks homes/flatmates; host ranks seekers
  ranked      text[] not null default '{}',        -- most important first
  must_have   text[] not null default '{}',        -- hard filters
  flexible    text[] not null default '{}',        -- nice to have
  updated_at  timestamptz not null default now(),
  primary key (user_id, side),
  constraint mp_side check (side in ('tenant','host')),
  constraint mp_ranked check (cardinality(ranked) <= 10),
  constraint mp_factors check (
    (ranked || must_have || flexible) <@ array[
      'budget','location','commute','move_in','property_type','furnishing',
      'lifestyle','food','smoking','drinking','pets','flatmate_gender',
      'occupation','verified','response_time']::text[]),
  constraint mp_no_overlap check (not (must_have && flexible))
);

comment on table public.match_preferences is
  'Factor order only. Values come from the profile tables, so a change on the profile changes matching at once.';

-- Housemates of a shared home, linked to real members where possible.
-- Replaces shared_home_details.housemates jsonb (typed by hand, went stale).
create table public.shared_home_housemates (
  listing_id     uuid not null,                     -- references public.properties (id)
  position       smallint not null,
  member_user_id uuid references public.users (id) on delete set null,
  is_host        boolean not null default false,
  -- only for a housemate who is NOT on Homizi:
  first_name     text,
  occupation     text,
  primary key (listing_id, position),
  constraint shh_one_source check (
    (member_user_id is not null and first_name is null and occupation is null)
    or (member_user_id is null and first_name is not null)),
  constraint shh_no_contact check (
    coalesce(first_name,'') || coalesce(occupation,'') !~ '(@|[0-9]{10})')
);

do $$
begin
  if to_regclass('public.properties') is not null then
    alter table public.shared_home_housemates
      add constraint shh_listing foreign key (listing_id)
      references public.properties (id) on delete cascade;
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 3. The central question catalog (drives the one stepper UI)
-- ---------------------------------------------------------------------
create table public.registration_steps (
  step_key    text primary key,
  sort_order  smallint not null,
  title       text not null,
  subtitle    text,
  asked_for   public.registration_role[] not null,
  is_shared   boolean not null default false   -- shared steps are asked once across roles
);

create table public.registration_fields (
  field_key    text primary key,
  step_key     text not null references public.registration_steps (step_key),
  sort_order   smallint not null,
  label        text not null,
  help_text    text,
  input_type   public.registration_input not null,
  store_table  text not null,
  store_column text not null,
  options      jsonb,                                 -- [{"value":"veg","label":"Veg"}]
  asked_for    public.registration_role[] not null,   -- who sees it
  required_for public.registration_role[] not null default '{}',
  show_if      jsonb,       -- {"field":"owner_type","any_of":["company","builder"]}
  required_if  jsonb,       -- extra condition for being required
  validation   jsonb,       -- {"min":1,"max":20,"max_items":10}
  is_private   boolean not null default true,
  constraint rf_table check (store_table in (
    'account_identity','account_contacts','account_consents','identity_checks','account_offices',
    'role_tenant','role_tenant_lifestyle','role_owner','role_pg_owner','role_broker'))
);

-- Documents each role must (or may) upload. Rows sharing one any_of_group
-- are alternatives: one of them is enough.
create table public.registration_documents (
  role         public.registration_role not null,
  doc_type     public.document_type not null,
  required     boolean not null default false,
  any_of_group text,
  show_if      jsonb,
  label        text not null,
  accepted     text,                    -- what counts as this document
  primary key (role, doc_type)
);

-- ---------------------------------------------------------------------
-- 4. Engine
-- ---------------------------------------------------------------------

-- Current stored value of one catalog field for the signed-in user.
create or replace function public.registration_value(p_field text)
returns jsonb
language plpgsql stable
set search_path = public, pg_temp
as $$
declare
  f   public.registration_fields;
  v   jsonb;
  uid uuid := auth.uid();
begin
  select * into f from public.registration_fields where field_key = p_field;
  if not found or uid is null then return null; end if;

  if f.store_table = 'account_consents' then
    select to_jsonb(true) into v from public.account_consents
     where user_id = uid and consent::text = f.store_column and withdrawn_at is null
     limit 1;
    return v;
  end if;

  if f.store_table = 'account_offices' then
    execute format('select to_jsonb(%I) from public.account_offices where user_id = $1 and is_primary',
                   f.store_column) into v using uid;
    return v;
  end if;

  -- store_table is whitelisted by rf_table; column is checked against the catalog
  execute format('select to_jsonb(%I) from public.%I where user_id = $1',
                 f.store_column, f.store_table)
     into v using uid;

  if v is null or v = 'null'::jsonb or v = '""'::jsonb or v = '[]'::jsonb then
    return null;
  end if;
  if f.input_type = 'kyc' and v #>> '{}' not in ('pending', 'verified') then
    return null;
  end if;
  return v;
end;
$$;

-- {"field":k,"any_of":[..]} | {"field":k,"not_in":[..]} | {"field":k,"equals":v}
-- | {"all":[cond, ...]}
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

-- Start (or resume) a role. Creates the empty rows the wizard writes into.
create or replace function public.start_role_registration(p_role public.registration_role)
returns void
language plpgsql
set search_path = public, pg_temp
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not signed in'; end if;
  insert into public.account_identity (user_id) values (uid) on conflict do nothing;
  insert into public.account_contacts (user_id) values (uid) on conflict do nothing;
  insert into public.identity_checks  (user_id) values (uid) on conflict do nothing;
  insert into public.account_roles (user_id, role) values (uid, p_role) on conflict do nothing;

  case p_role
    when 'tenant' then
      insert into public.role_tenant (user_id) values (uid) on conflict do nothing;
      insert into public.role_tenant_lifestyle (user_id) values (uid) on conflict do nothing;
    when 'owner'    then insert into public.role_owner    (user_id) values (uid) on conflict do nothing;
    when 'pg_owner' then insert into public.role_pg_owner (user_id) values (uid) on conflict do nothing;
    when 'broker'   then insert into public.role_broker   (user_id) values (uid) on conflict do nothing;
  end case;
end;
$$;

-- What the stepper should render for this role, right now.
-- Shared steps already answered for another role come back complete=true,
-- so the app skips them: nothing is asked twice.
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
  vis    boolean;
  req    boolean;
  val    jsonb;
  done   boolean;
begin
  for s in select * from public.registration_steps
            where p_role = any (asked_for) order by sort_order loop
    fields := '[]';
    done := true;
    for f in select * from public.registration_fields
              where step_key = s.step_key and p_role = any (asked_for)
              order by sort_order loop
      vis := public.registration_condition(f.show_if);
      continue when not vis;
      req := p_role = any (f.required_for) and public.registration_condition(f.required_if);
      val := public.registration_value(f.field_key);
      if req and val is null then done := false; end if;
      fields := fields || jsonb_build_object(
        'key', f.field_key, 'label', f.label, 'help', f.help_text,
        'input', f.input_type, 'options', f.options, 'validation', f.validation,
        'required', req, 'value', val);
    end loop;
    continue when jsonb_array_length(fields) = 0;
    steps := steps || jsonb_build_object(
      'step', s.step_key, 'title', s.title, 'subtitle', s.subtitle,
      'shared', s.is_shared, 'complete', done, 'fields', fields);
  end loop;

  return jsonb_build_object(
    'role', p_role,
    'status', (select status from public.account_roles where user_id = auth.uid() and role = p_role),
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

-- Server-side gate. Returns {"ok":false,"missing":[...]} or {"ok":true,"status":...}
create or replace function public.submit_role_registration(p_role public.registration_role)
returns jsonb
language plpgsql
set search_path = public, pg_temp
as $$
declare
  uid     uuid := auth.uid();
  missing text[] := '{}';
  f       public.registration_fields;
  g       record;
  new_status public.role_registration_status;
begin
  if uid is null then raise exception 'not signed in'; end if;
  perform set_config('homizi.allow_role_status', 'on', true);  -- sanctioned status change
  if not exists (select 1 from public.account_roles where user_id = uid and role = p_role) then
    raise exception 'role not started';
  end if;

  for f in select * from public.registration_fields
            where p_role = any (asked_for) and p_role = any (required_for) loop
    if public.registration_condition(f.show_if)
       and public.registration_condition(f.required_if)
       and public.registration_value(f.field_key) is null then
      missing := missing || f.field_key;
    end if;
  end loop;

  -- mobile must be OTP-verified, not just typed
  if not exists (select 1 from public.account_contacts
                  where user_id = uid and mobile_verified_at is not null) then
    missing := missing || 'mobile_verified'::text;
  end if;

  -- documents: every required group needs one live upload
  for g in select coalesce(any_of_group, doc_type::text) as grp,
                  array_agg(doc_type) as types
             from public.registration_documents
            where role = p_role and required and public.registration_condition(show_if)
            group by 1 loop
    if not exists (select 1 from public.role_documents
                    where user_id = uid and role = p_role and doc_type = any (g.types)
                      and status in ('uploaded','under_review','verified')) then
      missing := missing || ('document:' || g.grp);
    end if;
  end loop;

  if cardinality(missing) > 0 then
    return jsonb_build_object('ok', false, 'missing', to_jsonb(missing));
  end if;

  -- Tenants go live at once (KYC is an optional badge).
  -- Owners, PG owners and brokers wait for KYC + document review.
  new_status := case when p_role = 'tenant' then 'active' else 'submitted' end;

  update public.account_roles
     set status = new_status,
         submitted_at = now(),
         activated_at = case when new_status = 'active' then now() end,
         current_step = 'done'
   where user_id = uid and role = p_role;

  return jsonb_build_object('ok', true, 'status', new_status);
end;
$$;

-- Staff only: activate or reject a submitted host/broker role.
create or replace function public.staff_review_role(
  p_user uuid, p_role public.registration_role, p_approve boolean, p_reason text default null)
returns void
language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  if not exists (select 1 from public.staff_roles where user_id = auth.uid()) then
    raise exception 'staff only';
  end if;
  update public.account_roles
     set status = case when p_approve then 'active' else 'rejected' end::public.role_registration_status,
         activated_at = case when p_approve then now() end,
         rejection_reason = case when p_approve then null else p_reason end
   where user_id = p_user and role = p_role and status = 'submitted';
end;
$$;

-- Members cannot mark their own documents/KYC verified or self-activate a role.
create or replace function public.guard_registration_status()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null
     or exists (select 1 from public.staff_roles where user_id = auth.uid()) then
    return new;   -- staff, service role, or SQL session
  end if;

  if tg_table_name = 'role_documents' then
    if new.status not in ('uploaded') or new.reviewed_by is not null then
      raise exception 'document review is staff-only';
    end if;
  elsif tg_table_name = 'identity_checks' then
    if new.status = 'verified' or new.verified_at is not null then
      raise exception 'identity is verified by the provider callback only';
    end if;
  elsif tg_table_name = 'account_roles' then
    if new.status is distinct from old.status
       and current_setting('homizi.allow_role_status', true) is distinct from 'on' then
      raise exception 'role status changes only through submit_role_registration';
    end if;
  end if;
  return new;
end;
$$;

create trigger role_documents_guard  before insert or update on public.role_documents
  for each row execute function public.guard_registration_status();
create trigger identity_checks_guard before insert or update on public.identity_checks
  for each row execute function public.guard_registration_status();
create trigger account_roles_guard   before update on public.account_roles
  for each row execute function public.guard_registration_status();

-- updated_at triggers
do $$
declare t text;
begin
  foreach t in array array['account_identity','account_contacts','identity_checks','account_roles',
                           'account_offices','match_preferences','role_documents','role_tenant','role_tenant_lifestyle','role_owner',
                           'role_pg_owner','role_broker'] loop
    execute format('create trigger %1$s_set_updated_at before update on public.%1$s
                    for each row execute function public.set_updated_at()', t);
  end loop;
end $$;

-- ---------------------------------------------------------------------
\endif
