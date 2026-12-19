-- Production only: remove the fake accounts and listings that earlier
-- migrations seed, before the first real user signs up.
--
-- Applying this file changes no data. It only creates
-- private.remove_seed_data_for_production(confirm text). Grok calls that once
-- on the new production project, right after `supabase db push`:
--
--   select private.remove_seed_data_for_production('REMOVE SEED DATA FROM PRODUCTION');
--
-- On a fresh project, the migrations alone create 47 seed accounts
-- (@example.test, @seed.homizi.test, @homizi.app, test@homizi.in) and
-- 31 published demo listings with photos, roles and requirements.
--
-- It refuses to run when:
--   - the confirmation text is wrong;
--   - private.staging_secrets has a row or a staging flag is on (staging);
--   - any account exists that is not a seed account, other than the store
--     reviewers' login reviewer@homizi.in (real people are present).
-- Reference data stays: localities, registration steps, fields and documents.

create or replace function private.is_seed_email(p_email text)
returns boolean
language sql
immutable
set search_path = pg_catalog
as $$
  select coalesce(
    lower(p_email) like '%@example.test'
    or lower(p_email) like '%@seed.homizi.test'
    or lower(p_email) like '%@homizi.app'
    or lower(p_email) = 'test@homizi.in'
    or lower(p_email) ~ '^qa\+[a-z0-9-]{1,32}@homizi\.in$'
    or lower(p_email) ~ '^test[1-9][0-9]{0,3}@homizi\.in$',
    false
  );
$$;

create or replace function private.remove_seed_data_for_production(p_confirm text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, private, pg_temp
as $$
declare
  v_ids uuid[];
  v_properties integer := 0;
  v_users integer := 0;
  v_trials integer := 0;
  v_storage_removed boolean := false;
  v_fn text;
begin
  if p_confirm is distinct from 'REMOVE SEED DATA FROM PRODUCTION' then
    raise exception 'The confirmation text does not match. Nothing was removed.'
      using errcode = '22023';
  end if;

  if (to_regclass('private.staging_secrets') is not null
        and exists (select 1 from private.staging_secrets))
     or (to_regclass('public.staging_flags') is not null
        and exists (select 1 from public.staging_flags where enabled)) then
    raise exception 'This project has staging settings. Nothing was removed.'
      using errcode = '42501';
  end if;

  if exists (
    select 1
    from auth.users u
    where not private.is_seed_email(u.email)
      and coalesce(lower(u.email), '') <> 'reviewer@homizi.in'
  ) then
    raise exception 'Accounts that are not seed accounts exist. Nothing was removed.'
      using errcode = '42501';
  end if;

  select coalesce(array_agg(u.id), '{}')
  into v_ids
  from auth.users u
  where private.is_seed_email(u.email);

  if to_regclass('storage.objects') is not null and cardinality(v_ids) > 0 then
    begin
      perform set_config('storage.allow_delete_query', 'true', true);
      delete from storage.objects
      where bucket_id in ('listing-photos', 'avatars', 'profile-photos', 'inventory-photos')
        and split_part(name, '/', 1) = any (select x::text from unnest(v_ids) x);
      v_storage_removed := true;
    exception
      when insufficient_privilege or undefined_table then
        v_storage_removed := false;
    end;
  end if;

  -- Rows that point at a seed account without ON DELETE CASCADE go first.
  if to_regclass('public.agreements') is not null then
    delete from public.agreements
    where created_by = any (v_ids)
       or match_id in (
         select id from public.matches
         where participant_a = any (v_ids) or participant_b = any (v_ids)
       );
  end if;
  if to_regclass('public.payments') is not null then
    delete from public.payments
    where payee_user_id = any (v_ids)
       or match_id in (
         select id from public.matches
         where participant_a = any (v_ids) or participant_b = any (v_ids)
       );
  end if;
  if to_regclass('public.reports') is not null then
    delete from public.reports where reporter_id = any (v_ids);
  end if;
  if to_regclass('public.contact_consents') is not null then
    delete from public.contact_consents where granted_by = any (v_ids);
  end if;
  if to_regclass('public.messages') is not null then
    delete from public.messages where sender_id = any (v_ids);
  end if;
  if to_regclass('public.visit_requests') is not null then
    delete from public.visit_requests where requester_id = any (v_ids);
  end if;
  if to_regclass('public.role_documents') is not null then
    delete from public.role_documents where reviewed_by = any (v_ids);
  end if;
  if to_regclass('public.matches') is not null then
    delete from public.matches
    where participant_a = any (v_ids) or participant_b = any (v_ids);
  end if;
  if to_regclass('public.homizi_posts') is not null then
    delete from public.homizi_posts where created_by = any (v_ids);
  end if;

  delete from public.properties where host_user_id = any (v_ids);
  get diagnostics v_properties = row_count;

  delete from auth.users where id = any (v_ids);
  get diagnostics v_users = row_count;

  if to_regclass('public.trial_accounts') is not null then
    delete from public.trial_accounts;
    get diagnostics v_trials = row_count;
  end if;

  -- Staging test sign-up helpers stay in the schema but nobody can call them.
  foreach v_fn in array array[
    'public.staging_create_test_user(text)',
    'public.staging_purge_test_users(interval)',
    'public.staging_test_mobile_mailbox(text)'
  ] loop
    if to_regprocedure(v_fn) is not null then
      execute format('revoke execute on function %s from public, anon, authenticated', v_fn);
    end if;
  end loop;

  return jsonb_build_object(
    'ok', true,
    'accounts_removed', v_users,
    'listings_removed', v_properties,
    'trial_rows_removed', v_trials,
    'storage_removed', v_storage_removed
  );
end;
$$;

revoke all on function private.is_seed_email(text) from public, anon, authenticated;
revoke all on function private.remove_seed_data_for_production(text) from public, anon, authenticated;
