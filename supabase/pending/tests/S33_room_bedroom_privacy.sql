-- S33: bedroom_privacy (pending 20261213150000_room_bedroom_privacy.sql).
-- Run inside a transaction after the pending migration; everything rolls back.
-- A private-room seeker gets Full only when the room poster answered
-- "Private bedroom"; Miss for "Shared bedroom"; Gap (neutral, left out) when
-- the post never answered. Whole homes and PG stay as today. Seekers who did
-- not ask for a private room are unchanged.
begin;
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s33_priv', 's33_priv@example.test', '+910000000331');
select tests.create_supabase_user('s33_whole', 's33_whole@example.test', '+910000000332');
select tests.create_supabase_user('s33_shared', 's33_shared@example.test', '+910000000333');
select tests.create_supabase_user('s33_host', 's33_host@example.test', '+910000000334');

insert into public.role_tenant (user_id, search_city, looking_for) values
  (tests.get_supabase_uid('s33_priv'), 'Pune', array['private_room']),
  (tests.get_supabase_uid('s33_whole'), 'Pune', array['entire_home']),
  (tests.get_supabase_uid('s33_shared'), 'Pune', array['shared_room']);

create temp table s33_ids (k text primary key, id uuid, ptype text, bp text);
insert into s33_ids values
  ('pr_private',  gen_random_uuid(), 'private_room',  'private'),
  ('pr_shared',   gen_random_uuid(), 'private_room',  'shared'),
  ('pr_none',     gen_random_uuid(), 'private_room',  null),
  ('in2_private', gen_random_uuid(), 'room_in_2bhk',  'private'),
  ('in2_shared',  gen_random_uuid(), 'room_in_2bhk',  'shared'),
  ('in2_none',    gen_random_uuid(), 'room_in_2bhk',  null),
  ('sr_shared',   gen_random_uuid(), 'shared_room',   'shared'),
  ('flat',        gen_random_uuid(), 'apartment',     null),
  ('pg',          gen_random_uuid(), 'pg',            null);

insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status, bedroom_privacy)
select id, tests.get_supabase_uid('s33_host'), 'S33 ' || k, 'Baner', 'Pune', ptype::public.property_type,
       (enum_range(null::public.furnishing))[1], 15000, 'published', bp
  from s33_ids;

create temp table s33_res as
select u.who, i.k,
       (select f ->> 'credit' from jsonb_array_elements(r.factors) f where f ->> 'key' = 'property_type') credit,
       (select f ->> 'state'  from jsonb_array_elements(r.factors) f where f ->> 'key' = 'property_type') state,
       (select f ->> 'theirs' from jsonb_array_elements(r.factors) f where f ->> 'key' = 'property_type') theirs
  from (values ('s33_priv'), ('s33_whole'), ('s33_shared')) u(who)
  cross join s33_ids i
  cross join lateral private.flat_fit_as(tests.get_supabase_uid(u.who), array[i.id]) r;

create temp table s33_checks (name text, ok boolean);
insert into s33_checks
select 'private seeker: private_room post answered private = Full',
       (select credit = '1' from s33_res where who='s33_priv' and k='pr_private')
union all select 'private seeker: private_room post answered shared = Miss',
       (select credit = '0' from s33_res where who='s33_priv' and k='pr_shared')
union all select 'private seeker: private_room post unanswered = Gap',
       (select credit is null and state = 'gap' and theirs = 'Not answered' from s33_res where who='s33_priv' and k='pr_none')
union all select 'private seeker: room in 2BHK answered private = Full',
       (select credit = '1' from s33_res where who='s33_priv' and k='in2_private')
union all select 'private seeker: room in 2BHK answered shared = Miss',
       (select credit = '0' from s33_res where who='s33_priv' and k='in2_shared')
union all select 'private seeker: room in 2BHK unanswered = Gap',
       (select credit is null and state = 'gap' from s33_res where who='s33_priv' and k='in2_none')
union all select 'private seeker: whole apartment still Miss',
       (select credit = '0' from s33_res where who='s33_priv' and k='flat')
union all select 'private seeker: PG still Miss',
       (select credit = '0' from s33_res where who='s33_priv' and k='pg')
union all select 'whole-home seeker: apartment still Full',
       (select credit = '1' from s33_res where who='s33_whole' and k='flat')
union all select 'whole-home seeker: room in 2BHK answered private still Miss',
       (select credit = '0' from s33_res where who='s33_whole' and k='in2_private')
union all select 'shared-room seeker: shared_room post still Full',
       (select credit = '1' from s33_res where who='s33_shared' and k='sr_shared')
union all select 'shared-room seeker: private_room post unanswered still Miss (unchanged)',
       (select credit = '0' from s33_res where who='s33_shared' and k='pr_none');

-- The column only accepts private / shared / null.
do $chk$
begin
  begin
    update public.properties set bedroom_privacy = 'maybe'
     where id = (select id from s33_ids where k = 'flat');
    insert into s33_checks values ('column rejects other values', false);
  exception when check_violation then
    insert into s33_checks values ('column rejects other values', true);
  end;
end
$chk$;

select name, case when ok then 'PASS' else 'FAIL' end result from s33_checks;
select count(*) filter (where ok) passed, count(*) total from s33_checks;

rollback;
