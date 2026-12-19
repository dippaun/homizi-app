-- PENDING. NOT APPLIED. Needs Deep's yes for this exact change.
--
-- Raises the minimum rent to publish a home from Rs 500 to Rs 2,000.
-- public.listing_publish_issue is the one check used by publish_listing,
-- set_my_listing_status and the properties_guard_publish trigger, so changing
-- it there covers every way a listing is published. Rent under Rs 2,000 is
-- still saved, but stays a draft (issue code 'rent_too_low'). Drafts are not
-- changed, and listings already live are not touched.
-- Test: supabase/pending/tests/S46_publish_min_rent_2000.sql

do $mig$
declare
  def text := pg_get_functiondef('public.listing_publish_issue'::regproc);
  old_txt text := $o$  -- Rent under Rs 500 is almost always a typo (for example only the first
  -- digit was saved). Keep it a draft until the rent is corrected.
  if p_rent_inr < 500 then
$o$;
  new_txt text := $n$  -- Rent under Rs 2,000 cannot go live (Deep, 14 Dec 2026; was Rs 500).
  -- Keep it a draft until the rent is corrected.
  if p_rent_inr < 2000 then
$n$;
  n int;
begin
  n := (length(def) - length(replace(def, old_txt, ''))) / length(old_txt);
  if n <> 1 then
    raise exception 'listing_publish_issue Rs 500 rent check found % times (expected 1); migration not applied', n;
  end if;
  execute replace(def, old_txt, new_txt);
end
$mig$;
