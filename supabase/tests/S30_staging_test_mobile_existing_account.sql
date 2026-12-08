-- A test mobile resolves to the account that already stored it.
begin;
select no_plan();
select set_config('homizi.regen_sync', 'on', true);

-- Test mobiles only resolve on a project with staging test accounts on.
insert into public.staging_flags (key, enabled)
values ('test_accounts_enabled', true)
on conflict (key) do update set enabled = true;

select tests.create_supabase_user('s30_email', 'qa+s30email@homizi.in');
insert into public.account_contacts (user_id, mobile)
values (tests.get_supabase_uid('s30_email'), '+919999999998')
on conflict (user_id) do update set mobile = excluded.mobile;

select is(
  public.staging_test_mobile_mailbox('+919999999998'),
  'qa+s30email@homizi.in',
  'a test mobile stored by an email account resolves to that account'
);
select is(
  public.staging_test_mobile_mailbox('9999999997'),
  'qa+phone9999999997@homizi.in',
  'a test mobile no account holds keeps the qa+phone mailbox'
);
select throws_ok(
  $$select public.staging_test_mobile_mailbox('+919876543210')$$,
  '22023',
  'not a staging test number',
  'a real mobile is refused'
);

select * from finish();
rollback;
