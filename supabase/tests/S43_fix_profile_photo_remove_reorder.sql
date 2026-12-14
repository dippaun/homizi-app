-- S43 (was S35 in pending/tests): remove and reorder profile photos
-- (migration 20261214200000_fix_profile_photo_remove_reorder.sql).
-- Runs inside a transaction after the pending migration; everything rolls back.
begin;
select no_plan();

create temp table s35_checks (name text, ok boolean);

select tests.create_supabase_user('s35_a', 's35_a@example.test', '+910000000351');
select tests.create_supabase_user('s35_b', 's35_b@example.test', '+910000000352');

-- Six photos for A, two for B (B must never change).
insert into public.profile_photos (user_id, position, storage_path)
select tests.get_supabase_uid('s35_a'), g, tests.get_supabase_uid('s35_a')::text || '/a' || g || '.jpg'
  from generate_series(1, 6) g;
insert into public.profile_photos (user_id, position, storage_path)
select tests.get_supabase_uid('s35_b'), g, tests.get_supabase_uid('s35_b')::text || '/b' || g || '.jpg'
  from generate_series(1, 2) g;

create or replace function pg_temp.paths(p_user text) returns text as $f$
  select string_agg(split_part(storage_path, '/', 2), ',' order by position)
    from public.profile_photos where user_id = tests.get_supabase_uid(p_user)
$f$ language sql;

select tests.authenticate_as('s35_a');

-- Remove the middle photo: the rest close up, in order, no gap.
do $t$
declare res jsonb;
begin
  res := public.remove_profile_photo(3);
  insert into s35_checks values ('remove 3 returns ok and the path',
    (res ->> 'ok') = 'true' and (res ->> 'path') like '%/a3.jpg');
  insert into s35_checks values ('after remove 3: a1,a2,a4,a5,a6 at 1..5',
    pg_temp.paths('s35_a') = 'a1.jpg,a2.jpg,a4.jpg,a5.jpg,a6.jpg');
  insert into s35_checks values ('after remove 3: positions are 1..5',
    (select array_agg(position order by position) = array[1,2,3,4,5]::smallint[]
       from public.profile_photos where user_id = tests.get_supabase_uid('s35_a')));
end
$t$;

-- Remove a position that is empty: nothing changes.
do $t$
declare res jsonb;
begin
  res := public.remove_profile_photo(6);
  insert into s35_checks values ('remove empty position -> removed false',
    (res ->> 'ok') = 'true' and (res ->> 'removed') = 'false');
end
$t$;

-- Remove the first and the last.
do $t$
begin
  perform public.remove_profile_photo(1);
  insert into s35_checks values ('remove first closes up',
    pg_temp.paths('s35_a') = 'a2.jpg,a4.jpg,a5.jpg,a6.jpg');
  perform public.remove_profile_photo(4);
  insert into s35_checks values ('remove last keeps the rest',
    pg_temp.paths('s35_a') = 'a2.jpg,a4.jpg,a5.jpg');
end
$t$;

-- Reorder: move the first photo to the end ({2,3,1}).
do $t$
declare res jsonb;
begin
  res := public.reorder_profile_photos(array[2,3,1]);
  insert into s35_checks values ('reorder returns ok', (res ->> 'ok') = 'true');
  insert into s35_checks values ('reorder {2,3,1}',
    pg_temp.paths('s35_a') = 'a4.jpg,a5.jpg,a2.jpg');
end
$t$;

-- Reorder with a full set of six (no free slot): reverse them.
reset role;
insert into public.profile_photos (user_id, position, storage_path)
select tests.get_supabase_uid('s35_a'), g, tests.get_supabase_uid('s35_a')::text || '/n' || g || '.jpg'
  from generate_series(4, 6) g;
select tests.authenticate_as('s35_a');
do $t$
begin
  perform public.reorder_profile_photos(array[6,5,4,3,2,1]);
  insert into s35_checks values ('reorder six reversed',
    pg_temp.paths('s35_a') = 'n6.jpg,n5.jpg,n4.jpg,a2.jpg,a5.jpg,a4.jpg');
end
$t$;

-- Refused orders leave everything as it was.
do $t$
declare res jsonb;
begin
  res := public.reorder_profile_photos(array[1,2]);
  insert into s35_checks values ('short order refused', (res ->> 'ok') = 'false');
  res := public.reorder_profile_photos(array[1,1,2,3,4,5]);
  insert into s35_checks values ('repeated order refused', (res ->> 'ok') = 'false');
  insert into s35_checks values ('refused orders changed nothing',
    pg_temp.paths('s35_a') = 'n6.jpg,n5.jpg,n4.jpg,a2.jpg,a5.jpg,a4.jpg');
end
$t$;

-- B is untouched.
insert into s35_checks values ('other person unchanged',
  pg_temp.paths('s35_b') = 'b1.jpg,b2.jpg');

-- Signed out: refused.
select set_config('request.jwt.claim.sub', '', true);
do $t$
declare res jsonb;
begin
  res := public.remove_profile_photo(1);
  insert into s35_checks values ('signed out remove refused', (res ->> 'ok') = 'false');
end
$t$;

-- Report each check through pgTAP so supabase test db counts it.
select ok(ok, name) from s35_checks;
select * from finish();

rollback;
