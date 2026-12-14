-- Lead stages, a 24-hour lead reminder, the "Liked you" list, and email for
-- the notices that matter. Deep, 14 Dec 2026 ("start working on all these,
-- WhatsApp later"). Builds on HOM-68 (push, hourly upkeep) already on main.
--
-- 1. owner_leads.status gains visit_booked, agreed and rented (was new /
--    replied / closed). A visit request moves that tenant's lead on that home
--    to visit_booked by itself; the owner sets agreed and rented.
-- 2. A lead still 'new' after 24 hours sends the owner one 'lead_reminder'
--    per home (pushed, and emailed when email is on). Runs hourly at :20
--    through pg_cron, next to homizi-hourly-upkeep.
-- 3. list_liked_me(): people who liked you (as a flatmate, or an owner who
--    liked your requirement) whom you have not answered, newest first.
--    Blocked people and people you already liked back are left out.
-- 4. Email: the important notices (a like on your home, lead reminder,
--    match, visit request and answer, someone liked you) are also posted to
--    the send-email edge function. It reads email_function_url and
--    email_webhook_secret from Vault, like push does; without them nothing
--    is sent and nothing breaks.
--
-- Not applied to the hosted project until Deep says yes.

-- 1. Lead stages -------------------------------------------------------------------
alter type public.owner_lead_status add value if not exists 'visit_booked' after 'replied';
alter type public.owner_lead_status add value if not exists 'agreed' after 'visit_booked';
alter type public.owner_lead_status add value if not exists 'rented' after 'agreed';

alter table public.owner_leads add column if not exists reminded_at timestamptz;

create or replace function public.set_owner_lead_status(
  p_lead_id uuid,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_lead public.owner_leads;
  v_host uuid;
  v_next public.owner_lead_status;
  v_at timestamptz;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_status is null or p_status not in
     ('new', 'replied', 'visit_booked', 'agreed', 'rented', 'closed') then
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

  v_next := p_status::public.owner_lead_status;
  if v_lead.status = v_next then
    return jsonb_build_object(
      'ok', true,
      'unchanged', true,
      'lead', public.owner_lead_json(p_lead_id)
    );
  end if;

  v_at := clock_timestamp();
  update public.owner_leads
  set status = v_next,
      first_replied_at = case
        when v_next not in ('new'::public.owner_lead_status,
                            'closed'::public.owner_lead_status)
             and first_replied_at is null
          then v_at
        else first_replied_at
      end
  where id = p_lead_id;

  insert into public.owner_lead_audit (
    lead_id, actor_id, from_status, to_status, changed_at
  )
  values (p_lead_id, v_uid, v_lead.status, v_next, v_at);

  return jsonb_build_object(
    'ok', true,
    'unchanged', false,
    'lead', public.owner_lead_json(p_lead_id)
  );
end;
$$;

create or replace function private.lead_visit_booked()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.property_id is not null then
    update public.owner_leads l
    set status = 'visit_booked'::public.owner_lead_status,
        first_replied_at = coalesce(l.first_replied_at, now())
    where l.property_id = new.property_id
      and l.person_user_id = new.requester_id
      and l.kind = 'interest'::public.owner_lead_kind
      and l.status::text in ('new', 'replied');
  end if;
  return new;
end;
$$;

revoke all on function private.lead_visit_booked() from public, anon, authenticated;

drop trigger if exists visit_requests_lead_stage on public.visit_requests;
create trigger visit_requests_lead_stage
  after insert on public.visit_requests
  for each row execute function private.lead_visit_booked();

-- 2. Lead reminder notice ------------------------------------------------------------
alter table public.notifications drop constraint if exists notifications_type;
alter table public.notifications add constraint notifications_type check (
  type = any (array[
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like', 'listing_expired', 'match_reminder',
    'saved_search_digest', 'lead_reminder'
  ])
);

CREATE OR REPLACE FUNCTION public.enqueue_notification(p_user_id uuid, p_type text, p_payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_user_id is null then
    return;
  end if;
  if p_type not in (
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like',
    'listing_expired', 'match_reminder', 'saved_search_digest',
    'lead_reminder'
  ) then
    return;
  end if;
  if not public.notification_allowed(p_user_id, p_type) then
    return;
  end if;
  if p_type in ('saved_search_match', 'saved_search_digest') then
    if not (p_payload ? 'saved_search_id' and (p_payload - 'saved_search_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type in ('listing_interest', 'photo_request', 'listing_expired', 'lead_reminder') then
    if not (p_payload ? 'property_id' and (p_payload - 'property_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type = 'deposit_reminder' then
    if not (p_payload ? 'deposit_id' and (p_payload - 'deposit_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type = 'like' then
    if not (p_payload ? 'interest_id' and (p_payload - 'interest_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_payload ?| array['property_id', 'deposit_id', 'saved_search_id', 'interest_id']
    or not (p_payload ? 'match_id') then
    return;
  end if;
  if not public.notification_payload_ok(p_payload) then
    return;
  end if;
  insert into public.notifications (user_id, type, payload_minimal)
  values (p_user_id, p_type, p_payload);
end;
$function$;

CREATE OR REPLACE FUNCTION public.push_allowed(p_user_id uuid, p_type text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_user_id is null or p_type not in (
    'like', 'match', 'message', 'listing_interest', 'visit_requested',
    'visit_accepted', 'visit_declined', 'visit_cancelled',
    'listing_expired', 'match_reminder', 'saved_search_digest',
    'lead_reminder'
  ) then
    return false;
  end if;
  if not public.notification_allowed(p_user_id, p_type) then
    return false;
  end if;
  if p_type = 'message' and private.recently_active(p_user_id, interval '2 minutes') then
    return false;
  end if;
  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION public.notification_category(p_type text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select case
    when p_type in ('match', 'like', 'match_reminder') then 'matches'
    when p_type = 'message' then 'chat'
    when p_type in (
      'visit_requested', 'visit_accepted', 'visit_declined', 'visit_cancelled'
    ) then 'visits'
    when p_type in (
      'listing_interest', 'photo_request', 'saved_search_match',
      'listing_expired', 'saved_search_digest', 'lead_reminder'
    ) then 'listings'
    else 'system'
  end;
$function$;

CREATE OR REPLACE FUNCTION public.push_payload(p_notification_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_n public.notifications;
  v_other uuid;
  v_name text;
  v_locality text;
  v_title text;
  v_body text;
begin
  if auth.uid() is not null
     or coalesce(current_setting('role', true), '') in ('authenticated', 'anon') then
    raise exception 'push_payload is for the push service only' using errcode = '42501';
  end if;
  select * into v_n from public.notifications where id = p_notification_id;
  if v_n.id is null then
    return jsonb_build_object('send', false, 'reason', 'missing');
  end if;
  if not public.push_allowed(v_n.user_id, v_n.type) then
    return jsonb_build_object('send', false, 'reason', 'preference');
  end if;
  if v_n.payload_minimal ? 'match_id' then
    select case when m.participant_a = v_n.user_id then m.participant_b else m.participant_a end
      into v_other
    from public.matches m
    where m.id::text = v_n.payload_minimal ->> 'match_id';
  end if;
  if v_other is not null then
    v_name := split_part(btrim(coalesce(
      (select nullif(btrim(ai.public_name), '') from public.account_identity ai where ai.user_id = v_other),
      (select nullif(btrim(ai.first_name), '') from public.account_identity ai where ai.user_id = v_other),
      (select nullif(btrim(p.first_name), '') from public.profiles p where p.user_id = v_other),
      (select nullif(btrim(p.display_name), '') from public.profiles p where p.user_id = v_other)
    )), ' ', 1);
    if v_name is not null and (
      v_name = '' or char_length(v_name) > 30 or v_name ~ '[0-9@]'
      or private.has_contact_details(v_name)
    ) then
      v_name := null;
    end if;
  end if;
  if v_n.type in ('listing_interest', 'listing_expired', 'lead_reminder') then
    select pr.locality into v_locality
    from public.properties pr
    where pr.id::text = v_n.payload_minimal ->> 'property_id';
    if v_locality ~ '[0-9@]' then
      v_locality := null;
    end if;
  end if;
  v_title := case v_n.type
    when 'like' then 'Someone liked your profile'
    when 'match' then coalesce('New match with ' || v_name, 'New match on HOMIZI')
    when 'message' then coalesce('New message from ' || v_name, 'New message on HOMIZI')
    when 'listing_interest' then coalesce('Someone liked your home in ' || v_locality, 'Someone liked your home')
    when 'listing_expired' then coalesce('Your listing in ' || v_locality || ' expired — renew?', 'Your listing expired — renew?')
    when 'lead_reminder' then coalesce('Tenants are waiting on your home in ' || v_locality, 'Tenants are waiting for your reply')
    when 'match_reminder' then coalesce('Your match with ' || v_name || ' closes in 24 hours', 'A match closes in 24 hours')
    when 'saved_search_digest' then 'New homes match your saved search'
    else 'Visit update on HOMIZI'
  end;
  v_body := case v_n.type
    when 'like' then 'Open HOMIZI to see who.'
    when 'match' then 'Say hello in HOMIZI.'
    when 'message' then 'Open the chat in HOMIZI.'
    when 'listing_interest' then 'Open HOMIZI to see who.'
    when 'listing_expired' then 'Renew to keep it live for 30 more days.'
    when 'lead_reminder' then 'Reply within a day to keep them interested.'
    when 'match_reminder' then 'Say hello, or extend it by 3 days.'
    when 'saved_search_digest' then 'Open HOMIZI to see them.'
    else 'Open HOMIZI to see the visit.'
  end;
  return jsonb_build_object(
    'send', true,
    'user_id', v_n.user_id,
    'type', v_n.type,
    'title', v_title,
    'body', v_body,
    'link', case
      when v_n.type in ('message', 'match') then '/chats'
      when v_n.type in ('like', 'listing_interest') then '/likes'
      when v_n.type = 'lead_reminder' then '/owner'
      when v_n.type = 'saved_search_digest' then '/saved-searches'
      else '/notifications'
    end,
    'action', case v_n.type
      when 'listing_expired' then 'renew'
      when 'match_reminder' then 'extend'
    end,
    'action_label', case v_n.type
      when 'listing_expired' then 'Renew'
      when 'match_reminder' then 'Extend'
    end
  );
end;
$function$;

create or replace function private.lead_reminders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  v_sent integer := 0;
begin
  if not pg_try_advisory_xact_lock(hashtext('homizi-lead-reminders')) then
    return 0;
  end if;
  for r in
    select l.property_id, p.host_user_id, array_agg(l.id) as ids
    from public.owner_leads l
    join public.properties p on p.id = l.property_id
    where l.status::text = 'new'
      and l.reminded_at is null
      and l.created_at < now() - interval '24 hours'
      and p.status = 'published'
    group by l.property_id, p.host_user_id
  loop
    perform public.enqueue_notification(
      r.host_user_id, 'lead_reminder',
      jsonb_build_object('property_id', r.property_id));
    update public.owner_leads set reminded_at = now() where id = any (r.ids);
    v_sent := v_sent + 1;
  end loop;
  return v_sent;
end;
$$;

revoke all on function private.lead_reminders() from public, anon, authenticated;

do $cron$
begin
  if to_regclass('cron.job') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'homizi-lead-reminders';
    perform cron.schedule('homizi-lead-reminders', '20 * * * *',
      'select private.lead_reminders()');
  end if;
end;
$cron$;

-- 3. Liked you -------------------------------------------------------------------
create or replace function public.list_liked_me(p_limit int default 50)
returns table (
  user_id uuid,
  name text,
  avatar_path text,
  city text,
  kind text,
  liked_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select auth.uid() as id),
  likes as (
    select i.actor_user_id as who,
           case when i.target_type = 'user'::public.interest_target_type
                then 'flatmate' else 'host' end as kind,
           max(i.created_at) as liked_at
    from public.interests i
    cross join me
    where i.action = 'like'::public.interest_action
      and i.actor_user_id <> me.id
      and (
        (i.target_type = 'user'::public.interest_target_type and i.target_id = me.id)
        or (i.target_type = 'listing_requirement'::public.interest_target_type
            and (i.target_id = me.id
                 or i.target_id in (select r.id from public.listing_requirements r
                                    where r.user_id = me.id)))
      )
    group by i.actor_user_id, 2
  )
  select l.who,
         coalesce(split_part(nullif(btrim(a.public_name), ''), ' ', 1),
                  nullif(btrim(a.first_name), ''), 'Someone'),
         a.avatar_path,
         a.current_city,
         l.kind,
         l.liked_at
  from likes l
  cross join me
  left join public.account_identity a on a.user_id = l.who
  where me.id is not null
    and not public._has_like_toward_user(me.id, l.who)
    and not exists (
      select 1 from public.blocks b
      where (b.blocker_id = me.id and b.blocked_user_id = l.who)
         or (b.blocker_id = l.who and b.blocked_user_id = me.id))
  order by l.liked_at desc
  limit least(greatest(coalesce(p_limit, 50), 1), 200);
$$;

revoke all on function public.list_liked_me(int) from public, anon;
grant execute on function public.list_liked_me(int) to authenticated;

-- 4. Email for the notices that matter ---------------------------------------------
create or replace function private.notify_email_on_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
begin
  if new.type not in ('listing_interest', 'lead_reminder', 'match', 'like',
                      'visit_requested', 'visit_accepted', 'visit_declined') then
    return new;
  end if;
  if to_regclass('vault.decrypted_secrets') is null
     or to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then
    return new;
  end if;
  begin
    execute $q$
      select
        max(decrypted_secret) filter (where name = 'email_function_url'),
        max(decrypted_secret) filter (where name = 'email_webhook_secret')
      from vault.decrypted_secrets
      where name in ('email_function_url', 'email_webhook_secret')
    $q$ into v_url, v_secret;
  exception when others then
    return new;
  end;
  if v_url is null or v_secret is null
     or not public.notification_allowed(new.user_id, new.type) then
    return new;
  end if;
  begin
    perform net.http_post(
      url := v_url,
      body := jsonb_build_object('notification_id', new.id),
      headers := jsonb_build_object('Content-Type', 'application/json',
                                    'x-homizi-email-secret', v_secret));
  exception when others then
    return new;
  end;
  return new;
end;
$$;

revoke all on function private.notify_email_on_notification() from public, anon, authenticated;

drop trigger if exists notifications_send_email on public.notifications;
create trigger notifications_send_email
  after insert on public.notifications
  for each row execute function private.notify_email_on_notification();
