-- =====================================================================
-- HOMIZI · Flatmates see only people in their own city
-- Migration: 20261219160000_flatmates_same_city.sql
--
-- Deep, 19 Dec 2026, asked whether flatmate matches follow the same-city
-- rule too: "definetly". This reverses point 1 of the 13 Dec "everyone
-- listed" migration (20261213190000) for the flatmate list only.
--
-- public.list_roommate_seekers (the flatmate deck and "Roommates for you")
-- now lists a person only when their city matches the viewer's city
-- (private.city_key: first part before a comma, trimmed, lower case). A
-- viewer with no city still sees everyone, because there is nothing to
-- compare. Once the viewer has a city, a person with no city is left out.
--
-- The live function body is edited in place: one condition is added after
-- the existing "c.user_id <> auth.uid()" line. Nothing else in the function
-- changes. If that line is not found exactly once the migration stops and
-- changes nothing. Safe to run twice.
--
-- Needs 20261219120000_launch_safety_city.sql (private.city_key).
-- NOT APPLIED. Grok applies this. Test: supabase/tests/S56_flatmates_same_city.sql.
-- =====================================================================

begin;

do $mig$
declare
  def text := pg_get_functiondef(
    'public.list_roommate_seekers(text, integer, integer, text, text, date)'::regprocedure);
  anchor text := E'  where auth.uid() is not null\n    and c.user_id <> auth.uid()\n';
  added text := E'    -- Deep, 19 Dec 2026: flatmates see only people in their own city.\n'
             || E'    and (viewer.city is null\n'
             || E'         or private.city_key(c.city) = private.city_key(viewer.city))\n';
  found integer;
begin
  if position(added in def) > 0 then
    raise notice 'list_roommate_seekers already has the same-city rule';
    return;
  end if;
  found := (length(def) - length(replace(def, anchor, ''))) / length(anchor);
  if found <> 1 then
    raise exception 'list_roommate_seekers: anchor found % times, expected 1', found;
  end if;
  execute replace(def, anchor, anchor || added);
end
$mig$;

commit;
