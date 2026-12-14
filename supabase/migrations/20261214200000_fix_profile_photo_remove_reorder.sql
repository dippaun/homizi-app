-- Applied by Deep on 14 Dec 2026.
-- The file was named 20261213180000 in pending/, but
-- 20261213180000_signup_edits_location_city.sql already uses that version, so
-- it moved to migrations/ as 20261214200000. The SQL is unchanged.
--
-- Profile photos: Remove and Move earlier/later fail with a database error
-- today (HOM-67). Both public.remove_profile_photo and
-- public.reorder_profile_photos park rows at a negative position while they
-- renumber (position = -position), but profile_photos has the check
-- "position between 1 and 6" (profile_photos_position_check), so the first
-- update is refused and nothing changes. Adding a photo, replacing one and the
-- profile photo are not affected.
--
-- The fix replaces those two functions only (same names, same arguments, same
-- results, same grants). No table, column, policy or bucket changes.
--   remove: delete the row, then move each later photo up by one, lowest first,
--           so every move lands on a position that is already free.
--   reorder: read the person's photos, delete them, and write them back in the
--            new order inside the same call (so a full set of 6 can be swapped
--            without needing a free slot).

create or replace function public.remove_profile_photo(p_position int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  removed text;
  r record;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  select storage_path into removed
  from public.profile_photos
  where user_id = me and position = p_position;
  if removed is null then
    return jsonb_build_object('ok', true, 'removed', false);
  end if;
  delete from public.profile_photos
  where user_id = me and position = p_position;
  -- Close the gap one photo at a time, lowest first. Each move goes into a
  -- position that was just freed, so the 1..6 check is never broken.
  for r in
    select position
    from public.profile_photos
    where user_id = me and position > p_position
    order by position
  loop
    update public.profile_photos
       set position = r.position - 1
     where user_id = me and position = r.position;
  end loop;
  return jsonb_build_object('ok', true, 'removed', true, 'path', removed);
end;
$f$;

-- p_order is the current positions in the new order, for example {2,1,3}.
create or replace function public.reorder_profile_photos(p_order int[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  have int;
  want int;
  saved jsonb;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_order is null or cardinality(p_order) = 0 or cardinality(p_order) > 6 then
    return jsonb_build_object('ok', false, 'error', 'order');
  end if;
  select count(*) into have from public.profile_photos where user_id = me;
  select count(distinct x) into want from unnest(p_order) x;
  if want <> cardinality(p_order) or want <> have then
    return jsonb_build_object('ok', false, 'error', 'order');
  end if;
  if exists (
    select 1 from unnest(p_order) x
    where not exists (
      select 1 from public.profile_photos p
      where p.user_id = me and p.position = x
    )
  ) then
    return jsonb_build_object('ok', false, 'error', 'order');
  end if;
  select jsonb_agg(jsonb_build_object(
           'pos', p.position,
           'path', p.storage_path,
           'at', p.created_at))
    into saved
  from public.profile_photos p
  where p.user_id = me;
  delete from public.profile_photos where user_id = me;
  insert into public.profile_photos (user_id, position, storage_path, created_at)
  select me,
         n.rn::smallint,
         e ->> 'path',
         (e ->> 'at')::timestamptz
  from unnest(p_order) with ordinality as n(old_pos, rn)
  join jsonb_array_elements(saved) e on (e ->> 'pos')::int = n.old_pos;
  return public.profile_media(me);
end;
$f$;
