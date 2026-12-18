-- =====================================================================
-- HOMIZI · Homi House invite alerts (Deep's handover, open item 2)
-- Migration: 20261216030000_homi_invite_alerts.sql
--
-- A Homi House bed invite used to show only as a card on Home, so people
-- missed it unless they opened the app. Now a new invite also makes a
-- 'homi_invite' notice, which goes to the inbox, push (send-push) and
-- email (send-email), the same way lead_reminder does.
--
-- Copies the newest notification functions from
-- 20261214210000_lead_stages_liked_you_email.sql and adds one type:
--   * notifications_type, the notifications_payload check (from
--     20261214140000_push_alerts.sql), enqueue_notification, push_allowed,
--     notification_category ('matches', so the Matches switch in
--     Settings → Notifications turns it off), notification_payload_ok
--     (payload is only {"invite_id": <uuid>}), push_payload (copy and
--     link), notify_email_on_notification (email list).
--   * A trigger on homi_house_invites: a new pending invite tells the
--     invited person once. A re-invite to another bed of the same house
--     (the on-conflict update in homi_invite) does not send again.
--   * push_payload skips an invite that is no longer pending, so a
--     cancelled or answered invite is never pushed or emailed late.
--
-- Push and email copy: at most the inviter's first name and the house's
-- locality. No phone, no email, no join code: a name or locality that
-- holds the house's join code is dropped from the copy.
--
-- Needs 20261215180000_homi_house_invites.sql. NOT APPLIED. Grok applies
-- this. Test: supabase/tests/S50_homi_invite_alerts.sql.
-- =====================================================================

begin;

-- 1. The notice type ----------------------------------------------------------------
alter table public.notifications drop constraint if exists notifications_type;
alter table public.notifications add constraint notifications_type check (
  type = any (array[
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like', 'listing_expired', 'match_reminder',
    'saved_search_digest', 'lead_reminder', 'homi_invite'
  ])
);

-- 2. The payload may be {"invite_id": <uuid>} and nothing else ----------------------
-- The table check (copied from 20261214140000_push_alerts.sql) gains invite_id.
alter table public.notifications drop constraint if exists notifications_payload;
alter table public.notifications add constraint notifications_payload check (
  ((((jsonb_typeof(payload_minimal) = 'object'::text) AND (payload_minimal ? 'match_id'::text) AND ((((payload_minimal - 'match_id'::text) - 'visit_id'::text) - 'conversation_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'match_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text) AND ((NOT (payload_minimal ? 'visit_id'::text)) OR ((payload_minimal ->> 'visit_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text)) AND ((NOT (payload_minimal ? 'conversation_id'::text)) OR ((payload_minimal ->> 'conversation_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text))) OR ((jsonb_typeof(payload_minimal) = 'object'::text) AND ((payload_minimal - 'property_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'property_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text)) OR ((jsonb_typeof(payload_minimal) = 'object'::text) AND ((payload_minimal - 'deposit_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'deposit_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text)) OR ((jsonb_typeof(payload_minimal) = 'object'::text) AND ((payload_minimal - 'saved_search_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'saved_search_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text))))
  or (
    jsonb_typeof(payload_minimal) = 'object'
    and (payload_minimal - 'interest_id') = '{}'::jsonb
    and (payload_minimal ->> 'interest_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
  )
  or (
    jsonb_typeof(payload_minimal) = 'object'
    and (payload_minimal - 'invite_id') = '{}'::jsonb
    and (payload_minimal ->> 'invite_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
  )
);

create or replace function public.notification_payload_ok(p_payload jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_key text;
  v_uuid text := '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
begin
  if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    return false;
  end if;
  if p_payload ?| array[
    'phone', 'email', 'aadhaar', 'address_line', 'landmark', 'latitude',
    'longitude', 'street_address', 'title', 'body', 'text'
  ] then
    return false;
  end if;
  foreach v_key in array array['saved_search_id', 'property_id', 'deposit_id',
                               'interest_id', 'invite_id']
  loop
    if p_payload ? v_key then
      if (p_payload - v_key) <> '{}'::jsonb then
        return false;
      end if;
      return (p_payload ->> v_key) ~ v_uuid;
    end if;
  end loop;
  if not (p_payload ? 'match_id') then
    return false;
  end if;
  for v_key in select jsonb_object_keys(p_payload)
  loop
    if v_key not in ('match_id', 'visit_id', 'conversation_id') then
      return false;
    end if;
    if jsonb_typeof(p_payload -> v_key) <> 'string'
       or (p_payload ->> v_key) !~ v_uuid then
      return false;
    end if;
  end loop;
  return true;
end;
$$;

create or replace function public.enqueue_notification(p_user_id uuid, p_type text, p_payload jsonb)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if p_user_id is null then
    return;
  end if;
  if p_type not in (
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like',
    'listing_expired', 'match_reminder', 'saved_search_digest',
    'lead_reminder', 'homi_invite'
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
  elsif p_type = 'homi_invite' then
    if not (p_payload ? 'invite_id' and (p_payload - 'invite_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_payload ?| array['property_id', 'deposit_id', 'saved_search_id', 'interest_id', 'invite_id']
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

revoke all on function public.enqueue_notification(uuid, text, jsonb) from public, anon, authenticated;

create or replace function public.push_allowed(p_user_id uuid, p_type text)
returns boolean
language plpgsql
stable security definer
set search_path to ''
as $function$
begin
  if p_user_id is null or p_type not in (
    'like', 'match', 'message', 'listing_interest', 'visit_requested',
    'visit_accepted', 'visit_declined', 'visit_cancelled',
    'listing_expired', 'match_reminder', 'saved_search_digest',
    'lead_reminder', 'homi_invite'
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

revoke all on function public.push_allowed(uuid, text) from public, anon, authenticated;
grant execute on function public.push_allowed(uuid, text) to service_role;

create or replace function public.notification_category(p_type text)
returns text
language sql
immutable
set search_path to ''
as $function$
  select case
    when p_type in ('match', 'like', 'match_reminder', 'homi_invite') then 'matches'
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

-- 3. Push and email copy -----------------------------------------------------------
create or replace function public.push_payload(p_notification_id uuid)
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare
  v_n public.notifications;
  v_other uuid;
  v_name text;
  v_locality text;
  v_code text;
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
  if v_n.type = 'homi_invite' then
    -- Only an invite that is still open, to this person, is sent.
    select i.from_user_id, h.locality, h.join_code
      into v_other, v_locality, v_code
    from public.homi_house_invites i
    join public.homi_houses h on h.id = i.house_id
    where i.id::text = v_n.payload_minimal ->> 'invite_id'
      and i.to_user_id = v_n.user_id
      and i.status = 'pending';
    if v_other is null then
      return jsonb_build_object('send', false, 'reason', 'stale');
    end if;
    if v_locality is not null and (
      btrim(v_locality) = '' or char_length(v_locality) > 40
      or v_locality ~ '[0-9@]' or private.has_contact_details(v_locality)
      or strpos(upper(v_locality), upper(v_code)) > 0
    ) then
      v_locality := null;
    end if;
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
      or (v_code is not null and strpos(upper(v_name), upper(v_code)) > 0)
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
    when 'homi_invite' then coalesce(v_name || ' invited you to a bed in their Homi House',
                                     'You are invited to a bed in a Homi House')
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
    when 'homi_invite' then coalesce('The house is in ' || v_locality || '. Accept or decline on your Home.',
                                     'Accept or decline on your Home.')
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
      when v_n.type = 'homi_invite' then '/home'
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

revoke all on function public.push_payload(uuid) from public, anon, authenticated;
grant execute on function public.push_payload(uuid) to service_role;

-- 4. Email: homi_invite joins the notices that matter ---------------------------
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
                      'visit_requested', 'visit_accepted', 'visit_declined',
                      'homi_invite') then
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

-- 5. A new invite tells the invited person ------------------------------------------
create or replace function private.notify_on_homi_invite()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status <> 'pending' then
    return new;
  end if;
  perform public.enqueue_notification(
    new.to_user_id, 'homi_invite',
    jsonb_build_object('invite_id', new.id));
  return new;
end;
$$;

revoke all on function private.notify_on_homi_invite() from public, anon, authenticated;

drop trigger if exists homi_house_invites_notify on public.homi_house_invites;
create trigger homi_house_invites_notify
  after insert on public.homi_house_invites
  for each row execute function private.notify_on_homi_invite();

commit;
