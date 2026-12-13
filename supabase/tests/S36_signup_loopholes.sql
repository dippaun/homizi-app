-- Sign-up loopholes: badges, names, contact details, places, role dates.
begin;
create extension if not exists pgtap;
select plan(15);

select tests.create_supabase_user('s36_member');
select tests.create_supabase_user('s36_other');

select tests.authenticate_as('s36_member');
set local role authenticated;

-- 1. Badges cannot be ticked by the member.
update public.profiles
set identity_verified = true, selfie_verified = true,
    mobile_verified = true, email_verified = true
where user_id = auth.uid();

select is(
  (select identity_verified from public.profiles where user_id = auth.uid()),
  false, 'identity badge needs a Digio record');
select is(
  (select selfie_verified from public.profiles where user_id = auth.uid()),
  false, 'selfie badge needs a liveness record');
select is(
  (select mobile_verified from public.profiles where user_id = auth.uid()),
  false, 'phone badge needs a confirmed number');

-- 2. Names and date of birth.
select throws_ok(
  $$update public.account_identity set first_name = '9876543210' where user_id = auth.uid()$$,
  '23514', 'Use letters in your first name.', 'a phone number is not a name');
select throws_ok(
  $$update public.account_identity set public_name = 'a@b.co' where user_id = auth.uid()$$,
  '23514', 'Use letters in the name others see.', 'an email is not a name');
select lives_ok(
  $$update public.account_identity set first_name = 'Ananya', surname = 'D''Souza-Iyer', public_name = 'अनन्या' where user_id = auth.uid()$$,
  'real names in any script pass');
select throws_ok(
  $$update public.account_identity set date_of_birth = '1800-01-01' where user_id = auth.uid()$$,
  '23514', 'Check your date of birth.', 'no one is 226');

-- 3. Contact details in free text.
select throws_ok(
  $$insert into public.role_tenant (user_id, about_me) values (auth.uid(), 'Call me on 98765 43210')$$,
  '23514', null, 'about me cannot carry a mobile number');
select throws_ok(
  $$insert into public.role_tenant (user_id, about_me) values (auth.uid(), 'mail rahul.k@gmail.com')$$,
  '23514', null, 'about me cannot carry an email');
select lives_ok(
  $$insert into public.role_tenant (user_id, about_me, search_city, preferred_localities)
    values (auth.uid(), 'Product analyst, up by 7, cook on weekends. Rent budget 15000.', 'Pune', array['Kothrud','Baner'])$$,
  'normal text with a budget number passes');

-- 4. Places.
select throws_ok(
  $$update public.role_tenant set search_city = '<script>' where user_id = auth.uid()$$,
  '23514', 'Choose a city from the list.', 'junk search city refused');
select throws_ok(
  $$update public.role_tenant set preferred_localities = array['Kothrud', '{x}'] where user_id = auth.uid()$$,
  '23514', 'Choose areas from the list.', 'junk area refused');

-- 5. Role dates stay with the server.
insert into public.account_roles (user_id, role, status) values (auth.uid(), 'tenant', 'in_progress');
update public.account_roles set activated_at = now(), submitted_at = now() where user_id = auth.uid();
select is(
  (select activated_at from public.account_roles where user_id = auth.uid() and role = 'tenant'),
  null, 'member cannot stamp a role as activated');

reset role;
select tests.clear_authentication();

-- A real Digio result turns the badge on without the member writing it.
insert into public.identity_checks (user_id, method, status, liveness_passed, verified_at)
values (tests.get_supabase_uid('s36_member'), (enum_range(null::public.kyc_method))[1], 'verified', true, now());
select is(
  (select identity_verified and selfie_verified from public.profiles
   where user_id = tests.get_supabase_uid('s36_member')),
  true, 'a verified identity check sets both badges');

-- Server code with no member session is not blocked.
select lives_ok(
  $$update public.account_identity set first_name = '123' where user_id = tests.get_supabase_uid('s36_other')$$,
  'service writes are not checked');

select * from finish();
rollback;
