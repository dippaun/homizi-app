-- =====================================================================
-- HOMIZI · Homi House: tell the inviter when the invite is accepted
-- Migration: 20261218180000_homi_invite_accepted_alert.sql
--
-- Found in the two-account test on staging (Dec 18): when Rohan accepted
-- Test Five's bed invite, Test Five got nothing. Now an accepted invite
-- makes a 'homi_invite_accepted' notice for the person who sent it, which
-- goes to the inbox, push (send-push) and email (send-email), the same way
-- 'homi_invite' does.
--
-- Copies the notification functions from
-- 20261216030000_homi_invite_alerts.sql and adds one type:
--   * notifications_type, enqueue_notification, push_allowed,
--     notification_category ('matches'), push_payload (copy and link),
--     notify_email_on_notification (email list).
--   * The payload is {"invite_id": <uuid>}, which the table check and
--     notification_payload_ok already allow, so neither changes.
--   * A trigger on homi_house_invites: when an invite moves from pending
--     to accepted, its sender is told once. A decline or a cancel sends
--     nothing.
--   * push_payload sends it only while the invite is still accepted and
--     the notice belongs to the person who sent the invite.
--
-- Copy: at most the joiner's first name. No phone, no email, no join code.
--
-- Needs 20261216030000_homi_invite_alerts.sql. NOT APPLIED. Grok applies
-- this. Test: supabase/tests/S52_homi_invite_accepted_alert.sql.
-- =====================================================================

begin;

-- 1. The notice type -----------------------------------------------------------------
alter table public.notifications drop constraint if exists notifications_type;
alter table public.notifications add constraint notifications_type check (
  type = any (array[
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like', 'listing_expired', 'match_reminder',
    'saved_search_digest', 'lead_reminder', 'homi_invite',
    'homi_invite_accepted'
  ])
);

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
    'lead_reminder', 'homi_invite', 'homi_invite_accepted'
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
  elsif p_type in ('homi_invite', 'homi_invite_accepted') then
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
    'lead_reminder', 'homi_invite', 'homi_invite_accepted'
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
    when p_type in ('match', 'like', 'match_reminder', 'homi_invite',
                    'homi_invite_accepted') then 'matches'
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

-- 2. Push and email copy -----------------------------------------------------------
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
  elsif v_n.type = 'homi_invite_accepted' then
    -- Only an accepted invite that this person sent is sent; the name is
    -- the person who joined.
    select i.to_user_id, h.locality, h.join_code
      into v_other, v_locality, v_code
    from public.homi_house_invites i
    join public.homi_houses h on h.id = i.house_id
    where i.id::text = v_n.payload_minimal ->> 'invite_id'
      and i.from_user_id = v_n.user_id
      and i.status = 'accepted';
  end if;
  if v_n.type in ('homi_invite', 'homi_invite_accepted') then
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
    when 'homi_invite_accepted' then coalesce(v_name || ' joined your Homi House',
                                              'Someone joined your Homi House')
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
    when 'homi_invite_accepted' then 'They took the bed you offered. See them on the plan.'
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
      when v_n.type = 'homi_invite_accepted' then '/homi-house'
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

-- 3. Email: the accept alert joins the notices that matter ---------------------------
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
                      'homi_invite', 'homi_invite_accepted') then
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

-- 4. An accepted invite tells the person who sent it ------------------------------
create or replace function private.notify_on_homi_invite_accepted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.status is distinct from 'pending' or new.status <> 'accepted' then
    return new;
  end if;
  perform public.enqueue_notification(
    new.from_user_id, 'homi_invite_accepted',
    jsonb_build_object('invite_id', new.id));
  return new;
end;
$$;

revoke all on function private.notify_on_homi_invite_accepted() from public, anon, authenticated;

drop trigger if exists homi_house_invites_notify_accepted on public.homi_house_invites;
create trigger homi_house_invites_notify_accepted
  after update of status on public.homi_house_invites
  for each row execute function private.notify_on_homi_invite_accepted();

commit;
