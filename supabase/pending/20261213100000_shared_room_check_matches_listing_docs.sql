-- PENDING: not applied. Needs Deep's yes for this exact change.
--
-- A tenant sharing a rented room can never go live today. The listing
-- page asks for an ID and a proof document (listing_publish_issue, #232),
-- but shared_room_publish_check still wants a verified mobile (the page
-- says "You can publish without it"), an identity check in
-- pending/verified status (the uploaded ID leaves it 'not_started'), and a
-- tenant 'sublet_permission' document the page never asks for.
--
-- This makes the shared-room check accept the same proof the listing page
-- collects: the ID saved by save_listing_verification_docs, and for a
-- rented place a lease, sublet permission, owner letter or ownership
-- proof. It keeps the tenant role, place_is and agreement answers.
create or replace function public.shared_room_publish_check()
returns jsonb
language plpgsql
stable
set search_path to 'public', 'pg_temp'
as $$
declare
  uid uuid := auth.uid();
  missing text[] := '{}';
  t public.role_tenant;
begin
  select * into t from public.role_tenant where user_id = uid;
  if not exists (
    select 1 from public.account_roles
     where user_id = uid and role = 'tenant' and status = 'active'
  ) then
    missing := missing || 'tenant_registration'::text;
  end if;
  if not public.is_trial_account(uid) and not exists (
    select 1 from public.identity_checks
     where user_id = uid
       and (status in ('pending', 'verified')
            or coalesce(id_document_path, '') <> '')
  ) then
    missing := missing || 'kyc'::text;
  end if;
  if t.place_is is null then
    missing := missing || 'place_is'::text;
  end if;
  if t.place_is = 'rented' then
    if t.agreement_permits_sharing is not true then
      missing := missing || 'agreement_permits_sharing'::text;
    end if;
    if not public.is_trial_account(uid) and not exists (
      select 1 from public.role_documents
       where user_id = uid
         and doc_type in (
           'sublet_permission',
           'lease_agreement',
           'owner_authorization_letter',
           'ownership_proof'
         )
         and status in ('uploaded', 'under_review', 'verified')
         and coalesce(storage_path, '') <> ''
    ) then
      missing := missing || 'document:sublet_permission'::text;
    end if;
  end if;
  return jsonb_build_object('ok', cardinality(missing) = 0, 'missing', to_jsonb(missing));
end;
$$;
