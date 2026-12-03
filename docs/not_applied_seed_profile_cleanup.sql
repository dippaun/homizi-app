-- NOT APPLIED. Do not run this against staging from the app or from CI.
--
-- Read-only check on 2026-12-03 found one seeded persona overwritten by the
-- signed-in session. auth.users a1019000-0000-4000-8000-000000000011
-- (roommate-011@example.test, Mira Shah) signed in at 2026-12-03 20:59:24 UTC.
-- Later edits landed on that same row, so every later "new profile" on that
-- session changed this persona.
--
-- Corrupted values seen then (profiles.occupation stayed the seed "Architect",
-- profiles.public_bio stayed "Looking for a flatmate in Bengaluru.", and
-- profiles.avatar_path stayed the demo_media avatar):
--
--   account_identity (updated 2026-12-03 21:01:32 UTC)
--     first_name     Priya
--     surname        Shah
--     date_of_birth  2000-09-14
--     public_name    Mira Shah          (seed display name; leave it)
--     current_city   Bengaluru          (seed city; leave it)
--     avatar_path    demo_media/avatar_01.webp
--
--   role_tenant (updated 2026-12-03 21:04:27 UTC)
--     organisation_name  JG University
--     occupation_type    self_employed
--     search_city        Bengaluru
--     about_me           Looking for a flatmate in Bengaluru.
--
-- private_contacts.date_of_birth for this user was null. profiles.first_name
-- and profiles.last_name were null. The statements below only clear the
-- fields that the live session wrote onto the seed. Review them before
-- pasting into the SQL editor. This file has not been executed.

update public.account_identity
set first_name = null,
    surname = null,
    date_of_birth = null
where user_id = 'a1019000-0000-4000-8000-000000000011'
  and first_name = 'Priya'
  and date_of_birth = date '2000-09-14';

update public.role_tenant
set organisation_name = null
where user_id = 'a1019000-0000-4000-8000-000000000011'
  and organisation_name = 'JG University';
