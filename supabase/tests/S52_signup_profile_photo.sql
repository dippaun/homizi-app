-- Sign-up profile photo: tests supabase/migrations/20261217200000_signup_profile_photo.sql.
-- The avatar field is asked and required for every role, is a photo input,
-- and is stored in account_identity.avatar_path. The selfie stays optional.
begin;
create extension if not exists pgtap;
select plan(5);

select is(
  (select input_type from public.registration_fields where field_key = 'avatar'),
  'photo',
  'avatar is a photo field'
);
select is(
  (select store_table || '.' || store_column
     from public.registration_fields where field_key = 'avatar'),
  'account_identity.avatar_path',
  'avatar is stored in account_identity.avatar_path'
);
select ok(
  (select '{tenant,owner,pg_owner,broker}'::public.registration_role[] <@ asked_for
     from public.registration_fields where field_key = 'avatar'),
  'avatar is asked for every role'
);
select ok(
  (select '{tenant,owner,pg_owner,broker}'::public.registration_role[] <@ required_for
     from public.registration_fields where field_key = 'avatar'),
  'avatar is required for every role'
);
select is(
  (select coalesce(cardinality(required_for), 0)
     from public.registration_fields where field_key = 'selfie'),
  0,
  'selfie stays optional'
);

select * from finish();
rollback;
