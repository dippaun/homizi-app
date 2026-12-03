-- =====================================================================
-- HOMIZI · get_my_account(): everything the app needs about the
-- signed-in member, from the central tables only, in ONE call.
-- Proposed migration: 20261203120100_get_my_account.sql
--
-- Replaces the login / My profile snapshot that today reads six old
-- tables one by one (users, profiles, private_contacts, consent_records,
-- tenant_preferences, host_profiles): legend C4–C9, C127–C131, C134,
-- C137, C138.
--
-- Reads only the caller's own rows (security invoker + RLS).
-- Never returns another member's data. Never returns selfie/KYC refs.
-- =====================================================================

create or replace function public.get_my_account()
returns jsonb
language sql
stable
security invoker
set search_path = public, pg_temp
as $$
  with me as (select auth.uid() as uid)
  select case when (select uid from me) is null then null else jsonb_build_object(
    'user_id', (select uid from me),

    'identity', (
      select jsonb_build_object(
        'first_name', i.first_name, 'surname', i.surname, 'public_name', i.public_name,
        'date_of_birth', i.date_of_birth, 'gender', i.gender, 'current_city', i.current_city,
        'languages', i.languages, 'avatar_path', i.avatar_path,
        'preferred_locale', i.preferred_locale, 'show_age', i.show_age)
      from public.account_identity i where i.user_id = (select uid from me)),

    'contacts', (
      select jsonb_build_object(
        'mobile', c.mobile, 'mobile_verified', c.mobile_verified_at is not null,
        'email', c.email, 'email_verified', c.email_verified_at is not null,
        'whatsapp_opt_in', c.whatsapp_opt_in)
      from public.account_contacts c where c.user_id = (select uid from me)),

    'roles', coalesce((
      select jsonb_agg(jsonb_build_object(
               'role', r.role, 'status', r.status, 'current_step', r.current_step,
               'active', r.is_active_role, 'rejection_reason', r.rejection_reason)
             order by r.is_active_role desc, r.started_at)
      from public.account_roles r where r.user_id = (select uid from me)), '[]'::jsonb),

    -- consents still needed before the app can be used
    'missing_consents', to_jsonb(array(
      select k::text from unnest(array['terms','privacy','contact_sharing']::public.consent_kind[]) k
       where not exists (select 1 from public.account_consents a
                          where a.user_id = (select uid from me) and a.consent = k
                            and a.withdrawn_at is null))),

    'kyc_status', coalesce((select k.status::text from public.identity_checks k
                             where k.user_id = (select uid from me)), 'not_started'),

    'primary_office', (
      select jsonb_build_object('id', o.id, 'label', o.label, 'area', o.area,
                                'latitude', o.latitude, 'longitude', o.longitude,
                                'transport_mode', o.transport_mode,
                                'max_commute_minutes', o.max_commute_minutes)
      from public.account_offices o where o.user_id = (select uid from me) and o.is_primary),

    -- where the app should send this person after sign-in
    'next', case
      when not exists (select 1 from public.account_roles r where r.user_id = (select uid from me))
        then 'choose_role'
      when not exists (select 1 from public.account_roles r
                        where r.user_id = (select uid from me) and r.status in ('active','submitted'))
        then 'finish_registration'
      else 'home' end
  ) end;
$$;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function public.get_my_account() from public, anon;
    grant execute on function public.get_my_account() to authenticated;
  end if;
end $$;

comment on function public.get_my_account() is
  'One call for login, My profile and Profile hub. Central tables only.';
