-- Sign-up loopholes found on 13 Dec 2026 by writing straight to the tables
-- as a signed-in member, the way a modified app could.
--
-- 1. Anyone could tick their own Verified badges: profiles.identity_verified,
--    selfie_verified, mobile_verified and email_verified were taken from the
--    client, both by a direct UPDATE and through apply_profile_verification.
--    They are now worked out on the server from the real records:
--      mobile   -> account_contacts.mobile_verified_at or auth phone confirmed
--      email    -> account_contacts.email_verified_at or auth email confirmed
--      identity -> an identity_checks row with status 'verified' (Digio)
--      selfie   -> an identity_checks row with liveness_passed
--    In production, verification_status reaches mock_verified only when all
--    four hold. Staging keeps the existing demo ID toggle.
-- 2. Names could be a phone number or an email ("9876543210", "a@b.co"), and
--    a date of birth could be 1800. Names must now be letters (any script)
--    with spaces, dots, apostrophes and hyphens; age at most 100.
-- 3. About-me texts, the organisation name and the owner bio could carry a
--    phone number or email, which skips the chat's number-sharing rule.
-- 4. The tenant search city and preferred areas took any text ("<script>").
-- 5. account_roles.activated_at, submitted_at and rejection_reason could be
--    rewritten by the member. They now keep their server values.
--
-- Rules 2 to 4 only check a value when it is written or changed, so older
-- rows with odd values can still save their other fields.
-- Staff, service role and server functions that are not acting for a
-- signed-in member are not affected.
--
-- Not applied to the hosted project until Deep says yes.

-- Shared helpers ------------------------------------------------------------

create or replace function private.member_write()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  -- A member request: the API runs it under SET ROLE authenticated. The
  -- role setting stays the same inside server (definer) functions, while
  -- current_user changes, so this also covers RPCs the member called.
  select auth.uid() is not null
     and coalesce(current_setting('role', true), '') in ('authenticated', 'anon')
     and coalesce(current_setting('homizi.regen_sync', true), '') <> 'on'
     and not exists (select 1 from public.staff_roles s where s.user_id = auth.uid());
$$;

create or replace function private.has_contact_details(p_text text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_text is not null and (
    -- an Indian mobile, with or without +91 and spaces or dashes
    p_text ~ '(^|[^0-9])(\+?91[ -]?)?[6-9]([ -]?[0-9]){9}([^0-9]|$)'
    -- an email address
    or p_text ~* '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}'
  );
$$;

create or replace function private.is_person_name(p_name text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  -- Letters in any script (with their vowel signs), spaces, . ' and -.
  select p_name is null or (
    btrim(p_name) !~ '^[ .''-]'
    and p_name !~ '[0-9@<>{}#$%^*=|\\/:;!?_+~"(),&\[\]]'
  );
$$;

create or replace function private.is_place_name(p_name text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_name is null or (
    char_length(btrim(p_name)) between 2 and 60
    and p_name !~ '[<>{}@#$%^*=|\\]'
  );
$$;

-- 1. Verified badges come from the real records -----------------------------

create or replace function private.verification_facts(
  p_user uuid,
  out mobile boolean,
  out email boolean,
  out identity boolean,
  out selfie boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    exists (select 1 from public.account_contacts c
            where c.user_id = p_user and c.mobile_verified_at is not null)
      or exists (select 1 from auth.users u
                 where u.id = p_user and nullif(u.phone, '') is not null
                   and u.phone_confirmed_at is not null),
    exists (select 1 from public.account_contacts c
            where c.user_id = p_user and c.email_verified_at is not null)
      or exists (select 1 from auth.users u
                 where u.id = p_user and nullif(u.email, '') is not null
                   and u.email_confirmed_at is not null),
    exists (select 1 from public.identity_checks i
            where i.user_id = p_user and i.status = 'verified'),
    exists (select 1 from public.identity_checks i
            where i.user_id = p_user and i.liveness_passed is true);
$$;

create or replace function private.profiles_verified_from_records()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  f record;
begin
  if not private.member_write() then
    return new;
  end if;
  f := private.verification_facts(new.user_id);
  new.mobile_verified := f.mobile;
  new.email_verified := f.email;
  new.identity_verified := f.identity;
  new.selfie_verified := f.selfie;
  -- The overall "verified" state needs all four records in production.
  -- Staging keeps its demo ID toggle (set_demo_id_badge), which is already
  -- switched off when app.environment is 'prod'.
  if new.verification_status = 'mock_verified'::public.verification_status
     and not (f.mobile and f.email and f.identity and f.selfie)
     and coalesce(current_setting('app.environment', true), '') = 'prod' then
    new.verification_status := case
      when tg_op = 'UPDATE' then old.verification_status
      else 'mock_pending'::public.verification_status
    end;
  end if;
  return new;
end;
$$;

-- When a phone, email or Digio result lands, the badges follow at once.
create or replace function private.refresh_profile_verification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  f record;
begin
  f := private.verification_facts(new.user_id);
  update public.profiles p
  set mobile_verified = f.mobile,
      email_verified = f.email,
      identity_verified = f.identity,
      selfie_verified = f.selfie
  where p.user_id = new.user_id
    and (p.mobile_verified, p.email_verified, p.identity_verified, p.selfie_verified)
        is distinct from (f.mobile, f.email, f.identity, f.selfie);
  return null;
end;
$$;

drop trigger if exists account_contacts_refresh_badges on public.account_contacts;
create trigger account_contacts_refresh_badges
  after insert or update on public.account_contacts
  for each row execute function private.refresh_profile_verification();

drop trigger if exists identity_checks_refresh_badges on public.identity_checks;
create trigger identity_checks_refresh_badges
  after insert or update on public.identity_checks
  for each row execute function private.refresh_profile_verification();

drop trigger if exists profiles_verified_from_records on public.profiles;
create trigger profiles_verified_from_records
  before insert or update on public.profiles
  for each row execute function private.profiles_verified_from_records();

-- Fix badges already claimed without a record.
update public.profiles p
set
  identity_verified = exists (
    select 1 from public.identity_checks i
    where i.user_id = p.user_id and i.status = 'verified'),
  selfie_verified = exists (
    select 1 from public.identity_checks i
    where i.user_id = p.user_id and i.liveness_passed is true)
where p.identity_verified or p.selfie_verified;


-- 2. Names and date of birth ----------------------------------------------

create or replace function private.account_identity_checks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.member_write() then
    return new;
  end if;
  if (tg_op = 'INSERT' or new.first_name is distinct from old.first_name)
     and not private.is_person_name(new.first_name) then
    raise exception 'Use letters in your first name.' using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.surname is distinct from old.surname)
     and not private.is_person_name(new.surname) then
    raise exception 'Use letters in your surname.' using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.public_name is distinct from old.public_name)
     and not private.is_person_name(new.public_name) then
    raise exception 'Use letters in the name others see.' using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.date_of_birth is distinct from old.date_of_birth)
     and new.date_of_birth is not null
     and new.date_of_birth < (current_date - interval '100 years') then
    raise exception 'Check your date of birth.' using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.languages is distinct from old.languages)
     and exists (
       select 1 from unnest(new.languages) l
       where char_length(btrim(l)) not between 2 and 30
          or l ~ '[0-9<>{}@#$%^*=|\\]')
  then
    raise exception 'Check the languages you speak.' using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists account_identity_checks on public.account_identity;
create trigger account_identity_checks
  before insert or update on public.account_identity
  for each row execute function private.account_identity_checks();

-- 3 and 4. Free text and places on the role tables ---------------------------

create or replace function private.role_tenant_checks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.member_write() then
    return new;
  end if;
  if (tg_op = 'INSERT' or new.about_me is distinct from old.about_me)
     and private.has_contact_details(new.about_me) then
    raise exception 'Keep phone numbers and emails out of About me. Share them in chat.'
      using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.organisation_name is distinct from old.organisation_name)
     and new.organisation_name is not null
     and (char_length(btrim(new.organisation_name)) > 120
          or private.has_contact_details(new.organisation_name)) then
    raise exception 'Check your organisation name.' using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.search_city is distinct from old.search_city)
     and (not private.is_place_name(new.search_city) or new.search_city ~ '[0-9]') then
    raise exception 'Choose a city from the list.' using errcode = '23514';
  end if;
  if (tg_op = 'INSERT' or new.preferred_localities is distinct from old.preferred_localities)
     and exists (
       select 1 from unnest(new.preferred_localities) a
       where not private.is_place_name(a))
  then
    raise exception 'Choose areas from the list.' using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists role_tenant_checks on public.role_tenant;
create trigger role_tenant_checks
  before insert or update on public.role_tenant
  for each row execute function private.role_tenant_checks();

create or replace function private.public_text_checks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new text;
  v_old text;
begin
  if not private.member_write() then
    return new;
  end if;
  if tg_table_name = 'role_owner' then
    v_new := new.bio;
    v_old := case when tg_op = 'UPDATE' then old.bio end;
  else
    v_new := new.public_bio;
    v_old := case when tg_op = 'UPDATE' then old.public_bio end;
  end if;
  if (tg_op = 'INSERT' or v_new is distinct from v_old)
     and private.has_contact_details(v_new) then
    raise exception 'Keep phone numbers and emails out of your bio. Share them in chat.'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

drop trigger if exists role_owner_bio_checks on public.role_owner;
create trigger role_owner_bio_checks
  before insert or update on public.role_owner
  for each row execute function private.public_text_checks();

drop trigger if exists profiles_bio_checks on public.profiles;
create trigger profiles_bio_checks
  before insert or update on public.profiles
  for each row execute function private.public_text_checks();

-- 5. Role dates stay with the server --------------------------------------

create or replace function private.account_roles_keep_server_fields()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.member_write()
     or current_setting('homizi.allow_role_status', true) = 'on' then
    return new;
  end if;
  new.activated_at := old.activated_at;
  new.submitted_at := old.submitted_at;
  new.rejection_reason := old.rejection_reason;
  new.started_at := old.started_at;
  return new;
end;
$$;

drop trigger if exists account_roles_keep_server_fields on public.account_roles;
create trigger account_roles_keep_server_fields
  before update on public.account_roles
  for each row execute function private.account_roles_keep_server_fields();

revoke all on function private.member_write() from public;
revoke all on function private.profiles_verified_from_records() from public;
revoke all on function private.refresh_profile_verification() from public;
revoke all on function private.verification_facts(uuid) from public;
revoke all on function private.account_identity_checks() from public;
revoke all on function private.role_tenant_checks() from public;
revoke all on function private.public_text_checks() from public;
revoke all on function private.account_roles_keep_server_fields() from public;
