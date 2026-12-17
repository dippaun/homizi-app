-- Sign-up asks for the profile photo again.
--
-- 20261212160000_live_e2e_fixes.sql made the "avatar" field optional for
-- every role because the app had no picker on that step ("Add a photo
-- later" with no button). The app now shows Choose photo / Camera on that
-- step, uploads to the avatars bucket and saves the address through
-- save_linked_registration_answer into account_identity.avatar_path.
--
-- Deep, 17 Dec 2026: registration should ask for the profile photo and save
-- it to the main database, and every avatar should show it. So the photo is
-- required again for tenants, owners, PG owners and brokers.
--
-- Members whose role is already active are not sent back through sign-up;
-- submit_role_registration only checks required fields when a role is
-- submitted. The selfie field stays optional.

update public.registration_fields
set required_for = '{tenant,owner,pg_owner,broker}'
where field_key = 'avatar';
