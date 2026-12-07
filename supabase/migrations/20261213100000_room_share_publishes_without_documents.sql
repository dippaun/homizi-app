-- A tenant's room share goes live straight away. Deep approved this on
-- 8 Dec 2026: no verified mobile, no ID check and no sublet or ownership
-- document for a room share.
--
-- Two server gates held a room share back:
--   1. shared_room_publish_check wanted a verified mobile, an identity check
--      and a tenant 'sublet_permission' document.
--   2. listing_publish_issue (#232) wants an ID and an ownership document
--      from the host of every non-trial listing.
--
-- Owner, broker and PG listings keep the #232 document gate unchanged.
-- A listing counts as a tenant's room share only when all of these hold:
--   * properties.listed_by = 'room_sharer' (what the app saves for a share)
--   * the host has an active tenant role
--   * the host has no active owner, PG owner or broker role
-- The tenant's own answers (tenant registration, whether they live in a
-- rented or owned place, and whether the agreement permits sharing) are
-- still required. They are sign-up answers, not documents.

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
  if t.place_is is null then
    missing := missing || 'place_is'::text;
  end if;
  if t.place_is = 'rented' and t.agreement_permits_sharing is not true then
    missing := missing || 'agreement_permits_sharing'::text;
  end if;
  return jsonb_build_object('ok', cardinality(missing) = 0, 'missing', to_jsonb(missing));
end;
$$;

create or replace function public.listing_publish_issue(
  p_title text,
  p_locality text,
  p_city text,
  p_rent_inr integer,
  p_property_id uuid
)
returns text
language plpgsql
stable
security definer
set search_path to 'public'
as $$
declare
  v_usable integer;
  v_primary public.photo_type;
  v_out_of_order integer;
  v_host uuid;
  v_room_share boolean := false;
begin
  if char_length(btrim(coalesce(p_title, ''))) < 3
     or char_length(btrim(coalesce(p_locality, ''))) < 1
     or char_length(btrim(coalesce(p_city, ''))) < 1
     or coalesce(p_rent_inr, 0) <= 0 then
    return 'incomplete';
  end if;

  select count(*)::integer into v_usable
  from public.property_photos
  where property_id = p_property_id
    and moderation_status <> 'rejected';
  if coalesce(v_usable, 0) < 3 then
    return 'photos';
  end if;

  select photo_type into v_primary
  from public.property_photos
  where property_id = p_property_id
    and sort_order = 0
    and moderation_status <> 'rejected';
  if v_primary is null
     or v_primary not in ('living', 'bedroom', 'kitchen', 'bathroom') then
    return 'photo_order';
  end if;

  select count(*)::integer into v_out_of_order
  from public.property_photos earlier
  join public.property_photos later
    on later.property_id = earlier.property_id
   and later.sort_order > earlier.sort_order
  where earlier.property_id = p_property_id
    and earlier.moderation_status <> 'rejected'
    and later.moderation_status <> 'rejected'
    and earlier.photo_type in ('exterior', 'other')
    and later.photo_type in ('living', 'bedroom', 'kitchen', 'bathroom');
  if coalesce(v_out_of_order, 0) > 0 then
    return 'photo_order';
  end if;

  select host_user_id,
         coalesce(listed_by = 'room_sharer', false)
    into v_host, v_room_share
    from public.properties
   where id = p_property_id;

  -- A tenant's room share needs no documents. Any active lister role on the
  -- same account keeps the document gate.
  if v_room_share and v_host is not null then
    v_room_share :=
      exists (
        select 1 from public.account_roles
         where user_id = v_host and role = 'tenant' and status = 'active'
      )
      and not exists (
        select 1 from public.account_roles
         where user_id = v_host
           and role in ('owner', 'pg_owner', 'broker')
           and status = 'active'
      );
  end if;

  if v_host is not null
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

  return null;
end;
$$;
