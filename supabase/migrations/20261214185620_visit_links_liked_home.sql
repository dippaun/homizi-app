-- A visit request links to the home the tenant liked, so the lead moves to
-- Visit booked. HOM-80, 14 Dec 2026.
--
-- Why: request_visit saved visit_requests.property_id only when the two
-- people had exactly one published home with address_visibility
-- 'after_visit_accept' or 'after_match'. A home that shows its locality only
-- (the default) or an owner with two homes got property_id = null, so the
-- visit_requests_lead_stage trigger found no lead and the tenant's lead stayed
-- "new" after a visit was requested.
--
-- Now: the home is the published home of one of the two people that the other
-- one liked (the newest such like). When there is none, the only published
-- home of the two is used, whatever its address visibility. More than one
-- candidate and no like still gives null. The address is not affected:
-- get_visit_address already refuses a locality_only home.
--
-- It also fills property_id on visit requests saved while it was null, which
-- creates the owner's visit lead (the Visits page) for them. Their lead stage
-- is not changed.
--
-- Applied by Deep's yes on 14 Dec 2026 (recorded in the database as 20261214185620). Nothing else changes in request_visit.

create or replace function public._link_visit_property(
  p_match public.matches,
  p_requester uuid
)
returns uuid
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_count integer;
begin
  -- The home one of them owns that the other liked, newest like first.
  select p.id into v_id
  from public.properties p
  join public.interests i
    on i.target_type = 'property'::public.interest_target_type
   and i.target_id = p.id
   and i.action = 'like'::public.interest_action
   and i.actor_user_id in (p_match.participant_a, p_match.participant_b)
   and i.actor_user_id <> p.host_user_id
  where p.status = 'published'
    and p.host_user_id in (p_match.participant_a, p_match.participant_b)
  order by i.created_at desc
  limit 1;
  if v_id is not null then
    return v_id;
  end if;

  select count(*) into v_count
  from public.properties p
  where p.status = 'published'
    and p.host_user_id in (p_match.participant_a, p_match.participant_b);
  if v_count <> 1 then
    return null;
  end if;
  select p.id into v_id
  from public.properties p
  where p.status = 'published'
    and p.host_user_id in (p_match.participant_a, p_match.participant_b);
  return v_id;
end;
$$;

revoke all on function public._link_visit_property(public.matches, uuid) from public, anon, authenticated;

create or replace function public.request_visit(
  p_match_id uuid,
  p_slots jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_match public.matches;
  v_other uuid;
  v_id uuid;
  v_property uuid;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if not public.visit_slots_ok(p_slots) then
    return jsonb_build_object('ok', false, 'error', 'slots');
  end if;
  select * into v_match from public.matches where id = p_match_id;
  if not found
     or v_match.status <> 'active'
     or (v_uid <> v_match.participant_a and v_uid <> v_match.participant_b) then
    return jsonb_build_object('ok', false, 'error', 'not_participant');
  end if;
  v_other := case
    when v_uid = v_match.participant_a then v_match.participant_b
    else v_match.participant_a
  end;
  if public.is_blocked_with(v_other) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;
  v_property := public._link_visit_property(v_match, v_uid);
  insert into public.visit_requests (
    match_id, requester_id, proposed_slots, property_id
  )
  values (p_match_id, v_uid, p_slots, v_property)
  returning id into v_id;
  return jsonb_build_object(
    'ok', true,
    'visit_id', v_id,
    'status', 'requested'
  );
end;
$$;

-- Visit requests saved before this change with no home. Updating property_id
-- fires owner_leads_on_visit, which adds the owner's visit lead.
update public.visit_requests v
   set property_id = public._link_visit_property(m, v.requester_id)
  from public.matches m
 where m.id = v.match_id
   and v.property_id is null
   and public._link_visit_property(m, v.requester_id) is not null;
