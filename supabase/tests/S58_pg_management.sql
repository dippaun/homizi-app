-- PG management tables: the owner manages their PG, a resident sees only
-- their own tenancy and rent, strangers see nothing.
begin;
select plan(9);

select tests.create_supabase_user('s58_owner', 's58_owner@example.test', '+910000000581');
select tests.create_supabase_user('s58_resident', 's58_resident@example.test', '+910000000582');
select tests.create_supabase_user('s58_stranger', 's58_stranger@example.test', '+910000000583');

insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status
) values (
  '58585858-5858-4585-8585-585858585801', tests.get_supabase_uid('s58_owner'),
  'Sunrise Women''s PG', 'Kharadi', 'Pune', 'pg', 'furnished', 9000, 'draft'
);

select tests.authenticate_as('s58_owner');
set local role authenticated;

insert into public.pg_rooms (id, property_id, label, sharing, rent_per_bed_inr)
values ('58585858-5858-4585-8585-585858585811', '58585858-5858-4585-8585-585858585801', 'Room 101', 2, 9000);
insert into public.pg_beds (id, room_id, label, status)
values ('58585858-5858-4585-8585-585858585821', '58585858-5858-4585-8585-585858585811', 'A', 'occupied'),
       ('58585858-5858-4585-8585-585858585822', '58585858-5858-4585-8585-585858585811', 'B', 'open');
insert into public.pg_tenancies (id, bed_id, tenant_user_id, tenant_name, move_in_on, deposit_inr)
values ('58585858-5858-4585-8585-585858585831', '58585858-5858-4585-8585-585858585821',
        tests.get_supabase_uid('s58_resident'), 'Ananya', date '2026-12-01', 18000);
insert into public.pg_rent_ledger (tenancy_id, month, amount_inr, paid_on)
values ('58585858-5858-4585-8585-585858585831', date '2026-12-01', 9000, date '2026-12-03');

select is((select count(*)::int from public.pg_beds), 2, 'the owner sees both beds');

select throws_ok(
  $$insert into public.pg_tenancies (bed_id, tenant_name, move_in_on)
    values ('58585858-5858-4585-8585-585858585821', 'Second person', date '2026-12-05')$$,
  '23505', null, 'a bed holds one current resident'
);

reset role;
select tests.authenticate_as('s58_resident');
set local role authenticated;

select is((select count(*)::int from public.pg_tenancies), 1, 'the resident sees their own tenancy');
select is((select count(*)::int from public.pg_rent_ledger), 1, 'the resident sees their own rent');
select is((select count(*)::int from public.pg_beds), 1, 'the resident sees only their own bed');

insert into public.pg_issues (property_id, title)
values ('58585858-5858-4585-8585-585858585801', 'Geyser not working');
select is((select count(*)::int from public.pg_issues), 1, 'the resident can raise and read their issue');

reset role;
select tests.authenticate_as('s58_stranger');
set local role authenticated;

select is((select count(*)::int from public.pg_rooms), 0, 'a stranger sees no rooms');
select is((select count(*)::int from public.pg_tenancies), 0, 'a stranger sees no tenancies');
select throws_ok(
  $$insert into public.pg_issues (property_id, title)
    values ('58585858-5858-4585-8585-585858585801', 'Not my PG')$$,
  '42501', null, 'a stranger cannot raise an issue'
);

reset role;
select * from finish();
rollback;
