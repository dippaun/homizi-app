# Store checklist

Steps Deep still does outside this repository. Nothing here was applied to Supabase, Google Cloud, Play Console, or App Store Connect.

No SQL migration ships with this change. Do not run `supabase db push`. Account deletion already uses `delete_own_account`. The reviewer sign-in is the edge function `supabase/functions/reviewer-signin`, which Deep deploys after setting the secret below.

Public pages, from `lib/core/legal/store_legal_urls.dart`:

| Page | URL |
| --- | --- |
| Privacy Policy | https://homizi.in/privacy |
| Terms | https://homizi.in/terms |
| Account deletion | https://homizi.in/delete-account |

Paste the draft in `docs/legal/HOMIZI_IN.md` onto those paths. The pages must load with no sign-in. Override a URL with `--dart-define=LEGAL_PRIVACY_URL`, `LEGAL_TERMS_URL`, or `LEGAL_DELETE_ACCOUNT_URL` (https only).

Package id and bundle id are both `in.homizi.app`.

## Google Cloud

Console: https://console.cloud.google.com/apis/library and https://console.cloud.google.com/google/maps-apis/credentials

1. Enable Maps JavaScript API, Places API (New), Routes API, Geocoding API, and Distance Matrix API.
2. Create a browser key for the website. Restrict it by HTTP referrer to `https://homizi.in/*`. API restriction: the APIs above. Pass it only as `HOMIZI_MAPS_API_KEY` for the web build (`tool/build_pages_web.sh` reads that name). Do not commit it.
3. Create a mobile key for the Dart Places and Routes calls. Restrict it by API to the same list. Do not add an Android or iOS application restriction on this key: the app calls Google over HTTPS from Dart, and an application restriction rejects those calls. Pass it as `MAPS_API_KEY` or `HOMIZI_MAPS_API_KEY` at build time.
4. Optional second keys, only if you later turn on the native Maps SDK and want application restrictions:
   - Android key restricted to package `in.homizi.app` plus the SHA-1 of the upload key and the Play app-signing key. Secret name `HOMIZI_MAPS_ANDROID_KEY`. SHA-1 is on Play Console → Test and release → App integrity → App signing (https://play.google.com/console).
   - iOS key restricted to bundle id `in.homizi.app`. Secret name `HOMIZI_MAPS_IOS_KEY`.

The value is never printed. Empty keys leave Maps off.

Android reads the key into `com.google.android.geo.API_KEY` from `HOMIZI_MAPS_ANDROID_KEY`, then `MAPS_API_KEY` / `HOMIZI_MAPS_API_KEY`, then `android/maps.properties` or `android/local.properties` (both gitignored), then `--dart-define=MAPS_API_KEY`.

iOS writes the key into the built Info.plist (`MAPS_API_KEY` and `GMSApiKey`) from `HOMIZI_MAPS_IOS_KEY`, then the same env names, then the `MAPS_API_KEY` dart-define. The source plist stays empty. `tool/ios_inject_maps_key.sh` runs at the end of the iOS build.

```bash
flutter build appbundle --release --dart-define-from-file=config/prod.json --dart-define=MAPS_API_KEY=YOUR_KEY
flutter build ios --release --dart-define-from-file=config/prod.json --dart-define=MAPS_API_KEY=YOUR_KEY
```

`config/prod.json` is gitignored. Start from `config/env.prod.json.example`. `APP_ENV` must be `prod`. Leave `MAPS_API_KEY` empty in the file and pass the key with the flag or `tool/maps_dart_define.py`.

## Supabase

Staging project (do not use it for the store build): `loraalfiuklespaldotd`.

https://supabase.com/dashboard/project/loraalfiuklespaldotd

Production is a separate project. Open that project, not the staging one, for the steps below. Dashboard paths:

- Auth providers and OTP length: `https://supabase.com/dashboard/project/<prod-ref>/auth/providers`
- SMTP: Authentication → Emails → SMTP Settings
- URL configuration: Authentication → URL Configuration
- Edge function secrets: `https://supabase.com/dashboard/project/<prod-ref>/settings/functions`

Email OTP (every real account):

1. Enable the email provider. OTP length 6. Expiry at least 300 seconds.
2. Connect custom SMTP (Resend: host `smtp.resend.com`, port `465`, username `resend`). The API key stays in the dashboard.
3. Paste `supabase/templates/magic_link.html` and `supabase/templates/confirmation.html`. Subject `Your HOMIZI code`. Both show `{{ .Token }}`. Details are in `docs/EMAIL_OTP_SETUP.md`.
4. Redirect URLs include `in.homizi.app://login-callback`.
5. Compile the store build with `APP_ENV=prod`, `SUPABASE_URL`, and `SUPABASE_PUBLISHABLE_KEY` for that production project. The app then calls `signInWithOtp` and `verifyOTP`. `000000` is refused. `qa+` mailboxes are not accepted.

Phone OTP (optional for reviewers):

The sign-in screen shows a mobile number only when Auth reports the phone provider on. Staging uses Twilio Verify (`docs/AUTH_OTP.md`). For MSG91, deploy `send-sms-msg91` and set the Send SMS hook. Secrets, left empty in `config/edge.env.example`:

| Secret | Where |
| --- | --- |
| `SEND_SMS_HOOK_SECRET` | Supabase function secret, same value as the Auth hook |
| `MSG91_AUTH_KEY` | Supabase function secret |
| `MSG91_TEMPLATE_ID` | Supabase function secret |
| `MSG91_SENDER_ID` | Supabase function secret |

Reviewer account (no Indian number, no SMS, no email delivery):

1. On the production project only: `supabase secrets set REVIEWER_SIGNIN_CODE=<six digits>` using a code other than `000000`. Do not put the code in git, in the app, or in this file.
2. Deploy `supabase functions deploy reviewer-signin --project-ref <prod-ref>`.
3. Leave `REVIEWER_SIGNIN_OFF` unset. Set it to `1` to turn the function off.
4. Do not deploy a working `qa-test-signin` to production. If the function is present, set `QA_TEST_SIGNIN_OFF=1`.
5. Do not set `REVIEWER_SIGNIN_CODE` on the staging project. Staging `reviewer@homizi.in` uses the normal emailed code. Staging `qa+…@homizi.in` with `000000` is unchanged.

There is no database migration to apply for this reviewer path.

## Play Console

https://play.google.com/console

App id `in.homizi.app`.

| Field | Value |
| --- | --- |
| Privacy policy | https://homizi.in/privacy |
| Account deletion URL | https://homizi.in/delete-account |

The deletion page states the in-app steps, what the live database removes, what a backup and a payment or identity vendor do not do, and the email request to hello@homizi.in.

App access → instructions:

```
Sign in with email. Do not use a phone number.
Email: reviewer@homizi.in
Password / code: the 6-digit REVIEWER_SIGNIN_CODE set on the production Supabase project.
No text message is sent. No email is sent. 000000 will not work.
Then choose Tenant. Profile or Settings → Delete account removes the account and signs out.
```

Replace the code line with the actual six digits only inside Play Console. Data safety answers stay in `docs/store/DATA_SAFETY.md`.

## App Store Connect

https://appstoreconnect.apple.com

Bundle id `in.homizi.app`.

| Field | Value |
| --- | --- |
| Privacy Policy URL | https://homizi.in/privacy |

App Review Information → Sign-in required → use the same email and code as the Play instructions above. Notes:

```
Demo account for review. Email reviewer@homizi.in and the 6-digit code stored as the Supabase secret REVIEWER_SIGNIN_CODE. No SMS and no Indian phone number. The code is not emailed. After sign-in, open Profile or Settings to delete the account. Privacy: https://homizi.in/privacy Terms: https://homizi.in/terms Account deletion: https://homizi.in/delete-account
```

Paste the real code only in the password field of App Review Information.

## GitHub Actions secret names

Set on the GitHub mirror. Values are not printed. See `docs/release/CI.md`.

| Secret | Used for |
| --- | --- |
| `HOMIZI_MAPS_API_KEY` | Dart `MAPS_API_KEY` and the fallback native key |
| `HOMIZI_MAPS_ANDROID_KEY` | Android manifest only, when it should differ |
| `HOMIZI_MAPS_IOS_KEY` | Built iOS Info.plist only, when it should differ |
| `HOMIZI_UPLOAD_KEYSTORE_BASE64` | Play upload key |
| `HOMIZI_UPLOAD_STORE_PASSWORD` | Play upload key |
| `HOMIZI_UPLOAD_KEY_ALIAS` | Play upload key |
| `HOMIZI_UPLOAD_KEY_PASSWORD` | Play upload key |
