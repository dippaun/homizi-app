-- tests supabase/migrations/20261219140000_listings_publish_without_documents.sql
-- An owner, PG owner or broker listing publishes with no ID or ownership
-- document. The other publish rules still hold.
begin;
create extension if not exists pgtap;
select plan(6);

select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s55_owner', 's55_owner@example.test', '+910000000551');
select tests.create_supabase_user('s55_broker', 's55_broker@example.test', '+910000000552');

insert into public.account_roles (user_id, role, status)
values
  (tests.get_supabase_uid('s55_owner'), 'owner', 'active'),
  (tests.get_supabase_uid('s55_broker'), 'broker', 'active');

create or replace function tests.s55_listing(p_host uuid, p_photos integer)
returns uuid
language plpgsql
as $$
declare
  v_id uuid := gen_random_uuid();
begin
  insert into public.properties (
    id, host_user_id, title, locality, city, property_type, furnishing,
    rent_inr
  ) values (
    v_id, p_host, '2BHK in Hadapsar', 'Hadapsar', 'Pune', 'apartment',
    (enum_range(null::public.furnishing))[1], 26000
  );
  if p_photos >= 1 then
    insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
    values (v_id, 'x/1.jpg', 0, 'living');
  end if;
  if p_photos >= 3 then
    insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
    values (v_id, 'x/2.jpg', 1, 'bedroom'), (v_id, 'x/3.jpg', 2, 'kitchen');
  end if;
  return v_id;
end;
$$;

-- listing_publish_issue reads a statement snapshot, so each listing is made
-- in its own statement first.
create temp table s55_last (id uuid);

select ok(
  position('id_document' in pg_get_functiondef('public.listing_publish_issue'::regproc)) = 0
  and position('ownership_document' in pg_get_functiondef('public.listing_publish_issue'::regproc)) = 0,
  'listing_publish_issue no longer asks for ID or ownership documents'
);

insert into s55_last select tests.s55_listing(tests.get_supabase_uid('s55_owner'), 3);
select is(
  public.listing_publish_issue('2BHK in Hadapsar', 'Hadapsar', 'Pune', 26000, (select id from s55_last)),
  null,
  'an owner listing with no documents can go live'
);

delete from s55_last;
insert into s55_last select tests.s55_listing(tests.get_supabase_uid('s55_broker'), 3);
select is(
  public.listing_publish_issue('2BHK in Hadapsar', 'Hadapsar', 'Pune', 26000, (select id from s55_last)),
  null,
  'a broker listing with no documents can go live'
);

-- The other rules are unchanged.
delete from s55_last;
insert into s55_last select tests.s55_listing(tests.get_supabase_uid('s55_owner'), 1);
select is(
  public.listing_publish_issue('2BHK in Hadapsar', 'Hadapsar', 'Pune', 26000, (select id from s55_last)),
  'photos',
  'fewer than three photos still keeps a listing off the feed'
);

delete from s55_last;
insert into s55_last select tests.s55_listing(tests.get_supabase_uid('s55_owner'), 3);
select is(
  public.listing_publish_issue('', 'Hadapsar', 'Pune', 26000, (select id from s55_last)),
  'incomplete',
  'a missing title still keeps a listing off the feed'
);

select is(
  public.listing_publish_issue('2BHK in Hadapsar', 'Hadapsar', 'Pune', 0, (select id from s55_last)),
  'incomplete',
  'a missing rent still keeps a listing off the feed'
);

select * from finish();
rollback;
