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
-- 5. Row level security
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['account_identity','account_contacts','account_consents','identity_checks',
                           'account_roles','account_offices','match_preferences','role_documents',
                           'role_tenant','role_tenant_lifestyle','role_owner','role_pg_owner','role_broker'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy %1$s_own_select on public.%1$s for select to authenticated using (user_id = auth.uid())', t);
    execute format('create policy %1$s_own_insert on public.%1$s for insert to authenticated with check (user_id = auth.uid())', t);
    execute format('create policy %1$s_own_update on public.%1$s for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
  -- housemates: the listing's host writes; anyone signed in reads
  alter table public.shared_home_housemates enable row level security;
  create policy shh_read on public.shared_home_housemates for select to authenticated using (true);
  if to_regclass('public.properties') is not null then
    execute $p$create policy shh_host_write on public.shared_home_housemates for all to authenticated
      using (exists (select 1 from public.properties p where p.id = listing_id and p.host_user_id = auth.uid()))
      with check (exists (select 1 from public.properties p where p.id = listing_id and p.host_user_id = auth.uid()))$p$;
  end if;
  foreach t in array array['registration_steps','registration_fields','registration_documents'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy %1$s_read on public.%1$s for select to authenticated using (true)', t);
  end loop;
end $$;

-- =====================================================================
-- 5b. READ MODELS — every screen reads these, so a value typed once
--     looks the same on the profile, roommate finder, brief and listing.
--     They run as the view owner (RLS bypass) but expose only public
--     columns: never full name, DOB, phone, email, documents or selfie.
-- =====================================================================

-- The one public profile. The profile page ("how others see you"),
-- chat header, match screen and listing host block all use it.
create view private.member_profile_src as
select
  i.user_id,
  i.public_name,
  i.avatar_path,
  case when i.show_age and i.date_of_birth is not null
       then extract(year from age(i.date_of_birth))::int end           as age,
  nullif(i.gender, 'undisclosed')                                     as gender,
  i.current_city,
  i.languages,
  coalesce(k.status = 'verified', false)                              as id_verified,
  (c.mobile_verified_at is not null)                                  as mobile_verified,
  array(select r.role from public.account_roles r
         where r.user_id = i.user_id and r.status = 'active'
         order by r.role)                                             as active_roles,
  -- work: same row the commute matching uses
  t.occupation_type,
  case when t.show_organisation then t.organisation_name end          as organisation_name,
  (select o.area from public.account_offices o
    where o.user_id = i.user_id and o.is_primary and o.show_on_profile) as office_area,
  (select o.label from public.account_offices o
    where o.user_id = i.user_id and o.is_primary and o.show_on_profile) as office_label,
  coalesce(t.about_me, ow.bio)                                        as about,
  -- tenant block (null if not a tenant)
  case when t.user_id is not null then jsonb_build_object(
    'looking_for', t.looking_for, 'city', t.search_city, 'localities', t.preferred_localities,
    'bhk', t.bhk_preference, 'furnishing', t.furnishing_preference,
    'budget_min', t.budget_min_inr, 'budget_max', t.budget_max_inr,
    'move_in', t.move_in_date, 'move_in_flexibility', t.move_in_flexibility,
    'stay', t.stay_duration, 'household', t.household_type,
    'occupants', t.occupants_count, 'pets', t.pets) end                as tenant,
  -- lifestyle block: identical on profile, roommate card and room listing
  case when l.user_id is not null and l.food is not null then jsonb_build_object(
    'food', l.food, 'smoking', l.smoking, 'drinking', l.drinking,
    'sleep', l.sleep_schedule, 'cleanliness', l.cleanliness, 'guests', l.guests,
    'social', l.social_style, 'wfh', l.work_from_home, 'cooking', l.cooking,
    'hobbies', l.hobbies, 'flatmate_gender', l.flatmate_gender_pref,
    'dealbreakers', array_remove(array[
        case when l.food_dealbreaker     then 'food' end,
        case when l.smoking_dealbreaker  then 'smoking' end,
        case when l.drinking_dealbreaker then 'drinking' end,
        case when l.pets_dealbreaker     then 'pets' end], null)) end  as lifestyle,
  case when ow.user_id is not null then jsonb_build_object(
    'owner_type', ow.owner_type, 'company', ow.company_name,
    'preferred_tenants', ow.preferred_tenant_types,
    'response_time', ow.response_time, 'contact_hours', ow.contact_hours) end as owner,
  case when pg.user_id is not null then jsonb_build_object(
    'business_name', pg.business_name, 'pg_for', pg.pg_for, 'pg_count', pg.pg_count,
    'sharing', pg.sharing_types, 'meals', pg.meals_provided, 'meal_type', pg.meal_type,
    'services', pg.services, 'cities', pg.operating_cities, 'localities', pg.operating_localities,
    'rules', jsonb_build_object('gate_closes', pg.gate_closing_time, 'visitors', pg.visitors_policy,
       'notice_days', pg.notice_period_days, 'deposit_months', pg.security_deposit_months,
       'lock_in_months', pg.lock_in_months, 'smoking', pg.smoking_allowed, 'drinking', pg.drinking_allowed),
    'response_time', pg.response_time) end                            as pg_owner,
  case when b.user_id is not null then jsonb_build_object(
    'broker_type', b.broker_type, 'agency', b.agency_name, 'years', b.years_experience,
    'cities', b.operating_cities, 'localities', b.operating_localities, 'deals_in', b.deals_in,
    'fee_model', b.commission_model, 'fee_value', b.commission_value, 'fee_paid_by', b.commission_charged_to,
    'rera_number', case when b.rera_registered then b.rera_number end,
    'rera_verified', exists (select 1 from public.role_documents d where d.user_id = b.user_id
                              and d.role = 'broker' and d.doc_type = 'rera_certificate' and d.status = 'verified')) end as broker
from public.account_identity i
left join public.identity_checks       k  on k.user_id  = i.user_id
left join public.account_contacts      c  on c.user_id  = i.user_id
left join public.role_tenant           t  on t.user_id  = i.user_id
left join public.role_tenant_lifestyle l  on l.user_id  = i.user_id
left join public.role_owner            ow on ow.user_id = i.user_id
left join public.role_pg_owner         pg on pg.user_id = i.user_id
left join public.role_broker           b  on b.user_id  = i.user_id
where i.public_name is not null
  and exists (select 1 from public.account_roles r
               where r.user_id = i.user_id and r.status in ('active','submitted'));

comment on view private.member_profile_src is
  'Single public profile. Replaces reads from profiles, profile_details, host_onboarding, broker_profiles.';

-- Roommate finder. Same columns as member_profile, filtered to people who
-- opted in. Replaces roommate_profiles + roommate_lifestyle reads.
create view private.roommate_card_src as
select m.user_id, m.public_name, m.avatar_path, m.age, m.gender, m.languages,
       m.id_verified, m.occupation_type, m.organisation_name, m.office_area, m.about,
       t.search_city            as city,
       t.preferred_localities   as localities,
       t.budget_min_inr, t.budget_max_inr,
       t.move_in_date, t.move_in_flexibility, t.stay_duration,
       t.has_place_to_share,
       m.lifestyle
  from private.member_profile_src m
  join public.role_tenant t on t.user_id = m.user_id
  join public.account_roles r on r.user_id = m.user_id and r.role = 'tenant' and r.status = 'active'
 where t.discoverable_as_flatmate
   and 'flatmate' = any (t.looking_for);

-- Tenant brief that owners, PG owners and brokers see. Built live from the
-- tenant's registration answers. Replaces listing_requirements, so a
-- tenant never fills the same budget/area/move-in form twice.
create view private.tenant_brief_src as
select m.user_id, m.public_name, m.avatar_path, m.id_verified, m.occupation_type,
       m.office_area,
       t.looking_for, t.search_city as city, t.preferred_localities as localities,
       t.bhk_preference, t.furnishing_preference,
       t.budget_min_inr, t.budget_max_inr, t.max_deposit_months,
       t.move_in_date, t.move_in_flexibility, t.stay_duration,
       t.household_type, t.occupants_count, t.pets, t.vehicle,
       m.lifestyle -> 'food' as food
  from private.member_profile_src m
  join public.role_tenant t on t.user_id = m.user_id
  join public.account_roles r on r.user_id = m.user_id and r.role = 'tenant' and r.status = 'active';

-- =====================================================================
-- 5c. HOST A ROOM (tenant who already lives somewhere)
-- =====================================================================

-- Everything the room-listing wizard can pre-fill. The wizard shows these
-- as filled and editable; it does NOT ask identity, mobile, email,
-- lifestyle, flatmate gender or "about you" again.
create or replace function public.prefill_shared_room_listing()
returns jsonb
language sql stable
set search_path = public, pg_temp
as $$
  select jsonb_build_object(
    'skip_steps', to_jsonb(array_remove(array[
        case when c.mobile_verified_at is not null then 'mobile' end,
        case when c.email_verified_at  is not null then 'email' end,
        case when k.status in ('pending','verified') then 'identity' end,
        case when k.selfie_path is not null then 'selfie' end,
        case when l.food is not null then 'house_rules' end], null)),
    'host', jsonb_build_object('public_name', i.public_name, 'avatar_path', i.avatar_path,
                               'verified', coalesce(k.status = 'verified', false)),
    'city', coalesce(i.current_city, t.search_city),
    'listing_details', jsonb_build_object(
        'listing_intent',       'room',
        'gender_preference',    coalesce(l.flatmate_gender_pref, 'any'),
        'preferred_occupation', t.occupation_type,
        'non_veg_allowed',      not (l.food in ('veg','vegan','eggetarian') and l.food_dealbreaker),
        'drinking_allowed',     not l.drinking_dealbreaker,
        'smoking_allowed',      not l.smoking_dealbreaker,
        'pets_allowed',         case when t.pets <> 'none' then true else not l.pets_dealbreaker end,
        'guests_allowed',       l.guests is distinct from 'rarely',
        'flatmates_brief',      coalesce(t.about_me, ''),
        'link_flatmate_profiles', true),
    'housemates', jsonb_build_array(jsonb_build_object('position', 1, 'member_user_id', i.user_id, 'is_host', true)),
    'needs_sublet_permission', (t.place_is = 'rented'),
    'agreement_permits_sharing', t.agreement_permits_sharing)
  from public.account_identity i
  left join public.account_contacts      c on c.user_id = i.user_id
  left join public.identity_checks       k on k.user_id = i.user_id
  left join public.role_tenant           t on t.user_id = i.user_id
  left join public.role_tenant_lifestyle l on l.user_id = i.user_id
  where i.user_id = auth.uid();
$$;

-- Server check before a tenant's room listing is published.
create or replace function public.shared_room_publish_check()
returns jsonb
language plpgsql stable
set search_path = public, pg_temp
as $$
declare
  uid uuid := auth.uid();
  missing text[] := '{}';
  t public.role_tenant;
begin
  select * into t from public.role_tenant where user_id = uid;
  if not exists (select 1 from public.account_roles where user_id = uid and role = 'tenant' and status = 'active') then
    missing := missing || 'tenant_registration'::text;
  end if;
  if not exists (select 1 from public.account_contacts where user_id = uid and mobile_verified_at is not null) then
    missing := missing || 'mobile_verified'::text;
  end if;
  if not exists (select 1 from public.identity_checks where user_id = uid and status in ('pending','verified')) then
    missing := missing || 'kyc'::text;
  end if;
  if t.place_is is null then missing := missing || 'place_is'::text; end if;
  if t.place_is = 'rented' then
    if t.agreement_permits_sharing is not true then
      missing := missing || 'agreement_permits_sharing'::text;
    end if;
    if not exists (select 1 from public.role_documents where user_id = uid and role = 'tenant'
                    and doc_type = 'sublet_permission' and status in ('uploaded','under_review','verified')) then
      missing := missing || 'document:sublet_permission'::text;
    end if;
  end if;
  return jsonb_build_object('ok', cardinality(missing) = 0, 'missing', to_jsonb(missing));
end;
$$;

-- ---------------------------------------------------------------------
-- REVIEW FIX (Grok Bot, 29 Nov): no SECURITY DEFINER views.
-- Supabase flags owner-run views in an exposed schema as a security
-- error. The read models above now live in the non-exposed `private`
-- schema; the public names are security_invoker views over SECURITY
-- DEFINER row functions, so callers see exactly the same columns.
-- ---------------------------------------------------------------------
revoke all on private.member_profile_src, private.roommate_card_src, private.tenant_brief_src
  from public, anon, authenticated;

create or replace function public.member_profile_rows()
returns setof private.member_profile_src
language sql stable security definer
set search_path = public, pg_temp
as $$ select * from private.member_profile_src $$;

create or replace function public.roommate_card_rows()
returns setof private.roommate_card_src
language sql stable security definer
set search_path = public, pg_temp
as $$ select * from private.roommate_card_src $$;

create or replace function public.tenant_brief_rows()
returns setof private.tenant_brief_src
language sql stable security definer
set search_path = public, pg_temp
as $$ select * from private.tenant_brief_src $$;

create view public.member_profile with (security_invoker = true) as
  select * from public.member_profile_rows();
create view public.roommate_card with (security_invoker = true) as
  select * from public.roommate_card_rows();
create view public.tenant_brief with (security_invoker = true) as
  select * from public.tenant_brief_rows();

comment on view public.member_profile is
  'Single public profile. Replaces reads from profiles, profile_details, host_onboarding, broker_profiles.';

revoke execute on function public.member_profile_rows(), public.roommate_card_rows(), public.tenant_brief_rows()
  from public, anon;
grant execute on function public.member_profile_rows(), public.roommate_card_rows(), public.tenant_brief_rows()
  to authenticated;

-- Supabase grants: nothing here is for signed-out visitors.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on public.member_profile, public.roommate_card, public.tenant_brief from anon;
    grant select on public.member_profile, public.roommate_card, public.tenant_brief to authenticated;
    revoke execute on function public.start_role_registration(public.registration_role),
                               public.get_registration_plan(public.registration_role),
                               public.submit_role_registration(public.registration_role),
                               public.staff_review_role(uuid, public.registration_role, boolean, text)
      from anon, public;
    grant execute on function public.start_role_registration(public.registration_role),
                              public.get_registration_plan(public.registration_role),
                              public.submit_role_registration(public.registration_role),
                              public.staff_review_role(uuid, public.registration_role, boolean, text)
      to authenticated;
  end if;
end $$;

-- =====================================================================
-- 6. SEED — the question catalog
-- =====================================================================
insert into public.registration_steps (step_key, sort_order, title, subtitle, asked_for, is_shared) values
 ('account',          10, 'Your mobile',              'We send a 6-digit code',                 '{tenant,owner,pg_owner,broker}', true),
 ('consent',          20, 'Terms and privacy',        null,                                     '{tenant,owner,pg_owner,broker}', true),
 ('basic',            30, 'About you',                'Asked once, used for every role',        '{tenant,owner,pg_owner,broker}', true),
 -- tenant
 ('tenant_search',   100, 'What are you looking for?', null,                                    '{tenant}', false),
 ('tenant_budget',   110, 'Budget and move-in',        null,                                    '{tenant}', false),
 ('tenant_about',    120, 'You and your household',    null,                                    '{tenant}', false),
 ('tenant_lifestyle',130, 'Living together',           'Only because you will share a home',    '{tenant}', false),
 ('tenant_flatmate', 140, 'Flatmate profile',          null,                                    '{tenant}', false),
 -- owner
 ('owner_business',  200, 'You and your property',     null,                                    '{owner}', false),
 ('owner_prefs',     210, 'Who you want to rent to',   null,                                    '{owner}', false),
 -- pg owner
 ('pg_business',     300, 'Your PG business',          null,                                    '{pg_owner}', false),
 ('pg_operations',   310, 'Rooms, meals and services', null,                                    '{pg_owner}', false),
 ('pg_rules',        320, 'Default house rules',       'Copied into each PG you list; change per PG later', '{pg_owner}', false),
 -- broker
 ('broker_business', 400, 'Your brokerage',            null,                                    '{broker}', false),
 ('broker_coverage', 410, 'Where and what you deal in', null,                                   '{broker}', false),
 ('broker_fees',     420, 'Brokerage fee',             'Shown to tenants before they contact you', '{broker}', false),
 ('broker_rera',     430, 'RERA registration',         null,                                    '{broker}', false),
 -- verification (shared check, different requirement per role)
 ('verify',          900, 'Verify your identity',      'One check, reused for every role',     '{tenant,owner,pg_owner,broker}', true);

-- helper to keep the seed readable
create or replace function pg_temp.opts(variadic v text[]) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('value', x, 'label', initcap(replace(x, '_', ' '))))
    from unnest(v) x $$;

insert into public.registration_fields
 (field_key, step_key, sort_order, label, help_text, input_type, store_table, store_column,
  options, asked_for, required_for, show_if, required_if, validation, is_private) values

-- ── SHARED: account ─────────────────────────────────────────────────
 ('mobile','account',1,'Mobile number','Indian mobile, verified by OTP','phone','account_contacts','mobile',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,null,true),
 ('email','account',2,'Email','For receipts and agreements','email','account_contacts','email',
   null,'{tenant,owner,pg_owner,broker}','{pg_owner,broker}',null,null,null,true),
 ('whatsapp_opt_in','account',3,'Send updates on WhatsApp',null,'toggle','account_contacts','whatsapp_opt_in',
   null,'{tenant,owner,pg_owner,broker}','{}',null,null,null,true),

-- ── SHARED: consent ─────────────────────────────────────────────────
 ('consent_terms','consent',1,'I agree to the Terms',null,'consent','account_consents','terms',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,null,true),
 ('consent_privacy','consent',2,'I accept the Privacy Policy',null,'consent','account_consents','privacy',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,null,true),
 ('consent_contact','consent',3,'Share my number only after a match I accept',null,'consent','account_consents','contact_sharing',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,null,true),

-- ── SHARED: basic identity ──────────────────────────────────────────
 ('first_name','basic',1,'First name','As on your ID; never shown publicly','text','account_identity','first_name',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,'{"max":40}',true),
 ('surname','basic',2,'Surname',null,'text','account_identity','surname',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,'{"max":40}',true),
 ('public_name','basic',3,'Name on your profile','What others see, e.g. "Meera K"','text','account_identity','public_name',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,'{"min":2,"max":40}',false),
 ('date_of_birth','basic',4,'Date of birth','You must be 18 or older','date','account_identity','date_of_birth',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,'{"min_age":18}',true),
 ('gender','basic',5,'Gender','Needed for PGs and shared homes; never used to rank homes','select','account_identity','gender',
   pg_temp.opts('woman','man','non_binary','undisclosed'),'{tenant,owner,pg_owner,broker}','{tenant}',null,
   '{"field":"looking_for","any_of":["pg","flatmate","shared_room","private_room"]}',null,true),
 ('current_city','basic',6,'City you live in',null,'city','account_identity','current_city',
   null,'{tenant,owner,pg_owner,broker}','{tenant,owner,pg_owner,broker}',null,null,null,false),
 ('languages','basic',7,'Languages you speak',null,'multi_select','account_identity','languages',
   pg_temp.opts('english','hindi','marathi','gujarati','kannada','tamil','telugu','bengali','malayalam','punjabi'),
   '{tenant,owner,pg_owner,broker}','{}',null,null,'{"max_items":8}',false),
 ('show_age','basic',7,'Show my age on my profile','Your date of birth is never shown','toggle','account_identity','show_age',
   null,'{tenant,owner,pg_owner,broker}','{}',null,null,null,false),
 ('avatar','basic',8,'Profile photo','A clear face photo builds trust','photo','account_identity','avatar_path',
   null,'{tenant,owner,pg_owner,broker}','{owner,pg_owner,broker}',null,null,null,false),

-- ── TENANT: search ──────────────────────────────────────────────────
 ('looking_for','tenant_search',1,'I am looking for','Pick all that fit','multi_select','role_tenant','looking_for',
   pg_temp.opts('entire_home','private_room','shared_room','pg','flatmate'),'{tenant}','{tenant}',null,null,null,true),
 ('search_city','tenant_search',2,'City you want to live in',null,'city','role_tenant','search_city',
   null,'{tenant}','{tenant}',null,null,null,true),
 ('preferred_localities','tenant_search',3,'Preferred areas','Up to 10','locality_multi','role_tenant','preferred_localities',
   null,'{tenant}','{tenant}',null,null,'{"max_items":10}',true),
 ('bhk_preference','tenant_search',4,'Home size',null,'multi_select','role_tenant','bhk_preference',
   pg_temp.opts('1rk','1bhk','2bhk','3bhk','4bhk_plus'),'{tenant}','{tenant}',
   '{"field":"looking_for","any_of":["entire_home"]}',null,null,true),
 ('furnishing_preference','tenant_search',5,'Furnishing',null,'multi_select','role_tenant','furnishing_preference',
   pg_temp.opts('unfurnished','semi_furnished','furnished'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["entire_home","private_room"]}',null,null,true),

-- ── TENANT: budget ──────────────────────────────────────────────────
 ('budget_min','tenant_budget',1,'Minimum monthly rent (₹)',null,'money','role_tenant','budget_min_inr',
   null,'{tenant}','{}',null,null,'{"min":0}',true),
 ('budget_max','tenant_budget',2,'Maximum monthly rent (₹)',null,'money','role_tenant','budget_max_inr',
   null,'{tenant}','{tenant}',null,null,'{"min":1000,"max":1000000}',true),
 ('max_deposit_months','tenant_budget',3,'Deposit you can pay (months of rent)',null,'number','role_tenant','max_deposit_months',
   null,'{tenant}','{}','{"field":"looking_for","any_of":["entire_home","private_room","shared_room"]}',null,'{"min":0,"max":12}',true),
 ('move_in_date','tenant_budget',4,'Move-in date',null,'date','role_tenant','move_in_date',
   null,'{tenant}','{tenant}',null,null,'{"not_past":true}',true),
 ('move_in_flexibility','tenant_budget',5,'How flexible is that date?',null,'select','role_tenant','move_in_flexibility',
   pg_temp.opts('exact_date','within_15_days','within_30_days','flexible'),'{tenant}','{tenant}',null,null,null,true),
 ('stay_duration','tenant_budget',6,'How long will you stay?',null,'select','role_tenant','stay_duration',
   pg_temp.opts('under_6_months','6_to_11_months','1_to_2_years','over_2_years'),'{tenant}','{tenant}',null,null,null,true),

-- ── TENANT: about ───────────────────────────────────────────────────
 ('occupation_type','tenant_about',1,'You are a',null,'select','role_tenant','occupation_type',
   pg_temp.opts('student','working_professional','self_employed','homemaker','retired','other'),'{tenant}','{tenant}',null,null,null,false),
 ('organisation_name','tenant_about',2,'Company or college',null,'text','role_tenant','organisation_name',
   null,'{tenant}','{}','{"field":"occupation_type","any_of":["student","working_professional","self_employed"]}',null,'{"max":120}',false),
 ('show_organisation','tenant_about',3,'Show company/college on my profile',null,'toggle','role_tenant','show_organisation',
   null,'{tenant}','{}','{"field":"organisation_name","not_in":[""]}',null,null,true),
 ('office','tenant_about',4,'Office or college area','Shown on your profile and used for commute time','place','account_offices','area',
   null,'{tenant}','{}','{"field":"occupation_type","any_of":["student","working_professional","self_employed"]}',null,null,false),
 ('household_type','tenant_about',4,'Who is moving in?',null,'select','role_tenant','household_type',
   pg_temp.opts('single','couple','family','friends_group'),'{tenant}','{tenant}',null,null,null,true),
 ('occupants_count','tenant_about',5,'Number of people',null,'number','role_tenant','occupants_count',
   null,'{tenant}','{tenant}','{"field":"household_type","any_of":["family","friends_group"]}',null,'{"min":2,"max":20}',true),
 ('pets','tenant_about',6,'Pets',null,'select','role_tenant','pets',
   pg_temp.opts('none','dog','cat','other'),'{tenant}','{tenant}',null,null,null,true),
 ('vehicle','tenant_about',7,'Parking needed for',null,'select','role_tenant','vehicle',
   pg_temp.opts('none','two_wheeler','four_wheeler','both'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["entire_home","private_room","shared_room","flatmate"]}',null,null,true),
 ('about_me','tenant_about',8,'A line about you',null,'textarea','role_tenant','about_me',
   null,'{tenant}','{}',null,null,'{"max":500}',false),

-- ── TENANT: lifestyle (whole step hidden unless sharing) ────────────
 ('food','tenant_lifestyle',1,'Food',null,'select','role_tenant_lifestyle','food',
   pg_temp.opts('veg','eggetarian','non_veg','vegan','undisclosed'),'{tenant}','{tenant}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room","pg"]}',null,null,false),
 ('food_dealbreaker','tenant_lifestyle',2,'Flatmate must match my food habit',null,'toggle','role_tenant_lifestyle','food_dealbreaker',
   null,'{tenant}','{}','{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,true),
 ('smoking','tenant_lifestyle',3,'Smoking',null,'select','role_tenant_lifestyle','smoking',
   pg_temp.opts('no','occasional','yes','undisclosed'),'{tenant}','{tenant}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room","pg"]}',null,null,false),
 ('smoking_dealbreaker','tenant_lifestyle',4,'No smokers, please',null,'toggle','role_tenant_lifestyle','smoking_dealbreaker',
   null,'{tenant}','{}','{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,true),
 ('drinking','tenant_lifestyle',5,'Drinking',null,'select','role_tenant_lifestyle','drinking',
   pg_temp.opts('no','occasional','yes','undisclosed'),'{tenant}','{tenant}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room","pg"]}',null,null,false),
 ('drinking_dealbreaker','tenant_lifestyle',6,'No drinking at home, please',null,'toggle','role_tenant_lifestyle','drinking_dealbreaker',
   null,'{tenant}','{}','{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,true),
 ('pets_dealbreaker','tenant_lifestyle',6,'No pets at home, please',null,'toggle','role_tenant_lifestyle','pets_dealbreaker',
   null,'{tenant}','{}','{"all":[{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]},{"field":"pets","any_of":["none"]}]}',null,null,true),
 ('sleep_schedule','tenant_lifestyle',7,'Sleep schedule',null,'select','role_tenant_lifestyle','sleep_schedule',
   pg_temp.opts('early_riser','night_owl','flexible'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,false),
 ('cleanliness','tenant_lifestyle',8,'How tidy are you? (1–5)',null,'rating','role_tenant_lifestyle','cleanliness',
   null,'{tenant}','{}','{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,'{"min":1,"max":5}',false),
 ('guests','tenant_lifestyle',9,'Guests over',null,'select','role_tenant_lifestyle','guests',
   pg_temp.opts('frequently','occasionally','rarely'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,false),
 ('social_style','tenant_lifestyle',10,'At home you are',null,'select','role_tenant_lifestyle','social_style',
   pg_temp.opts('introvert','ambivert','extrovert'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,false),
 ('work_from_home','tenant_lifestyle',11,'Work from home',null,'select','role_tenant_lifestyle','work_from_home',
   pg_temp.opts('always','hybrid','never'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,false),
 ('cooking','tenant_lifestyle',12,'Cooking',null,'select','role_tenant_lifestyle','cooking',
   pg_temp.opts('cook_myself','shared','prefer_not'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,false),
 ('hobbies','tenant_lifestyle',13,'Hobbies','Up to 10','multi_select','role_tenant_lifestyle','hobbies',
   pg_temp.opts('music','fitness','reading','gaming','cooking','travel','movies','sports','art','yoga'),'{tenant}','{}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,'{"max_items":10}',false),
 ('flatmate_gender_pref','tenant_lifestyle',14,'Flatmate gender',null,'select','role_tenant_lifestyle','flatmate_gender_pref',
   pg_temp.opts('any','women','men','same'),'{tenant}','{tenant}',
   '{"field":"looking_for","any_of":["flatmate","shared_room","private_room"]}',null,null,true),

-- ── TENANT: flatmate profile ────────────────────────────────────────
 ('discoverable_as_flatmate','tenant_flatmate',1,'Let other seekers find me as a flatmate',null,'toggle','role_tenant','discoverable_as_flatmate',
   null,'{tenant}','{tenant}','{"field":"looking_for","any_of":["flatmate"]}',null,null,true),
 ('has_place_to_share','tenant_flatmate',2,'I already have a place and need a flatmate','You can list the room after this','toggle','role_tenant','has_place_to_share',
   null,'{tenant}','{tenant}','{"field":"looking_for","any_of":["flatmate"]}',null,null,true),
 ('place_is','tenant_flatmate',3,'That place is',null,'select','role_tenant','place_is',
   pg_temp.opts('owned','rented'),'{tenant}','{tenant}','{"field":"has_place_to_share","equals":true}',null,null,true),
 ('agreement_permits_sharing','tenant_flatmate',4,'My rental agreement or owner allows a flatmate','You will upload proof before the room goes live','toggle','role_tenant','agreement_permits_sharing',
   null,'{tenant}','{tenant}','{"field":"place_is","any_of":["rented"]}',null,null,true),

-- ── OWNER ───────────────────────────────────────────────────────────
 ('owner_type','owner_business',1,'You own as',null,'select','role_owner','owner_type',
   pg_temp.opts('individual','joint_owners','company','builder'),'{owner}','{owner}',null,null,null,true),
 ('relation_to_property','owner_business',2,'Your relation to the property',null,'select','role_owner','relation_to_property',
   pg_temp.opts('self_owned','family_owned','power_of_attorney','caretaker'),'{owner}','{owner}',null,null,null,true),
 ('owner_company_name','owner_business',3,'Company name',null,'text','role_owner','company_name',
   null,'{owner}','{owner}','{"field":"owner_type","any_of":["company","builder"]}',null,'{"max":120}',false),
 ('owner_company_reg','owner_business',4,'Company registration no. (CIN)',null,'text','role_owner','company_registration_no',
   null,'{owner}','{owner}','{"field":"owner_type","any_of":["company","builder"]}',null,'{"pattern":"^[A-Za-z0-9/-]{5,25}$"}',true),
 ('owner_gst','owner_business',5,'GSTIN (optional)',null,'text','role_owner','gst_number',
   null,'{owner}','{}','{"field":"owner_type","any_of":["company","builder"]}',null,null,true),
 ('properties_count','owner_business',6,'How many homes do you rent out?',null,'select','role_owner','properties_count',
   pg_temp.opts('1','2_to_5','6_to_20','over_20'),'{owner}','{owner}',null,null,null,true),
 ('managed_by','owner_business',7,'Who handles visits?',null,'select','role_owner','managed_by',
   pg_temp.opts('self','caretaker','broker'),'{owner}','{}',null,null,null,true),
 ('preferred_tenant_types','owner_prefs',1,'Preferred tenants',null,'multi_select','role_owner','preferred_tenant_types',
   pg_temp.opts('any','families','working_professionals','students','couples','bachelor_men','bachelor_women'),'{owner}','{owner}',null,null,null,false),
 ('owner_response_time','owner_prefs',2,'You usually reply',null,'select','role_owner','response_time',
   pg_temp.opts('within_2_hours','within_24_hours','within_2_days'),'{owner}','{owner}',null,null,null,false),
 ('contact_hours','owner_prefs',3,'Best time to reach you',null,'select','role_owner','contact_hours',
   pg_temp.opts('morning','afternoon','evening','anytime'),'{owner}','{}',null,null,null,false),
 ('owner_bio','owner_prefs',4,'A note to tenants',null,'textarea','role_owner','bio',
   null,'{owner}','{}',null,null,'{"max":280}',false),

-- ── PG OWNER ────────────────────────────────────────────────────────
 ('operator_type','pg_business',1,'You run the PG as',null,'select','role_pg_owner','operator_type',
   pg_temp.opts('individual','partnership','company'),'{pg_owner}','{pg_owner}',null,null,null,true),
 ('pg_business_name','pg_business',2,'PG / brand name','Shown to tenants','text','role_pg_owner','business_name',
   null,'{pg_owner}','{pg_owner}',null,null,'{"min":2,"max":120}',false),
 ('pg_legal_name','pg_business',3,'Registered business name',null,'text','role_pg_owner','legal_entity_name',
   null,'{pg_owner}','{pg_owner}','{"field":"operator_type","any_of":["partnership","company"]}',null,'{"max":160}',true),
 ('pg_gst','pg_business',4,'GSTIN (optional)',null,'text','role_pg_owner','gst_number',
   null,'{pg_owner}','{}',null,null,null,true),
 ('property_holding','pg_business',5,'The building is',null,'select','role_pg_owner','property_holding',
   pg_temp.opts('owned','leased','both'),'{pg_owner}','{pg_owner}',null,null,null,true),
 ('pg_count','pg_business',6,'Number of PGs',null,'number','role_pg_owner','pg_count',
   null,'{pg_owner}','{pg_owner}',null,null,'{"min":1,"max":500}',false),
 ('total_beds','pg_business',7,'Total beds across PGs',null,'number','role_pg_owner','total_beds',
   null,'{pg_owner}','{pg_owner}',null,null,'{"min":1}',false),
 ('pg_cities','pg_business',8,'Cities',null,'city_multi','role_pg_owner','operating_cities',
   null,'{pg_owner}','{pg_owner}',null,null,'{"max_items":12}',false),
 ('pg_localities','pg_business',9,'Areas',null,'locality_multi','role_pg_owner','operating_localities',
   null,'{pg_owner}','{pg_owner}',null,null,'{"max_items":40}',false),
 ('pg_for','pg_operations',1,'PG for',null,'select','role_pg_owner','pg_for',
   pg_temp.opts('boys','girls','co_living'),'{pg_owner}','{pg_owner}',null,null,null,false),
 ('sharing_types','pg_operations',2,'Sharing offered',null,'multi_select','role_pg_owner','sharing_types',
   pg_temp.opts('single','double','triple','four_plus','dormitory'),'{pg_owner}','{pg_owner}',null,null,null,false),
 ('meals_provided','pg_operations',3,'Meals',null,'select','role_pg_owner','meals_provided',
   pg_temp.opts('none','breakfast','two_meals','three_meals'),'{pg_owner}','{pg_owner}',null,null,null,false),
 ('meal_type','pg_operations',4,'Food served',null,'select','role_pg_owner','meal_type',
   pg_temp.opts('veg','non_veg','both'),'{pg_owner}','{pg_owner}','{"field":"meals_provided","not_in":["none"]}',null,null,false),
 ('pg_services','pg_operations',5,'Included services',null,'multi_select','role_pg_owner','services',
   pg_temp.opts('wifi','housekeeping','laundry','power_backup','ac','hot_water','cctv','warden','biometric_entry','parking','gym','tv','fridge','ro_water'),
   '{pg_owner}','{pg_owner}',null,null,null,false),
 ('manager_name','pg_operations',6,'On-site manager name','Leave blank if you manage it','text','role_pg_owner','manager_name',
   null,'{pg_owner}','{}',null,null,'{"max":80}',true),
 ('manager_mobile','pg_operations',7,'Manager mobile',null,'phone','role_pg_owner','manager_mobile',
   null,'{pg_owner}','{}',null,null,null,true),
 ('gate_closing_time','pg_rules',1,'Gate closes at','Leave blank for no curfew','time','role_pg_owner','gate_closing_time',
   null,'{pg_owner}','{}',null,null,null,false),
 ('visitors_policy','pg_rules',2,'Visitors',null,'select','role_pg_owner','visitors_policy',
   pg_temp.opts('not_allowed','common_area_daytime','allowed'),'{pg_owner}','{pg_owner}',null,null,null,false),
 ('notice_period_days','pg_rules',3,'Notice period (days)',null,'number','role_pg_owner','notice_period_days',
   null,'{pg_owner}','{pg_owner}',null,null,'{"min":0,"max":90}',false),
 ('security_deposit_months','pg_rules',4,'Security deposit (months)',null,'number','role_pg_owner','security_deposit_months',
   null,'{pg_owner}','{pg_owner}',null,null,'{"min":0,"max":6}',false),
 ('lock_in_months','pg_rules',5,'Lock-in (months)',null,'number','role_pg_owner','lock_in_months',
   null,'{pg_owner}','{}',null,null,'{"min":0,"max":12}',false),
 ('pg_smoking_allowed','pg_rules',6,'Smoking allowed',null,'toggle','role_pg_owner','smoking_allowed',
   null,'{pg_owner}','{pg_owner}',null,null,null,false),
 ('pg_drinking_allowed','pg_rules',7,'Drinking allowed',null,'toggle','role_pg_owner','drinking_allowed',
   null,'{pg_owner}','{pg_owner}',null,null,null,false),
 ('preferred_residents','pg_rules',8,'Best suited for',null,'select','role_pg_owner','preferred_residents',
   pg_temp.opts('students','working_professionals','both'),'{pg_owner}','{pg_owner}',null,null,null,false),
 ('pg_response_time','pg_rules',9,'You usually reply',null,'select','role_pg_owner','response_time',
   pg_temp.opts('within_2_hours','within_24_hours','within_2_days'),'{pg_owner}','{pg_owner}',null,null,null,false),

-- ── BROKER ──────────────────────────────────────────────────────────
 ('broker_type','broker_business',1,'You work as',null,'select','role_broker','broker_type',
   pg_temp.opts('individual','agency'),'{broker}','{broker}',null,null,null,false),
 ('agency_name','broker_business',2,'Agency name',null,'text','role_broker','agency_name',
   null,'{broker}','{broker}','{"field":"broker_type","any_of":["agency"]}',null,'{"max":120}',false),
 ('office_address','broker_business',3,'Office address',null,'textarea','role_broker','office_address',
   null,'{broker}','{broker}','{"field":"broker_type","any_of":["agency"]}',null,'{"max":300}',true),
 ('years_experience','broker_business',4,'Years in real estate',null,'number','role_broker','years_experience',
   null,'{broker}','{broker}',null,null,'{"min":0,"max":60}',false),
 ('team_size','broker_business',5,'Team size',null,'number','role_broker','team_size',
   null,'{broker}','{}','{"field":"broker_type","any_of":["agency"]}',null,'{"min":1}',false),
 ('broker_gst','broker_business',6,'GSTIN (optional)',null,'text','role_broker','gst_number',
   null,'{broker}','{}',null,null,null,true),
 ('broker_website','broker_business',7,'Website (optional)',null,'text','role_broker','website',
   null,'{broker}','{}',null,null,null,false),
 ('broker_cities','broker_coverage',1,'Cities you cover',null,'city_multi','role_broker','operating_cities',
   null,'{broker}','{broker}',null,null,'{"max_items":12}',false),
 ('broker_localities','broker_coverage',2,'Areas you cover','Up to 24','locality_multi','role_broker','operating_localities',
   null,'{broker}','{broker}',null,null,'{"max_items":24}',false),
 ('deals_in','broker_coverage',3,'You deal in',null,'multi_select','role_broker','deals_in',
   pg_temp.opts('residential_rent','pg','flatmates','commercial_rent','resale','new_projects'),'{broker}','{broker}',null,null,null,false),
 ('commission_model','broker_fees',1,'How you charge',null,'select','role_broker','commission_model',
   pg_temp.opts('no_fee','fixed_amount','percent_of_rent','days_of_rent','one_month_rent'),'{broker}','{broker}',null,null,null,false),
 ('commission_value','broker_fees',2,'Amount',
   'Rupees, percent, or days, depending on the method','number','role_broker','commission_value',
   null,'{broker}','{broker}','{"field":"commission_model","any_of":["fixed_amount","percent_of_rent","days_of_rent"]}',null,'{"min":0}',false),
 ('commission_charged_to','broker_fees',3,'Fee is paid by',null,'select','role_broker','commission_charged_to',
   pg_temp.opts('tenant','owner','both'),'{broker}','{broker}','{"field":"commission_model","not_in":["no_fee"]}',null,null,false),
 ('rera_registered','broker_rera',1,'Are you RERA registered?',null,'toggle','role_broker','rera_registered',
   null,'{broker}','{broker}',null,null,null,false),
 ('rera_number','broker_rera',2,'RERA number','e.g. PRM/KA/RERA/1251/446/AG/171018/000441','text','role_broker','rera_number',
   null,'{broker}','{broker}','{"field":"rera_registered","equals":true}',null,'{"pattern":"^[A-Za-z0-9/-]{5,40}$"}',false),
 ('rera_state','broker_rera',3,'RERA state',null,'select','role_broker','rera_state',
   pg_temp.opts('maharashtra','karnataka','gujarat','telangana','tamil_nadu','delhi','haryana','uttar_pradesh','west_bengal','other'),
   '{broker}','{broker}','{"field":"rera_registered","equals":true}',null,null,false),
 ('rera_valid_till','broker_rera',4,'Valid till',null,'date','role_broker','rera_valid_till',
   null,'{broker}','{broker}','{"field":"rera_registered","equals":true}',null,'{"not_past":true}',false),

-- ── SHARED: verification ────────────────────────────────────────────
 ('kyc','verify',1,'Verify with DigiLocker or Aadhaar OTP','We keep only the last 4 digits and a pass/fail result','kyc','identity_checks','status',
   null,'{tenant,owner,pg_owner,broker}','{owner,pg_owner,broker}',null,null,null,true),
 ('consent_kyc','verify',2,'I consent to identity verification',null,'consent','account_consents','kyc_processing',
   null,'{tenant,owner,pg_owner,broker}','{owner,pg_owner,broker}',null,null,null,true),
 ('selfie','verify',3,'Live selfie','Matched to your ID; never shown','photo','identity_checks','selfie_path',
   null,'{tenant,owner,pg_owner,broker}','{owner,pg_owner,broker}',null,null,null,true);

insert into public.registration_documents (role, doc_type, required, any_of_group, show_if, label, accepted) values
 -- tenant who shares a rented flat (needed before the room goes live, not to register)
 ('tenant','sublet_permission',         false, null,
   '{"all":[{"field":"has_place_to_share","equals":true},{"field":"place_is","any_of":["rented"]}]}',
   'Owner''s permission to take a flatmate', 'Rental agreement clause or a signed note from the owner'),
 -- owner
 ('owner','ownership_proof',            true,  null, null,
   'Proof you own the home', 'Sale deed, property-tax receipt, or electricity bill in your name'),
 ('owner','power_of_attorney',          true,  null, '{"field":"relation_to_property","any_of":["power_of_attorney"]}',
   'Power of attorney', null),
 ('owner','owner_authorization_letter', true,  null, '{"field":"relation_to_property","any_of":["caretaker","family_owned"]}',
   'Letter from the owner allowing you to rent it out', null),
 ('owner','company_registration',       true,  null, '{"field":"owner_type","any_of":["company","builder"]}',
   'Company registration', 'Certificate of incorporation'),
 ('owner','gst_certificate',            false, null, null, 'GST certificate', 'Only if you added a GSTIN'),
 -- pg owner
 ('pg_owner','ownership_proof',         true,  'right_to_operate', null,
   'Building ownership proof', 'Needed if you own the building'),
 ('pg_owner','lease_agreement',         true,  'right_to_operate', null,
   'Lease that allows running a PG', 'Needed if the building is leased'),
 ('pg_owner','company_registration',    true,  null, '{"field":"operator_type","any_of":["partnership","company"]}',
   'Partnership deed or company registration', null),
 ('pg_owner','trade_licence',           false, null, null, 'Trade / shop licence', null),
 ('pg_owner','police_verification',     false, null, null, 'Police verification of the PG', null),
 ('pg_owner','fire_noc',                false, null, null, 'Fire NOC', null),
 ('pg_owner','fssai_licence',           false, null, '{"field":"meals_provided","not_in":["none"]}', 'FSSAI food licence', null),
 -- broker
 ('broker','rera_certificate',          true,  null, '{"field":"rera_registered","equals":true}', 'RERA certificate', null),
 ('broker','agency_id_card',            false, null, null, 'Visiting card or agency ID', null),
 ('broker','company_registration',      false, null, '{"field":"broker_type","any_of":["agency"]}', 'Agency registration', null);

-- (commit; removed: apply_migration runs the file in one transaction)


-- =====================================================================
-- 7. REVIEW FIXES (Grok Bot, 29 Nov) — RLS, grants, guards
-- =====================================================================

-- 7a. Signed-out visitors get nothing from the new tables.
revoke all on
  public.account_identity, public.account_contacts, public.account_consents, public.identity_checks,
  public.account_roles, public.role_documents, public.role_tenant, public.role_tenant_lifestyle,
  public.role_owner, public.role_pg_owner, public.role_broker, public.account_offices,
  public.match_preferences, public.shared_home_housemates,
  public.registration_steps, public.registration_fields, public.registration_documents
  from anon;

-- The question catalog is read-only for members (staff edit via SQL).
revoke insert, update, delete, truncate on
  public.registration_steps, public.registration_fields, public.registration_documents
  from authenticated;

-- 7b. Engine helpers: signed-in members only.
revoke execute on function
  public.registration_value(text), public.registration_condition(jsonb),
  public.prefill_shared_room_listing(), public.shared_room_publish_check()
  from public, anon;
grant execute on function
  public.registration_value(text), public.registration_condition(jsonb),
  public.prefill_shared_room_listing(), public.shared_room_publish_check()
  to authenticated;
revoke execute on function public.guard_registration_status() from public, anon, authenticated;

-- 7c. Stronger guard:
--   * a member cannot INSERT a role row that is already active/submitted
--     (the original guard only covered UPDATE);
--   * a member cannot write provider-only KYC fields;
--   * the old-to-new sync (migration 3) sets homizi.regen_sync = on.
create or replace function public.guard_registration_status()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null
     or current_setting('homizi.regen_sync', true) = 'on'
     or exists (select 1 from public.staff_roles where user_id = auth.uid()) then
    return new;   -- staff, service role, SQL session or the legacy sync
  end if;

  if tg_table_name = 'role_documents' then
    if new.status not in ('uploaded') or new.reviewed_by is not null or new.reviewed_at is not null then
      raise exception 'document review is staff-only';
    end if;
  elsif tg_table_name = 'identity_checks' then
    if new.status = 'verified' or new.verified_at is not null then
      raise exception 'identity is verified by the provider callback only';
    end if;
    if tg_op = 'INSERT' then
      if new.name_matches is not null or new.liveness_passed is not null
         or new.provider_ref is not null or new.id_last4 is not null then
        raise exception 'identity results are written by the provider callback only';
      end if;
    elsif new.name_matches is distinct from old.name_matches
       or new.liveness_passed is distinct from old.liveness_passed
       or new.provider_ref is distinct from old.provider_ref
       or new.id_last4 is distinct from old.id_last4 then
      raise exception 'identity results are written by the provider callback only';
    end if;
  elsif tg_table_name = 'account_roles' then
    if tg_op = 'INSERT' then
      if new.status <> 'in_progress' or new.activated_at is not null or new.submitted_at is not null then
        raise exception 'a new role starts in_progress';
      end if;
    elsif new.status is distinct from old.status
       and current_setting('homizi.allow_role_status', true) is distinct from 'on' then
      raise exception 'role status changes only through submit_role_registration';
    end if;
  end if;
  return new;
end;
$$;

create trigger account_roles_guard_insert before insert on public.account_roles
  for each row execute function public.guard_registration_status();

-- =====================================================================
-- Old → new mapping (for the backfill migration, run after review)
--   profiles.display_name                   → account_identity.public_name
--   profiles.occupation                     → role_tenant.occupation_type / organisation_name
--   profiles.avatar_path                    → account_identity.avatar_path
--   private_contacts.*                      → account_contacts.* (+ date_of_birth → account_identity)
--   host_onboarding.legal_full_name         → account_identity.first_name + surname
--   host_onboarding.public_nickname         → account_identity.public_name
--   host_onboarding.bio/response_time/...   → role_owner.*
--   host_profiles.host_category = owner     → account_roles(role=owner) + role_owner
--   host_profiles.host_category = broker    → account_roles(role=broker)
--   host_roles / profile_details.roles      → account_roles
--   host_authorizations                     → role_documents.status
--   broker_profiles.*                       → role_broker.* (full_name, phone dropped: already shared)
--   tenant_preferences.*                    → role_tenant.*
--   roommate_profiles.* (budget, localities)→ role_tenant.*
--   roommate_profiles / roommate_lifestyle / profile_details lifestyle → role_tenant_lifestyle
--   property_partner_applications           → role_owner / role_broker + role_documents
--   identity_verifications                  → identity_checks
--   consent_records                         → account_consents
--   v2 single-source moves:
--   match_office, office_locations, match_commute_setting → account_offices
--   priority_preferences, priority_rank, match_priority   → match_preferences (factor order only)
--   priority_preferences.prefs (budget/area copies)       → dropped; read role_tenant
--   listing_requirements                    → view tenant_brief (table retired)
--   roommate_profiles / roommate_lifestyle reads → view roommate_card
--   profiles / profile_details reads (profile page) → view member_profile
--   shared_home_details.housemates jsonb    → shared_home_housemates (linked members)
--   shared_home_join_requests.requester_first_name → dropped; read member_profile.public_name
--   property_listing_details.flatmates_brief/gender_preference/*_allowed for rooms
--                                           → pre-filled by prefill_shared_room_listing()
--   host_onboarding.agreement_permits_share → role_tenant.agreement_permits_sharing
--   host_authorizations(tenant_permission)  → role_documents(sublet_permission)
-- =====================================================================
