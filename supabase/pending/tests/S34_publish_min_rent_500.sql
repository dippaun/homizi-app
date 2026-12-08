-- S34: publish check for rent under Rs 500
-- (pending 20261213160000_publish_min_rent_500.sql).
-- Runs inside a transaction after the pending migration; everything rolls back.
begin;

create temp table s34_checks (name text, ok boolean);

-- The check function itself, on a real listing that passes today.
insert into s34_checks
select 'rent 8 -> rent_too_low',
       public.listing_publish_issue(title, locality, city, 8, id) = 'rent_too_low'
  from public.properties where id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc'
union all
select 'rent 499 -> rent_too_low',
       public.listing_publish_issue(title, locality, city, 499, id) = 'rent_too_low'
  from public.properties where id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc'
union all
select 'rent 500 -> allowed',
       public.listing_publish_issue(title, locality, city, 500, id) is null
  from public.properties where id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc'
union all
select 'rent 15000 -> allowed',
       public.listing_publish_issue(title, locality, city, 15000, id) is null
  from public.properties where id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc'
union all
select 'rent 0 -> still incomplete',
       public.listing_publish_issue(title, locality, city, 0, id) = 'incomplete'
  from public.properties where id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc';

-- The publish trigger: copy that real listing as a draft with rent 8, then
-- try to publish it (as an app user would).
insert into public.properties (id, host_user_id, title, locality, city, property_type, furnishing, rent_inr, status, listed_by)
select '00000000-0000-4000-8000-000000000340'::uuid, host_user_id, title, locality, city, property_type, furnishing, 8, 'draft', listed_by
  from public.properties where id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc';
insert into public.property_photos (property_id, storage_path, photo_type, sort_order, moderation_status)
select '00000000-0000-4000-8000-000000000340'::uuid, storage_path || '#s34', photo_type, sort_order, moderation_status
  from public.property_photos where property_id = '246093c4-e7ed-4fbe-ad90-a9f035b70bdc';

do $t$
begin
  begin
    perform set_config('request.jwt.claim.role', 'authenticated', true);
    update public.properties set status = 'published'
     where id = '00000000-0000-4000-8000-000000000340'::uuid;
    insert into s34_checks values ('trigger blocks publishing rent 8', false);
  exception when check_violation then
    insert into s34_checks values ('trigger blocks publishing rent 8', true);
  end;
  perform set_config('request.jwt.claim.role', '', true);
end
$t$;

update public.properties set rent_inr = 500
 where id = '00000000-0000-4000-8000-000000000340'::uuid;
do $t$
begin
  begin
    perform set_config('request.jwt.claim.role', 'authenticated', true);
    update public.properties set status = 'published'
     where id = '00000000-0000-4000-8000-000000000340'::uuid;
    insert into s34_checks values ('trigger allows publishing rent 500',
      (select status = 'published' from public.properties where id = '00000000-0000-4000-8000-000000000340'::uuid));
  exception when others then
    insert into s34_checks values ('trigger allows publishing rent 500 (' || sqlerrm || ')', false);
  end;
  perform set_config('request.jwt.claim.role', '', true);
end
$t$;

select name, case when ok then 'PASS' else 'FAIL' end result from s34_checks;
select count(*) filter (where ok) passed, count(*) total from s34_checks;

rollback;
