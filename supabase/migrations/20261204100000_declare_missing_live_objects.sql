-- Capture of objects that exist on the live database and were missing from
-- the migration history. Copied from the live definitions on 3 Dec 2026.
-- Not applied by this change.

create or replace view public.analytics_funnel as
 SELECT count(DISTINCT user_id) FILTER (WHERE name = 'app_open'::text) AS app_open,
    count(DISTINCT user_id) FILTER (WHERE name = 'listing_view'::text) AS listing_view,
    count(DISTINCT user_id) FILTER (WHERE name = 'interest_sent'::text) AS interest_sent,
    count(DISTINCT user_id) FILTER (WHERE name = 'match_opened'::text) AS match_opened,
    count(DISTINCT user_id) FILTER (WHERE name = 'message_sent'::text) AS message_sent
   FROM analytics_events;

create or replace view public.analytics_funnel_daily as
 SELECT date_trunc('day'::text, created_at) AS day,
    name,
    count(DISTINCT user_id) AS people,
    count(*) AS events
   FROM analytics_events
  GROUP BY (date_trunc('day'::text, created_at)), name;

create or replace view public.analytics_funnel_steps as
 SELECT name,
    count(DISTINCT user_id) AS people,
    count(*) AS events
   FROM analytics_events
  GROUP BY name;

create or replace view public.user_badges as
 SELECT u.id AS user_id,
    pc.phone IS NOT NULL AND btrim(pc.phone) <> ''::text AS phone_verified,
    pc.email IS NOT NULL AND btrim(pc.email) <> ''::text AS email_verified,
    char_length(btrim(COALESCE(p.display_name, ''::text))) >= 2 AND NULLIF(btrim(COALESCE(p.occupation, ''::text)), ''::text) IS NOT NULL AND char_length(btrim(COALESCE(p.public_bio, ''::text))) >= 20 AS profile_complete,
    p.verification_status = 'mock_verified'::verification_status AS id_verified_demo,
    COALESCE(iv.aadhaar_status = 'verified'::text, false) AS aadhaar_verified,
    COALESCE(iv.face_status = 'verified'::text, false) AS face_verified
   FROM users u
     LEFT JOIN profiles p ON p.user_id = u.id
     LEFT JOIN private_contacts pc ON pc.user_id = u.id
     LEFT JOIN identity_verifications iv ON iv.user_id = u.id;

CREATE OR REPLACE FUNCTION public.decide_seeker_request(p_lead_id uuid, p_decision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_lead public.owner_leads;
  v_host uuid;
  v_match jsonb := null;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_decision is null or p_decision not in ('accepted', 'rejected') then
    return jsonb_build_object('ok', false, 'error', 'invalid');
  end if;

  select * into v_lead
  from public.owner_leads
  where id = p_lead_id
  for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  select host_user_id into v_host
  from public.properties
  where id = v_lead.property_id;
  if v_host is null or v_host <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'not_owner');
  end if;
  if v_lead.person_user_id = v_uid then
    return jsonb_build_object('ok', false, 'error', 'self');
  end if;

  update public.owner_leads
  set decision = p_decision
  where id = p_lead_id;

  if p_decision = 'accepted' then
    delete from public.interests
    where actor_user_id = v_uid
      and target_type = 'user'
      and target_id = v_lead.person_user_id
      and action in ('like', 'pass');
    insert into public.interests (actor_user_id, target_type, target_id, action)
    values (v_uid, 'user', v_lead.person_user_id, 'like');
    v_match := public._try_mutual_match(v_uid, v_lead.person_user_id);
  end if;

  return jsonb_build_object(
    'ok', true,
    'lead', public.owner_lead_json(p_lead_id),
    'match', v_match
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.list_incoming_likes()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'actor_user_id', i.actor_user_id,
        'display_name', coalesce(pr.display_name, ''),
        'target_type', i.target_type,
        'target_id', i.target_id,
        'created_at', i.created_at
      )
      order by i.created_at desc
    ),
    '[]'::jsonb
  )
  into v_rows
  from public.interests i
  left join public.profiles pr on pr.user_id = i.actor_user_id
  where i.action = 'like'
    and (
      (i.target_type = 'user' and i.target_id = v_uid)
      or (
        i.target_type = 'listing_requirement'
        and exists (
          select 1
          from public.listing_requirements r
          where r.id = i.target_id
            and r.user_id = v_uid
        )
      )
      or (
        i.target_type = 'property'
        and exists (
          select 1
          from public.properties p
          where p.id = i.target_id
            and p.host_user_id = v_uid
        )
      )
    );

  return jsonb_build_object('ok', true, 'likes', v_rows);
end;
$function$;

CREATE OR REPLACE FUNCTION public.list_my_request_outcomes()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'lead_id', l.id,
        'property_id', l.property_id,
        'title', p.title,
        'locality', p.locality,
        'city', p.city,
        'kind', l.kind,
        'decision', l.decision,
        'status', l.status,
        'host_name', coalesce(pr.display_name, ''),
        'created_at', l.created_at
      )
      order by l.created_at desc
    ),
    '[]'::jsonb
  )
  into v_rows
  from public.owner_leads l
  join public.properties p on p.id = l.property_id
  left join public.profiles pr on pr.user_id = p.host_user_id
  where l.person_user_id = v_uid;

  return jsonb_build_object('ok', true, 'outcomes', v_rows);
end;
$function$;
