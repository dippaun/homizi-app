-- PENDING. NOT APPLIED. Needs Deep's yes for this exact change.
--
-- "Private room" seekers (looking_for has private_room) are credited for a
-- separate room inside a flat, not only for homes stored as private_room.
-- A flat owner posting "A room" in a 2, 3 or 4 BHK is stored as
-- room_in_2bhk / room_in_3bhk / room_in_4bhk. Today that scores a Miss for a
-- seeker who asked for a private room, which is wrong: it is a private room.
-- Only the property_type factor inside private.flat_fit_as changes;
-- flat_fit and seeker_fit_for_host call it, so the rules engine stays the
-- single source. Seekers who chose other options are scored exactly as before.

do $mig$
declare
  def text := pg_get_functiondef('private.flat_fit_as'::regproc);
  old_txt text := $o$or ('private_room' = any(t.looking_for) and p.property_type::text = 'private_room')$o$;
  new_txt text := $n$or ('private_room' = any(t.looking_for)
                              and p.property_type::text in ('private_room','room_in_2bhk','room_in_3bhk','room_in_4bhk'))$n$;
  n int;
begin
  n := (length(def) - length(replace(def, old_txt, ''))) / length(old_txt);
  if n <> 1 then
    raise exception 'flat_fit_as private_room credit found % times (expected 1); migration not applied', n;
  end if;
  execute replace(def, old_txt, new_txt);
end
$mig$;
