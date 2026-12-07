-- STAGING ONLY. A test mobile (+91 99999 999NN) signs in to the account that
-- already stored that mobile, instead of creating a second qa+phone account.
-- Read-only: it returns the login mailbox of the account holding the mobile,
-- or the usual qa+phone<10 digits>@homizi.in mailbox when no account holds it.
-- It never moves, clears or deletes a mobile or an account.

create or replace function public.staging_test_mobile_mailbox(p_mobile text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $f$
declare
  digits text := regexp_replace(coalesce(p_mobile, ''), '\D', '', 'g');
  found  text;
begin
  if length(digits) = 12 and left(digits, 2) = '91' then
    digits := substr(digits, 3);
  end if;
  if digits !~ '^99999999[0-9]{2}$' then
    raise exception 'not a staging test number' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.staging_flags
     where key = 'test_accounts_enabled' and enabled is true
  ) then
    raise exception 'Staging test accounts are off.' using errcode = '42501';
  end if;

  select lower(u.email)
    into found
    from public.account_contacts c
    join auth.users u on u.id = c.user_id
   where right(regexp_replace(coalesce(c.mobile, ''), '\D', '', 'g'), 10) = digits
     and u.email is not null
   order by c.mobile_verified_at desc nulls last, u.created_at
   limit 1;

  return coalesce(found, 'qa+phone' || digits || '@homizi.in');
end
$f$;

revoke all on function public.staging_test_mobile_mailbox(text) from public;
grant execute on function public.staging_test_mobile_mailbox(text) to anon, authenticated;
