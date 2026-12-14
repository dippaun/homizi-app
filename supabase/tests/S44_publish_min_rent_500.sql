-- S44: publish check for rent under Rs 500
-- (migration 20261213160100_publish_min_rent_500.sql, applied on 8 Dec 2026).
-- Runs inside a transaction; everything rolls back.
-- Uses its own host and listing, so it does not depend on any seeded row.
begin;
select no_plan();
select set_config('homizi.regen_sync', 'on', true);

select tests.create_supabase_user('s44_tenant', 's44_tenant@example.test', '+910000000431');

-- Room shares publish without ID/ownership documents only when the host is an
-- active tenant and not an owner, PG owner or broker.
insert into public.account_roles (user_id, role, status)
values (tests.get_supabase_uid('s44_tenant'), 'tenant', 'active');

create temp table s44_ids (id uuid);
insert into s44_ids values (gen_random_uuid());

-- A tenant room share: no ID or ownership document is needed to publish.
insert into public.properties (
  id, host_user_id, title, locality, city, property_type, furnishing,
  rent_inr, status, listed_by
)
select id, tests.get_supabase_uid('s44_tenant'), 'S44 listing', 'Baner', 'Pune',
       'room_in_2bhk', (enum_range(null::public.furnishing))[1], 15000, 'draft',
       'room_sharer'
  from s44_ids;
insert into public.property_photos (property_id, storage_path, sort_order, photo_type)
select id, p.path, p.ord, p.kind::public.photo_type
  from s44_ids,
       (values ('s44/1.jpg', 0, 'living'), ('s44/2.jpg', 1, 'bedroom'),
               ('s44/3.jpg', 2, 'kitchen')) p(path, ord, kind);

create temp table s44_checks (name text, ok boolean);

insert into s44_checks
select 'rent 8 -> rent_too_low',
       public.listing_publish_issue(title, locality, city, 8, id) = 'rent_too_low'
  from public.properties where id = (select id from s44_ids)
union all
select 'rent 499 -> rent_too_low',
       public.listing_publish_issue(title, locality, city, 499, id) = 'rent_too_low'
  from public.properties where id = (select id from s44_ids)
union all
select 'rent 500 -> allowed',
       public.listing_publish_issue(title, locality, city, 500, id) is null
  from public.properties where id = (select id from s44_ids)
union all
select 'rent 15000 -> allowed',
       public.listing_publish_issue(title, locality, city, 15000, id) is null
  from public.properties where id = (select id from s44_ids)
union all
select 'rent 0 -> still incomplete',
       public.listing_publish_issue(title, locality, city, 0, id) = 'incomplete'
  from public.properties where id = (select id from s44_ids);

-- The publish trigger: publishing the draft with rent 8 is refused.
update public.properties set rent_inr = 8 where id = (select id from s44_ids);
do $t$
begin
  begin
    perform set_config('request.jwt.claim.role', 'authenticated', true);
    update public.properties set status = 'published'
     where id = (select id from s44_ids);
    insert into s44_checks values ('trigger blocks publishing rent 8', false);
  exception when check_violation then
    insert into s44_checks values ('trigger blocks publishing rent 8', true);
  end;
  perform set_config('request.jwt.claim.role', '', true);
end
$t$;

update public.properties set rent_inr = 500 where id = (select id from s44_ids);
do $t$
begin
  begin
    perform set_config('request.jwt.claim.role', 'authenticated', true);
    update public.properties set status = 'published'
     where id = (select id from s44_ids);
    insert into s44_checks values ('trigger allows publishing rent 500',
      (select status = 'published' from public.properties where id = (select id from s44_ids)));
  exception when others then
    insert into s44_checks values ('trigger allows publishing rent 500 (' || sqlerrm || ')', false);
  end;
  perform set_config('request.jwt.claim.role', '', true);
end
$t$;

select ok(ok, name) from s44_checks;
select * from finish();

rollback;
