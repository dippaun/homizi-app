-- Listings publish without ID or ownership documents.
--
-- Deep decided on 19 Dec 2026 that HOMIZI is not going live with the PAN and
-- proof-of-ownership upload ("Remove that option or disable documents thing,
-- we are not making it live now"). Until now an owner, PG owner or broker
-- listing was held back with 'id_document' or 'ownership_document' unless the
-- account was trial-exempt (#232: 20261212180000, 20261213100000).
--
-- Only the document block of public.listing_publish_issue is removed, by
-- editing the function's current definition in place, so every other rule
-- stays exactly as applied: title, locality, city, rent above zero, the
-- Rs 500 rent floor (20261213160100), three usable photos and a room photo
-- first. listing_verification_state, save_listing_verification_docs and any
-- stored documents are left in place, so the gate can come back later.

do $mig$
declare
  def text := pg_get_functiondef('public.listing_publish_issue'::regproc);
  old_txt text := $o$  if v_host is not null
     and not v_room_share
     and not public.is_trial_account(v_host) then
    if not exists (
      select 1 from public.identity_checks
       where user_id = v_host and coalesce(id_document_path, '') <> ''
    ) then
      return 'id_document';
    end if;
    if not exists (
      select 1 from public.role_documents
       where user_id = v_host
         and doc_type in (
           'ownership_proof',
           'lease_agreement',
           'owner_authorization_letter',
           'power_of_attorney'
         )
         and status in ('uploaded', 'under_review', 'verified')
         and coalesce(storage_path, '') <> ''
    ) then
      return 'ownership_document';
    end if;
  end if;

$o$;
  n int;
begin
  n := (length(def) - length(replace(def, old_txt, ''))) / length(old_txt);
  if n <> 1 then
    raise exception 'listing_publish_issue document gate found % times (expected 1); migration not applied', n;
  end if;
  execute replace(def, old_txt, '');
end
$mig$;
