-- Move-in: when the home never answered its available-from date, the move-in
-- factor is a gap (credit null) and is left out of the match %, instead of
-- treating the missing date as "available today" (coalesce(..., current_date))
-- and scoring it Full. When both sides answered, the scoring is unchanged.
-- Only private.flat_fit_as changes; flat_fit and seeker_fit_for_host call it,
-- so the rules engine stays the single source.

do $mig$
declare
  def text := pg_get_functiondef('private.flat_fit_as'::regproc);
  old_txt text := $o$        'credit', case when t.move_in_date is null then null
                       when coalesce(p.available_from, current_date) - t.move_in_date$o$;
  new_txt text := $n$        'credit', case when t.move_in_date is null then null
                       -- the home never answered its available-from date: leave it out
                       when p.available_from is null then null
                       when p.available_from - t.move_in_date$n$;
  n int;
begin
  n := (length(def) - length(replace(def, old_txt, ''))) / length(old_txt);
  if n <> 1 then
    raise exception 'flat_fit_as move-in block found % times (expected 1); migration not applied', n;
  end if;
  def := replace(def, old_txt, new_txt);
  -- the half-credit branch: a missing date must not become "today" either
  def := replace(def, 'coalesce(p.available_from, current_date)', 'p.available_from');
  if position('coalesce(p.available_from, current_date)' in def) > 0 then
    raise exception 'coalesce(available_from) still present; migration not applied';
  end if;
  execute def;
end
$mig$;
