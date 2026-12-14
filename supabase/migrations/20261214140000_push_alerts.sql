-- HOM-68 part 1: push alerts.
-- Likes on a person now leave an in-app notice ('like'), so the receiver gets
-- a push. Push copy is built on the server from ids only: no phone number,
-- no message text, at most the sender's first name ("New message from
-- Priya"). A message push is skipped while the receiver is active (the last
-- 2 minutes). notification_preferences still decides every push.
-- Delivery reads the send-push URL and secret from Supabase Vault
-- (push_function_url, push_webhook_secret) and needs pg_net. Without them the
-- trigger still no-ops and the in-app inbox is unchanged.

create extension if not exists pg_net;

-- 1. A 'like' notice carries only the interest id.
alter table public.notifications drop constraint if exists notifications_type;
alter table public.notifications add constraint notifications_type check (
  type = any (array[
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like'
  ]::text[])
);

alter table public.notifications drop constraint if exists notifications_payload;
alter table public.notifications add constraint notifications_payload check (
  ((((jsonb_typeof(payload_minimal) = 'object'::text) AND (payload_minimal ? 'match_id'::text) AND ((((payload_minimal - 'match_id'::text) - 'visit_id'::text) - 'conversation_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'match_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text) AND ((NOT (payload_minimal ? 'visit_id'::text)) OR ((payload_minimal ->> 'visit_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text)) AND ((NOT (payload_minimal ? 'conversation_id'::text)) OR ((payload_minimal ->> 'conversation_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text))) OR ((jsonb_typeof(payload_minimal) = 'object'::text) AND ((payload_minimal - 'property_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'property_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text)) OR ((jsonb_typeof(payload_minimal) = 'object'::text) AND ((payload_minimal - 'deposit_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'deposit_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text)) OR ((jsonb_typeof(payload_minimal) = 'object'::text) AND ((payload_minimal - 'saved_search_id'::text) = '{}'::jsonb) AND ((payload_minimal ->> 'saved_search_id'::text) ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'::text))))
  or (
    jsonb_typeof(payload_minimal) = 'object'
    and (payload_minimal - 'interest_id') = '{}'::jsonb
    and (payload_minimal ->> 'interest_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
  )
);

create or replace function public.notification_category(p_type text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_type in ('match', 'like') then 'matches'
    when p_type = 'message' then 'chat'
    when p_type in (
      'visit_requested', 'visit_accepted', 'visit_declined', 'visit_cancelled'
    ) then 'visits'
    when p_type in (
      'listing_interest', 'photo_request', 'saved_search_match'
    ) then 'listings'
    else 'system'
  end;
$$;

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
  foreach v_key in array array['saved_search_id', 'property_id', 'deposit_id', 'interest_id']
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

create or replace function public.enqueue_notification(
  p_user_id uuid,
  p_type text,
  p_payload jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_user_id is null then
    return;
  end if;
  if p_type not in (
    'match', 'message', 'visit_requested', 'visit_accepted', 'visit_declined',
    'visit_cancelled', 'listing_interest', 'photo_request', 'deposit_reminder',
    'saved_search_match', 'like'
  ) then
    return;
  end if;
  if not public.notification_allowed(p_user_id, p_type) then
    return;
  end if;
  if p_type = 'saved_search_match' then
    if not (p_payload ? 'saved_search_id' and (p_payload - 'saved_search_id') = '{}'::jsonb) then
      return;
    end if;
  elsif p_type in ('listing_interest', 'photo_request') then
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
$$;

revoke all on function public.enqueue_notification(uuid, text, jsonb) from public, anon, authenticated;

-- 2. A like on a person tells that person. A like that makes a match is
-- covered by the match notice, so it is not sent twice.
create or replace function private.notify_on_user_like()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.action is distinct from 'like'::public.interest_action
     or new.target_type is distinct from 'user'::public.interest_target_type
     or new.target_id = new.actor_user_id then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.action is not distinct from new.action then
    return new;
  end if;
  if exists (
    select 1 from public.blocks b
    where (b.blocker_id = new.actor_user_id and b.blocked_user_id = new.target_id)
       or (b.blocker_id = new.target_id and b.blocked_user_id = new.actor_user_id)
  ) then
    return new;
  end if;
  if exists (
    select 1 from public.matches m
    where m.status = 'active'::public.match_status
      and (
        (m.participant_a = new.actor_user_id and m.participant_b = new.target_id)
        or (m.participant_a = new.target_id and m.participant_b = new.actor_user_id)
      )
  ) then
    return new;
  end if;
  if exists (
    select 1 from public.notifications n
    where n.user_id = new.target_id
      and n.type = 'like'
      and n.payload_minimal ->> 'interest_id' = new.id::text
      and n.created_at > now() - interval '1 day'
  ) then
    return new;
  end if;
  perform public.enqueue_notification(
    new.target_id, 'like', jsonb_build_object('interest_id', new.id)
  );
  return new;
end;
$$;

revoke all on function private.notify_on_user_like() from public, anon, authenticated;

drop trigger if exists notifications_on_user_like on public.interests;
create trigger notifications_on_user_like
  after insert or update of action on public.interests
  for each row execute function private.notify_on_user_like();

-- 3. Activity. Part 2 adds profiles.last_active_at and widens this check.
create or replace function private.recently_active(p_user uuid, p_window interval)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.messages m
    where m.sender_id = p_user and m.created_at > now() - p_window
  ) or exists (
    select 1
    from public.messages m
    join public.conversation_members cm
      on cm.conversation_id = m.conversation_id and cm.user_id = p_user
    where m.sender_id <> p_user and m.read_at > now() - p_window
  );
$$;

revoke all on function private.recently_active(uuid, interval) from public, anon, authenticated;

-- 4. Which notices may be pushed.
create or replace function public.push_allowed(p_user_id uuid, p_type text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_user_id is null or p_type not in (
    'like', 'match', 'message', 'listing_interest', 'visit_requested',
    'visit_accepted', 'visit_declined', 'visit_cancelled'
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
$$;

revoke all on function public.push_allowed(uuid, text) from public, anon, authenticated;
grant execute on function public.push_allowed(uuid, text) to service_role;

-- 5. Push copy for one notice. Ids in, short words out. A name is the
-- first word of the public name and is dropped if it looks like contact
-- details. Members cannot call this.
create or replace function public.push_payload(p_notification_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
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
  if v_n.type = 'listing_interest' then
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
    else 'Visit update on HOMIZI'
  end;
  v_body := case v_n.type
    when 'like' then 'Open HOMIZI to see who.'
    when 'match' then 'Say hello in HOMIZI.'
    when 'message' then 'Open the chat in HOMIZI.'
    when 'listing_interest' then 'Open HOMIZI to see who.'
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
      else '/notifications'
    end
  );
end;
$$;

revoke all on function public.push_payload(uuid) from public, anon, authenticated;
grant execute on function public.push_payload(uuid) to service_role;

-- 6. The trigger reads the URL and secret from Vault (or the older
-- app.settings), then hands the notice id to send-push. It never blocks
-- the insert.
create or replace function public.notify_push_on_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
begin
  v_url := nullif(current_setting('app.settings.push_function_url', true), '');
  v_secret := nullif(current_setting('app.settings.push_webhook_secret', true), '');
  if (v_url is null or v_secret is null)
     and to_regclass('vault.decrypted_secrets') is not null then
    begin
      execute $q$
        select
          max(decrypted_secret) filter (where name = 'push_function_url'),
          max(decrypted_secret) filter (where name = 'push_webhook_secret')
        from vault.decrypted_secrets
        where name in ('push_function_url', 'push_webhook_secret')
      $q$ into v_url, v_secret;
    exception
      when others then
        return new;
    end;
  end if;
  if v_url is null or v_secret is null then
    return new;
  end if;
  if to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then
    return new;
  end if;
  if not public.push_allowed(new.user_id, new.type) then
    return new;
  end if;
  begin
    perform net.http_post(
      url := v_url,
      body := jsonb_build_object(
        'notification_id', new.id,
        'user_id', new.user_id,
        'type', new.type
      ),
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-homizi-push-secret', v_secret
      )
    );
  exception
    when others then
      return new;
  end;
  return new;
end;
$$;

revoke all on function public.notify_push_on_notification() from public, anon, authenticated;
