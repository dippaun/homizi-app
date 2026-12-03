# Staging fresh testers

This path exists only on the Mumbai staging project `loraalfiuklespaldotd`. It gives the owner a brand-new empty account for each update, so onboarding can start from the role picker every time.

Production builds never call it. The migration creates the switch table and leaves it empty. The flag row is inserted only by the staging script below.

## Sign in

1. Open the staging app. Accept the terms on the welcome screen.
2. On the sign-in screen, enter a new mailbox and the code `000000`.
3. Use either shape:
   - `qa+<suffix>@homizi.in`. The suffix is 1 to 32 characters and may contain `a-z`, `0-9`, and `-`. Examples: `qa+build-1019@homizi.in`, `qa+owner-2@homizi.in`.
   - `test<N>@homizi.in`, where N is 1 to 9999 with no leading zero. Examples: `test1@homizi.in`, `test2@homizi.in`, `test9999@homizi.in`. `test5@homizi.in` is not this path. See below.
4. The app calls `staging_create_test_user` when that mailbox is missing, then signs in with `STAGING_TEST_PASSWORD` from `config/staging.json` (`REDACTED_STAGING_PASSWORD`). The SQL does not contain that password. `staging_create_test_user` reads `private.staging_secrets` where `key` is `test_password`. Set that row once by hand, with the same value the staging app was built with:

```sql
insert into private.staging_secrets (key, value)
values ('test_password', '<the same value as STAGING_TEST_PASSWORD>')
on conflict (key) do nothing;
```

A later paste does not replace an existing value. If the row is missing or blank, a new mailbox is refused. An existing mailbox is returned and its password is left as it is.
5. The account is email-confirmed. No role is chosen and no onboarding answers are stored, so the app opens the role picker.
6. The next update needs a new suffix or a new number. Signing in again with the same mailbox returns to that same account.

`000000` is not an emailed code. Any other mailbox still uses the 6-digit code from the email. `test@homizi.in` with `000000` still signs in to the shared staging mailbox and does not create a new user.

## Deterministic client test

`test5@homizi.in` with the code `000000` does not call Supabase Auth. Outside production, that pair opens an on-device demo session and then shows a confirmation on the sign-in screen. A wrong code for that mailbox still uses the emailed 6-digit code. Other `test<N>@homizi.in` addresses and `qa+` addresses keep `staging_create_test_user` and the staging password. Production ignores the client path.

No dashboard user, password, or test OTP is required for `test5@homizi.in`. `supabase/config.toml` has no email test-OTP map, and that file is not pushed to Mumbai, so a dashboard test OTP is not assumed.

## Testing demo login

This is off unless the build is compiled with `DEMO_LOGIN=true`. The gh-pages and Netlify web build reads `config/staging.json` (`tool/deploy_web.sh` and `.github/workflows/distribute.yml`). Add `"DEMO_LOGIN": "true"` there, or pass `--dart-define=DEMO_LOGIN=true`, for the testing site. Leave it off for a store build.

On that build, `demo@homizi.in` or `9979099873` (also `+919979099873`) plus `123456` does not send an email or a text, and it does not use the resend wait or the wrong-code lock. `test5@homizi.in` with `000000` is unchanged.

The same build also accepts `123456` for the seeded people in `lib/features/auth/demo_persona.dart` (Jay Mehta, Harsh Agarwal, and the other seed mailboxes that already have a profile and a listing, roommate post, seeker post, like, or chat). No email or text is sent. The screen does not offer "Create new profile" for them, and the app does not create a user. Sign-in is that existing account, so their listings, posts, likes, and chats are the ones already stored.

That sign-in does nothing on the project until the owner pastes `docs/staging_apply_DEMO_PERSONA_LOGIN.sql`. The paste is not part of `supabase db push`. It updates the password of those 45 existing mailboxes to `123456` and rolls back if the count is not 45. It does not insert anyone. It does not change `test@homizi.in` or any personal mailbox. After the paste, the Auth password API accepts `123456` for those seed addresses from any client. The app only offers the code when `DEMO_LOGIN=true`.

Three brokers can also type the phone already stored on their contact row: Meenal Deshpande `9812340011`, Farhan Qureshi `9812340022`, and Ritika Shah `9812340033`. Other seeded people have no phone on file, so they sign in with the email. Empty seed mailboxes, `qa+demo` copies whose role is still unset, and personal addresses are not accepted.

After the code is accepted the screen asks:

- **Continue previous profile** opens the last demo profile saved on this device.
- **Create new profile** starts first-login onboarding again. The same email or phone can be typed every time. The account that is opened is a new `qa+d<time>@homizi.in` mailbox, not `demo@homizi.in` itself.

When the build has a usable staging test password, that mailbox is created with the existing `staging_create_test_user` path and signed in with the staging password. No new SQL and no dashboard test-OTP row is required. When the password is still the placeholder, the session stays on the device, the same way `test5@homizi.in` does, and the alias is remembered in shared preferences. Aadhaar, selfie, and contact codes are not required for this session.

If sign-in fails for any other mailbox, the same sign-in screen offers **Continue in demo mode**. That stays on the device and does not call the project. Staging web no longer skips this screen. `config/staging.json` sets `DEMO_SKIP_LOGIN` to false.

These addresses are refused: `qa+@homizi.in`, `qa+bad_email@homizi.in`, `qa+foo@gmail.com`, a `qa+` suffix longer than 32 characters, `test@homizi.in` (the shared mailbox), `test0@homizi.in`, `test01@homizi.in`, and `test10000@homizi.in`. Production builds ignore both fresh-tester shapes, the same way they ignore `qa+`.

## Turn it on

Edge Functions are not deployed on staging. Paste `docs/staging_apply_J_1019.sql`, `docs/staging_apply_K_1019.sql`, `docs/staging_apply_L_1019.sql`, and `docs/staging_apply_M_1019.sql` in that order. Running any of them again is safe. On a database that already has the older functions, paste `docs/staging_apply_N_1020.sql`. That file installs the fixed functions and does not set the password. The M file creates:

- `public.staging_flags`, and the row `test_accounts_enabled = true`
- `public.staging_create_test_user(p_email text)`, granted to `anon`
- `public.staging_purge_test_users(older_than interval)`, not granted to `anon` or `authenticated`

The function inserts `auth.users` and `auth.identities` (bcrypt via `crypt` / `gen_salt('bf')`, `email_confirmed_at` set, `aud` and `role` `authenticated`, `instance_id`, `raw_app_meta_data` provider `email`, `identity_data` with `sub` and `email`, and `provider_id`). The M paste, the K paste, and `docs/staging_apply_N_1020.sql` each install a function that accepts a `qa+` mailbox and `test<N>@homizi.in` for N from 1 to 9999, and still refuses `test@homizi.in`. Re-running M after K does not narrow that rule. Both shapes share one limit of 50 new mailboxes per UTC day. If the mailbox already exists, it returns that user and does not count it again. `private.staging_secrets` is granted to `service_role` for select and insert. `anon` and `authenticated` cannot read it.

The function does nothing useful while the flag row is missing or false. Do not paste the staging script into production.

No service role key, secret key, or database password belongs in this repository. The throwaway mailbox password above is the only password this path uses.

## Clean up

In the SQL editor, with the flag still on:

```sql
select public.staging_purge_test_users(interval '7 days');
```

That deletes `qa+` mailboxes and `test<N>@homizi.in` mailboxes older than 7 days, including their empty profile rows. It does not delete `test@homizi.in` or any other address. A zero or negative interval is refused. Purge also refuses to run when `test_accounts_enabled` is absent or false. The M, K, and N pastes each install that purge.
