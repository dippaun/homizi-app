-- =====================================================================
-- HOMIZI · Central registration, migration 3 of 4: keep old and new in step
-- Approved by Deep, 29 Nov 2026 (question card t194s1702).
--
-- Every write to a legacy profile table (from the current app, an RPC,
-- the auth triggers, staging_create_test_user, the KYC callbacks) re-runs
-- private.regen_sync_user() for that member, so the new tables always
-- hold the latest answers while both layers are in use.
--
--   * handle_new_auth_user and private.sync_auth_contact insert into
--     profiles / private_contacts, so new sign-ups and verified phone or
--     email reach account_identity / account_contacts through these
--     triggers. Their bodies are unchanged.
--   * staging_create_test_user (demo "Create new profile") goes through
--     auth.users -> handle_new_auth_user -> profiles, so it is covered too.
--   * delete_own_account deletes auth.users; public.users cascades and
--     every new table references public.users ON DELETE CASCADE.
--   * The sync never blocks the legacy write: any error becomes a WARNING.
-- =====================================================================

create or replace function private.regen_sync_trigger()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid;
begin
  if tg_op = 'DELETE' then
    v_user := old.user_id;
  else
    v_user := new.user_id;
  end if;

  begin
    if tg_op = 'DELETE' and tg_table_name = 'office_locations' then
      delete from public.account_offices where id = old.id;
    elsif tg_op = 'DELETE' and tg_table_name = 'identity_verifications' then
      -- delete_my_verification: the KYC result goes with it
      perform set_config('homizi.regen_sync', 'on', true);
      update public.identity_checks
         set status = 'not_started', method = null, provider = null, provider_ref = null,
             id_last4 = null, liveness_passed = null, name_matches = null, verified_at = null
       where user_id = old.user_id;
      perform set_config('homizi.regen_sync', 'off', true);
    end if;
    perform private.regen_sync_user(v_user);
  exception when others then
    perform set_config('homizi.regen_sync', 'off', true);
    raise warning 'homizi regen sync skipped for % (% on %): %', v_user, tg_op, tg_table_name, sqlerrm;
  end;
  return null;
end;
$$;

revoke execute on function private.regen_sync_trigger() from public, anon, authenticated;

do $$
declare t text;
begin
  foreach t in array array[
    'profiles','private_contacts','tenant_preferences','roommate_profiles','roommate_lifestyle',
    'profile_details','host_profiles','host_onboarding','host_roles','broker_profiles',
    'identity_verifications','consent_records','office_locations','priority_preferences','priority_rank'] loop
    execute format(
      'create trigger zz_regen_sync after insert or update or delete on public.%I
         for each row execute function private.regen_sync_trigger()', t);
  end loop;
end $$;
