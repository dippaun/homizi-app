-- Amenities: when the home's amenities were never answered (no amenity:*
-- feature rows at all), the amenities factor is a gap (credit null) and is
-- left out of the match %, instead of counting every wanted amenity as a miss
-- (0). When the home answered some amenities, the share of wanted amenities
-- it has is scored as before. Only private.flat_fit_as changes; flat_fit and
-- seeker_fit_for_host call it, so the rules engine stays the single source.

do $mig$
declare
  def text := pg_get_functiondef('private.flat_fit_as'::regproc);
  old_txt text := $o$        'credit', case when cardinality(t.wanted_amenities) = 0 then null
                       else (select count(*)$o$;
  new_txt text := $n$        'credit', case when cardinality(t.wanted_amenities) = 0 then null
                       -- the home never answered its amenities: leave it out
                       when not exists (select 1 from public.property_features af
                                         where af.property_id = p.id
                                           and af.feature_key like 'amenity:%') then null
                       else (select count(*)$n$;
begin
  if position(old_txt in def) = 0 then
    raise exception 'flat_fit_as amenities block not found; migration not applied';
  end if;
  execute replace(def, old_txt, new_txt);
end
$mig$;
