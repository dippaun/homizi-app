-- PENDING. NOT APPLIED. Needs Deep's yes for this exact change.
--
-- Server-side publish check: a listing whose rent is under Rs 500 cannot go
-- live. public.listing_publish_issue is the one check used by
-- publish_listing, set_my_listing_status and the properties_guard_publish
-- trigger, so adding it there covers every way a listing is published.
-- It returns the new issue code 'rent_too_low'. Drafts are not affected, and
-- listings already live are not touched (no published listing is under 500).

do $mig$
declare
  def text := pg_get_functiondef('public.listing_publish_issue'::regproc);
  old_txt text := $o$     or coalesce(p_rent_inr, 0) <= 0 then
    return 'incomplete';
  end if;
$o$;
  new_txt text := $n$     or coalesce(p_rent_inr, 0) <= 0 then
    return 'incomplete';
  end if;

  -- Rent under Rs 500 is almost always a typo (for example only the first
  -- digit was saved). Keep it a draft until the rent is corrected.
  if p_rent_inr < 500 then
    return 'rent_too_low';
  end if;
$n$;
  n int;
begin
  n := (length(def) - length(replace(def, old_txt, ''))) / length(old_txt);
  if n <> 1 then
    raise exception 'listing_publish_issue rent check found % times (expected 1); migration not applied', n;
  end if;
  execute replace(def, old_txt, new_txt);
end
$mig$;
