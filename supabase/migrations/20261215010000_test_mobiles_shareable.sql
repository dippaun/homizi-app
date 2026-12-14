-- Test mobiles +919999999901..99 may sit on more than one account.
-- Real numbers stay unique. Only this reserved range is exempt, so signing up
-- or editing the phone to a test number never says "already linked".
alter table public.account_contacts drop constraint if exists account_contacts_mobile_key;
drop index if exists public.account_contacts_mobile_key;
create unique index if not exists account_contacts_mobile_key
  on public.account_contacts (mobile)
  where mobile !~ '^\+9199999999[0-9]{2}$';
