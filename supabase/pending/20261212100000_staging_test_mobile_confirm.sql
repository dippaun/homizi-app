-- STAGING ONLY. NOT APPLIED. Needs Deep's yes before anyone runs it.
--
-- Staging QA accounts sign in with the test numbers in config/staging.json
-- (+91 99999 999xx, code 123456). The app stores the number, but
-- submit_role_registration also needs account_contacts.mobile_verified_at,
-- which only definer code may set. So every staging test account stopped at
-- "Verify your mobile". This function marks a test number verified for the
-- caller only, and only for the reserved range +9199999999NN.
-- A test number held by another test account is released first, so the
-- shared test numbers never hit the "already linked" unique error.
--
-- Do not apply this to production.

create or replace function public.confirm_staging_test_mobile(p_mobile text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $f$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'sign in first' using errcode = '42501';
  end if;
  if p_mobile is null or p_mobile !~ '^\+9199999999[0-9]{2}$' then
    raise exception 'not a staging test number' using errcode = '22023';
  end if;

  update public.account_contacts
     set mobile = null, mobile_verified_at = null
   where mobile = p_mobile and user_id <> uid;

  insert into public.account_contacts as c (user_id, mobile, mobile_verified_at)
  values (uid, p_mobile, now())
  on conflict (user_id) do update
    set mobile = excluded.mobile,
        mobile_verified_at = now();
  return true;
end
$f$;

revoke all on function public.confirm_staging_test_mobile(text) from public, anon;
grant execute on function public.confirm_staging_test_mobile(text) to authenticated;
