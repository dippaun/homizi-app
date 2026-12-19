# Copy for homizi.in

DRAFT FOR LEGAL REVIEW — not approved.

This is the text to publish on the HOMIZI website. It matches the in-app pages. It is not legal advice and it has not been reviewed by counsel. Policy version `2026-10-11-draft`.

The app and the store listings use these addresses, from `StoreLegalUrls`:

| Page | URL |
| --- | --- |
| Privacy Policy | `https://homizi.in/privacy` |
| Terms | `https://homizi.in/terms` |
| Delete account | `https://homizi.in/delete-account` |

Override one address with `--dart-define=LEGAL_PRIVACY_URL=...`, `LEGAL_TERMS_URL`, or `LEGAL_DELETE_ACCOUNT_URL`. A blank or non-https value keeps the default. Do not point the store listing at a GitHub Pages URL.

## Privacy Policy (`/privacy`)

HOMIZI is a way to look for a rental or a flatmate. This page says what the current app collects.

A build with no Supabase URL keeps data on the device. A build pointed at a Supabase project stores data in Supabase. The staging project in this repository is `loraalfiuklespaldotd`, hosted in Mumbai (ap-south-1). A production region is not approved. The client key is the public publishable key. The service-role key is not in the app.

Sentry stays off unless the build was compiled with a `SENTRY_DSN`. Product analytics can be turned off in Settings.

**Account and profile.** Sign-in uses an email address or a phone number. The app stores a display name, an occupation, and a bio if you enter them. The profile row does not store your phone number or email. Aadhaar verification and a face scan run through Digio after you consent. HOMIZI stores the result, the time, the Digio request id, and the last 4 digits. It does not store the full Aadhaar number, the document, or the face image.

**Listings and photos.** A requirement stores a city, a locality, a budget, occupancy, and a move-in date. It does not ask for gender, religion, caste, age, or a street address. A listing stores a title, city, locality, rent, deposit, furnishing, property type, and photos you choose. With Supabase connected, photos go to a private listing-photos bucket. The app can ask for a one-shot location when you tap Allow or Use my location. Those coordinates are not saved as a street address. The app does not read an advertising id.

**Matches and chat.** The app stores likes, passes, saves, matches, chat messages, and visit times. Chat refuses a phone number or an email address. You can share your own phone or email for one match. A block hides contact.

**Product analytics.** There is no third-party analytics SDK. When a Supabase project is connected, the app can write an event to that same database: app_open, listing_view, interest_sent, match_opened, or message_sent, plus your account id and at most a listing id or a match id. Phone numbers, email addresses, and names are dropped. Turn product analytics off in Settings to stop new events for that session.

**Crash reports.** Sentry stays off unless the build was compiled with a `SENTRY_DSN`. Rent payments can open a Razorpay test checkout when a test key is compiled in. Live keys are refused. The app does not include an advertising SDK.

**Deletion.** No retention period is approved. Until you delete the account, rows stay in the connected database. Steps and the request path are at `https://homizi.in/delete-account`. Deletion does not call a payment provider, an identity vendor, or a backup system.

Contact for a privacy question: hello@homizi.in.

## Terms (`/terms`)

These draft terms describe how this build of HOMIZI behaves. They are not a finished contract. No liability cap, governing law, or venue is stated here.

HOMIZI helps you look for a rental or a flatmate. An account can be a tenant, a host, or both. You are responsible for what you put in a profile, a requirement, a listing, a photo, and a chat message. Do not put a phone number, an email address, or a street address in chat.

A like can become a mutual match. Contact details stay hidden until the other person has shared them for that match. A block stops messages and contact in both directions.

Aadhaar and a face scan are verified by Digio after you consent. HOMIZI does not store the full Aadhaar number or a document. A test-mode payment does not collect money. A report is stored and a block is enforced.

When no project URL and public key are set, the app keeps data on the device. Deleting an account from Profile or Settings removes the signed-in account on the device, or on the connected database when Supabase is configured. The limits of that delete are on `https://homizi.in/delete-account`.

## Delete account (`/delete-account`)

You can delete the signed-in HOMIZI account from the app. Profile and Settings use the same control on Android, iOS, and the web app.

**Steps in the app**

1. Open HOMIZI and sign in.
2. Open Profile or Settings.
3. Tap Delete account.
4. Read the note and tick the box that says you understand it cannot be undone here.
5. Tap Delete account again.
6. The app signs you out and returns to the home screen.

**If you cannot sign in**

Email hello@homizi.in with the subject "Delete my HOMIZI account" and the email or mobile number on the account. Do not send a password or a one-time code. We delete the live account the same way the in-app control does.

**What is removed**

On a build connected to Supabase, the app removes your listing photos from the private listing-photos bucket and calls `delete_own_account`. That database function deletes the signed-in auth user and the related rows it covers, including listings, matches, reports, and interests. The profile, listings, messages, and private contact row are removed from the live database. In demo mode, with no project connected, deletion clears the account on that device only and does not update a server.

**What is kept**

The delete does not call a payment provider or an identity vendor. It does not restore or purge a production backup. Sentry stays off unless the build was compiled with a `SENTRY_DSN`, and this delete does not call Sentry. No retention period is approved, and no retention job runs afterwards. A copy that already sits in a backup is not written back into the live database by this delete.
