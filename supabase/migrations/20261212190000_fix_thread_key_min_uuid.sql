-- Fix: private.sync_thread_key() used min(uuid)/max(uuid), which Postgres
-- does not have, so every direct conversation insert failed (42883).
create or replace function private.sync_thread_key()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  conv uuid := coalesce(new.conversation_id, old.conversation_id);
  low uuid;
  high uuid;
  listed uuid;
  kind text;
  n int;
begin
  select count(*) into n
  from public.conversation_members m
  where m.conversation_id = conv;
  if n <> 2 then
    return null;
  end if;
  select (array_agg(m.user_id order by m.user_id))[1],
         (array_agg(m.user_id order by m.user_id desc))[1]
    into low, high
  from public.conversation_members m
  where m.conversation_id = conv;
  if low is null or high is null or low = high then
    return null;
  end if;
  select c.listing_id into listed
  from public.conversations c
  where c.id = conv;
  if listed is null then
    kind := 'none';
  else
    kind := coalesce(private.listing_kind_for(listed), 'property');
  end if;
  insert into public.thread_keys (conversation_id, user_low, user_high, listing_id, listing_kind)
  values (conv, low, high, listed, kind)
  on conflict (conversation_id) do update
    set listing_id = excluded.listing_id,
        listing_kind = excluded.listing_kind
  where public.thread_keys.user_low = excluded.user_low
    and public.thread_keys.user_high = excluded.user_high;
  return null;
exception when unique_violation then
  return null;
end;
$function$;
revoke all on function private.sync_thread_key() from public, anon, authenticated;
