-- Lead stages, the 24-hour lead reminder, and the Liked you list.
begin;
create extension if not exists pgtap;
select plan(11);

select tests.create_supabase_user('s38_host');
select tests.create_supabase_user('s38_tenant');
select tests.create_supabase_user('s38_mate');

insert into public.properties (id, host_user_id, title, locality, city, property_type,
                               furnishing, rent_inr, status)
values ('38383838-3838-4838-8838-383838383801', tests.get_supabase_uid('s38_host'),
        'Kothrud 2BHK', 'Kothrud', 'Pune', 'apartment', 'furnished', 18000, 'published');

-- The tenant likes the home: a 'new' lead for the owner.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s38_tenant'), 'property',
        '38383838-3838-4838-8838-383838383801', 'like');

select is(
  (select status::text from public.owner_leads
   where person_user_id = tests.get_supabase_uid('s38_tenant')),
  'new', 'a like makes a new lead');

-- 24 hours later the owner gets one reminder, and only one.
update public.owner_leads set created_at = now() - interval '25 hours'
where person_user_id = tests.get_supabase_uid('s38_tenant');
select is(private.lead_reminders(), 1, 'one reminder for the waiting home');
select is(private.lead_reminders(), 0, 'not sent twice');
select is(
  (select count(*)::int from public.notifications
   where user_id = tests.get_supabase_uid('s38_host') and type = 'lead_reminder'),
  1, 'the owner has a lead reminder');

-- Owner likes back: a match, and a visit request moves the lead to visit_booked.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s38_host'), 'user', tests.get_supabase_uid('s38_tenant'), 'like');
insert into public.visit_requests (match_id, requester_id, property_id, proposed_slots)
select m.id, tests.get_supabase_uid('s38_tenant'), '38383838-3838-4838-8838-383838383801',
       '[{"starts_at":"2027-01-10T10:00:00Z"}]'::jsonb
from public.matches m
where tests.get_supabase_uid('s38_tenant') in (m.participant_a, m.participant_b)
limit 1;
select is(
  (select status::text from public.owner_leads
   where person_user_id = tests.get_supabase_uid('s38_tenant') and kind = 'interest'),
  'visit_booked', 'a visit request books the lead');

-- The owner moves it to agreed, then rented; a tenant cannot.
select tests.authenticate_as('s38_host');
set local role authenticated;
select is(
  (public.set_owner_lead_status(
     (select id from public.owner_leads where kind = 'interest'
      and person_user_id = tests.get_supabase_uid('s38_tenant')), 'agreed') ->> 'ok'),
  'true', 'owner marks agreed');
select is(
  (public.set_owner_lead_status(
     (select id from public.owner_leads where kind = 'interest'
      and person_user_id = tests.get_supabase_uid('s38_tenant')), 'rented') ->> 'ok'),
  'true', 'owner marks rented');
reset role;
select tests.authenticate_as('s38_tenant');
set local role authenticated;
reset role;
create temp table s38_lead as
select id from public.owner_leads
where kind = 'interest' and person_user_id = tests.get_supabase_uid('s38_tenant');
grant select on s38_lead to authenticated;
set local role authenticated;
select is(
  (public.set_owner_lead_status((select id from s38_lead), 'closed') ->> 'error'),
  'not_owner', 'only the owner moves a lead');
reset role;
select tests.clear_authentication();

-- Liked you: the mate likes the tenant; the tenant sees the mate until liking back.
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s38_mate'), 'user', tests.get_supabase_uid('s38_tenant'), 'like');
select tests.authenticate_as('s38_tenant');
set local role authenticated;
select is(
  (select count(*)::int from public.list_liked_me() where user_id = tests.get_supabase_uid('s38_mate')),
  1, 'the tenant sees who liked them');
select is(
  (select count(*)::int from public.list_liked_me() where user_id = tests.get_supabase_uid('s38_host')),
  0, 'someone already matched is not in Liked you');
reset role;
insert into public.interests (actor_user_id, target_type, target_id, action)
values (tests.get_supabase_uid('s38_tenant'), 'user', tests.get_supabase_uid('s38_mate'), 'like');
set local role authenticated;
select is(
  (select count(*)::int from public.list_liked_me()),
  0, 'liking back clears them from Liked you');
reset role;

select * from finish();
rollback;
