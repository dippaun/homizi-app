-- NOT APPLIED. Do not paste this until the owner approves it.
-- This file is not in supabase/migrations, so `supabase db push` does not run it.
-- Nothing in this change was applied to loraalfiuklespaldotd.
--
-- What it does
--   Sets the sign-in password of 45 existing seed mailboxes to the same fixed
--   code the testing build already shows (123456). That code is not a new secret.
--   The app sends it only when the build is compiled with DEMO_LOGIN=true.
--
-- What it does not do
--   It does not insert auth.users, profiles, listings, posts, likes, or chats.
--   It does not change any mailbox that is missing from the list below.
--   It does not change test@homizi.in, so the existing 000000 staging login stays.
--   It does not change personal mailboxes.
--   It does not print or read private.staging_secrets.
--   If the count is not 45, the update is rolled back and nobody is changed.
--
-- After a successful paste, the Auth password API accepts 123456 for these
-- seed addresses from any client, not only a DEMO_LOGIN build. The Flutter
-- screen offers that code only when DEMO_LOGIN=true.

do $demo_persona_login$
declare
  v_code text := '123456';
  v_hash text;
  v_updated integer;
begin
  v_hash := extensions.crypt(v_code, extensions.gen_salt('bf'));

  update auth.users as u
  set encrypted_password = v_hash,
      email_confirmed_at = coalesce(u.email_confirmed_at, now()),
      updated_at = now()
  where lower(u.email) in (
      'roommate-020@example.test',
      'aditya.kulkarni@seed.homizi.test',
      'roommate-012@example.test',
      'ananya.iyer@seed.homizi.test',
      'roommate-023@example.test',
      'arjun.reddy@seed.homizi.test',
      'seed-host@example.test',
      'roommate-098@example.test',
      'dev.patel@seed.homizi.test',
      'roommate-018@example.test',
      'diya.kapoor@seed.homizi.test',
      'roommate-025@example.test',
      'farhan.qureshi@seed.homizi.test',
      'fatima.sheikh@seed.homizi.test',
      'harsh.agarwal@seed.homizi.test',
      'roommate-026@example.test',
      'roommate-099@example.test',
      'roommate-017@example.test',
      'ishita.banerjee@seed.homizi.test',
      'roommate-028@example.test',
      'roommate-013@example.test',
      'kabir.singh@seed.homizi.test',
      'lavanya.reddy@seed.homizi.test',
      'roommate-032@example.test',
      'meenal.deshpande@seed.homizi.test',
      'roommate-019@example.test',
      'meera.krishnan@seed.homizi.test',
      'roommate-011@example.test',
      'roommate-016@example.test',
      'neelam.chopra@seed.homizi.test',
      'nikhil.rao@seed.homizi.test',
      'roommate-027@example.test',
      'roommate-031@example.test',
      'roommate-029@example.test',
      'priya.nair@seed.homizi.test',
      'roommate-021@example.test',
      'roommate-022@example.test',
      'ritika.shah@seed.homizi.test',
      'rohan.mehta@seed.homizi.test',
      'roommate-014@example.test',
      'roommate-015@example.test',
      'sana.qureshi@seed.homizi.test',
      'roommate-030@example.test',
      'roommate-024@example.test',
      'vikram.joshi@seed.homizi.test'
    )
    and u.email ~* '@(seed\.homizi\.test|example\.test)$';

  get diagnostics v_updated = row_count;
  if v_updated <> 45 then
    raise exception
      'Expected 45 existing demo accounts, updated %. Nothing was kept. No account was created.',
      v_updated;
  end if;
end
$demo_persona_login$;
