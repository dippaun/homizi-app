-- A tenant's room share publishes with no verified mobile, ID check or
-- document. Since 20261219140000 (Deep, 19 Dec 2026) owner, broker and PG
-- listings need no ID or ownership document either.
begin;
select no_plan();

-- The role and identity guards let the legacy sync write fixture rows.
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s28_tenant', 's28_tenant@example.test', '+910000000281');
select tests.create_supabase_user('s28_owner', 's28_owner@example.test', '+910000000282');
select tests.create_supabase_user('s28_dual', 's28_dual@example.test', '+910000000283');

create or replace function tests.s28_listing(p_host uuid, p_listed_by text)
returns uuid
language plpgsql
as $$
declare
  v_id uuid := gen_random_uuid();
begin
  insert into public.properties (
    id, host_user_id, title, locality, city, property_type, furnishing,
    rent_inr, listed_by
  ) values (
    v_id, p_host, 'S28 listing', 'Baner', 'Pune', 'room_in_2bhk',
    (enum_range(null::public.furnishing))[1], 15000, p_listed_by
  );
  insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
  values
    (v_id, 'x/1.jpg', 0, 'living'),
    (v_id, 'x/2.jpg', 1, 'bedroom'),
    (v_id, 'x/3.jpg', 2, 'kitchen');
  return v_id;
end;
$$;

-- listing_publish_issue reads a statement snapshot, so a listing created in
-- the same statement has no visible photos. Each listing is made first.
create temp table s28_last (id uuid);

-- Tenant who rents the flat and has the agreement's permission to share.
insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('s28_tenant'), 'tenant', 'active');
insert into public.role_tenant (user_id, place_is, agreement_permits_sharing)
values (tests.get_supabase_uid('s28_tenant'), 'rented', true);

select tests.authenticate_as('s28_tenant');
set local role authenticated;
select is(
  public.shared_room_publish_check() ->> 'ok',
  'true',
  'a tenant sharing a rented room passes the check with no mobile, ID or document'
);
reset role;

-- The agreement question is no longer asked at sign-up, so the server no
-- longer holds a room share back for it (the host flow still asks the
-- roomie to confirm it).
update public.role_tenant set agreement_permits_sharing = false
 where user_id = tests.get_supabase_uid('s28_tenant');
select tests.authenticate_as('s28_tenant');
set local role authenticated;
select ok(
  not (public.shared_room_publish_check() -> 'missing' ? 'agreement_permits_sharing'),
  'the dropped agreement answer is not required'
);
reset role;
update public.role_tenant set agreement_permits_sharing = true
 where user_id = tests.get_supabase_uid('s28_tenant');

delete from s28_last;
insert into s28_last select tests.s28_listing(tests.get_supabase_uid('s28_tenant'), 'room_sharer');
select is(
  public.listing_publish_issue(
    'S28 listing', 'Baner', 'Pune', 15000,
    (select id from s28_last)
  ),
  null,
  'a tenant room share has no ID or ownership requirement'
);

-- A tenant listing that is not marked as a room share publishes too.
delete from s28_last;
insert into s28_last select tests.s28_listing(tests.get_supabase_uid('s28_tenant'), 'host');
select is(
  public.listing_publish_issue(
    'S28 listing', 'Baner', 'Pune', 15000,
    (select id from s28_last)
  ),
  null,
  'a listing not marked room_sharer needs no ID document either'
);

-- Owner, broker and PG listings publish without documents.
insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('s28_owner'), 'owner', 'active');
delete from s28_last;
insert into s28_last select tests.s28_listing(tests.get_supabase_uid('s28_owner'), 'host');
select is(
  public.listing_publish_issue(
    'S28 listing', 'Baner', 'Pune', 15000,
    (select id from s28_last)
  ),
  null,
  'an owner listing needs no ID document'
);
delete from s28_last;
insert into s28_last select tests.s28_listing(tests.get_supabase_uid('s28_owner'), 'room_sharer');
select is(
  public.listing_publish_issue(
    'S28 listing', 'Baner', 'Pune', 15000,
    (select id from s28_last)
  ),
  null,
  'an owner listing marked room_sharer needs no document'
);

insert into public.account_roles (user_id, role, status)
values
  (tests.get_supabase_uid('s28_dual'), 'tenant', 'active'),
  (tests.get_supabase_uid('s28_dual'), 'broker', 'active');
delete from s28_last;
insert into s28_last select tests.s28_listing(tests.get_supabase_uid('s28_dual'), 'room_sharer');
select is(
  public.listing_publish_issue(
    'S28 listing', 'Baner', 'Pune', 15000,
    (select id from s28_last)
  ),
  null,
  'an account with an active broker role needs no document'
);

-- Owner with an ID but no ownership document publishes.
insert into public.identity_checks (user_id, id_document_path)
values (tests.get_supabase_uid('s28_owner'), tests.get_supabase_uid('s28_owner')::text || '/id.jpg');
delete from s28_last;
insert into s28_last select tests.s28_listing(tests.get_supabase_uid('s28_owner'), 'host');
select is(
  public.listing_publish_issue(
    'S28 listing', 'Baner', 'Pune', 15000,
    (select id from s28_last)
  ),
  null,
  'an owner with an ID needs no ownership document'
);

select * from finish();
rollback;
