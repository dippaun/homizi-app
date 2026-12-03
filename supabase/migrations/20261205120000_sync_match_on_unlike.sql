-- NOT APPLIED. The owner must review and apply this migration.
-- Do not run it from the app or from CI.
--
-- Mutual likes already create one match row in public.matches.
-- Removing the last like in either direction did not change that row, so
-- both people still saw an active match. This migration:
--   1. Reactivates the same row when the likes come back (no second match).
--   2. Sets status to unmatched when the likes are no longer mutual.
--   3. Notifies both people again when a match becomes active.
--   4. Lets a like land on a person who already has a roommate card.
--      create_interest previously required a published home or an active
--      tenant role, so a roommate the app already shows could be rejected.
--
-- The client copy of the pair rule is lib/features/likes/match_pair.dart.

create or replace function public._try_mutual_match(p_left uuid, p_right uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_low uuid;
  v_high uuid;
  v_match public.matches;
begin
  if p_left is null or p_right is null or p_left = p_right then
    return jsonb_build_object('ok', false, 'error', 'invalid_pair');
  end if;

  if p_left < p_right then
    v_low := p_left;
    v_high := p_right;
  else
    v_low := p_right;
    v_high := p_left;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_low::text || ':' || v_high::text, 0));

  select * into v_match
  from public.matches
  where participant_a = v_low and participant_b = v_high;

  if found and v_match.status = 'blocked' then
    return jsonb_build_object(
      'ok', false,
      'error', 'blocked',
      'match_id', v_match.id,
      'status', v_match.status
    );
  end if;

  if not public._has_like_toward_user(p_left, p_right)
     or not public._has_like_toward_user(p_right, p_left) then
    return jsonb_build_object(
      'ok', false,
      'error', 'no_reciprocal',
      'match_id', case when found then v_match.id else null end,
      'status', case when found then v_match.status else null end
    );
  end if;

  if exists (
    select 1 from public.users
    where id in (p_left, p_right) and status <> 'active'
  ) then
    return jsonb_build_object('ok', false, 'error', 'inactive_user');
  end if;

  if exists (
    select 1 from public.blocks
    where (blocker_id = p_left and blocked_user_id = p_right)
       or (blocker_id = p_right and blocked_user_id = p_left)
  ) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;

  if found then
    if v_match.status is distinct from 'active' then
      update public.matches
      set status = 'active',
          updated_at = now()
      where id = v_match.id
      returning * into v_match;
      return jsonb_build_object(
        'ok', true,
        'match_id', v_match.id,
        'status', v_match.status,
        'idempotent', false
      );
    end if;
    return jsonb_build_object(
      'ok', true,
      'match_id', v_match.id,
      'status', v_match.status,
      'idempotent', true
    );
  end if;

  insert into public.matches (participant_a, participant_b)
  values (v_low, v_high)
  on conflict (participant_a, participant_b) do nothing
  returning * into v_match;

  if v_match.id is null then
    select * into v_match
    from public.matches
    where participant_a = v_low and participant_b = v_high;
  end if;

  return jsonb_build_object(
    'ok', true,
    'match_id', v_match.id,
    'status', v_match.status,
    'idempotent', false
  );
end;
$$;

-- Unmatch is not on _try_mutual_match. That function is executable by
-- authenticated, and a caller must not be able to unmatch two other people.
create or replace function private.drop_match_if_unreciprocated(
  p_left uuid,
  p_right uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_low uuid;
  v_high uuid;
begin
  if p_left is null or p_right is null or p_left = p_right then
    return;
  end if;
  if p_left < p_right then
    v_low := p_left;
    v_high := p_right;
  else
    v_low := p_right;
    v_high := p_left;
  end if;

  if public._has_like_toward_user(p_left, p_right)
     and public._has_like_toward_user(p_right, p_left) then
    return;
  end if;

  update public.matches
  set status = 'unmatched',
      updated_at = now()
  where participant_a = v_low
    and participant_b = v_high
    and status = 'active';
end;
$$;

revoke all on function private.drop_match_if_unreciprocated(uuid, uuid)
  from public, anon, authenticated;

create or replace function private.interests_try_mutual_match()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.interests;
  v_owner uuid;
begin
  if tg_op = 'DELETE' then
    v_row := old;
  else
    v_row := new;
  end if;

  if tg_op = 'INSERT' and v_row.action is distinct from 'like'::public.interest_action then
    return v_row;
  end if;
  if tg_op = 'UPDATE'
     and old.action is distinct from 'like'::public.interest_action
     and new.action is distinct from 'like'::public.interest_action then
    return new;
  end if;

  if v_row.target_type = 'property' then
    select p.host_user_id into v_owner
    from public.properties p
    where p.id = v_row.target_id;
  elsif v_row.target_type = 'listing_requirement' then
    select rt.user_id into v_owner
    from public.role_tenant rt
    where rt.user_id = v_row.target_id;
    if v_owner is null then
      select r.user_id into v_owner
      from public.listing_requirements r
      where r.id = v_row.target_id;
    end if;
  elsif v_row.target_type = 'user' then
    v_owner := v_row.target_id;
  end if;

  if v_owner is null or v_owner = v_row.actor_user_id then
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  -- The like row is already gone on DELETE, so the drop sees the new set.
  perform private.drop_match_if_unreciprocated(v_row.actor_user_id, v_owner);
  perform public._try_mutual_match(v_row.actor_user_id, v_owner);
  return case when tg_op = 'DELETE' then old else new end;
end;
$$;

revoke all on function private.interests_try_mutual_match() from public, anon, authenticated;

drop trigger if exists interests_try_mutual_match on public.interests;
create trigger interests_try_mutual_match
  after insert or update of action or delete on public.interests
  for each row execute function private.interests_try_mutual_match();

create or replace function public.notify_on_match()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_payload jsonb;
begin
  if new.status <> 'active' then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.status = 'active' then
    return new;
  end if;
  v_payload := jsonb_build_object('match_id', new.id);
  perform public.enqueue_notification(new.participant_a, 'match', v_payload);
  perform public.enqueue_notification(new.participant_b, 'match', v_payload);
  return new;
end;
$$;

drop trigger if exists notifications_on_match on public.matches;
create trigger notifications_on_match
  after insert or update of status on public.matches
  for each row
  execute function public.notify_on_match();

-- A roommate card is already a public profile. create_interest rejected
-- that person unless they also had a published home or an active tenant role.
create or replace function public.create_interest(
  p_target_type public.interest_target_type,
  p_target_id uuid,
  p_action public.interest_action
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
  v_visible boolean := false;
  v_found boolean := false;
  v_existing uuid;
  v_id uuid;
  v_match jsonb := null;
  v_recent bigint;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  if p_target_type = 'property' then
    select host_user_id, status = 'published', true
      into v_owner, v_visible, v_found
    from public.properties
    where id = p_target_id;
  elsif p_target_type = 'listing_requirement' then
    select rt.user_id, true, true
      into v_owner, v_visible, v_found
    from public.role_tenant rt
    join public.account_roles ar
      on ar.user_id = rt.user_id and ar.role = 'tenant' and ar.status = 'active'
    where rt.user_id = p_target_id;
  elsif p_target_type = 'user' then
    select p_target_id, exists (
      select 1 from public.properties p
      where p.host_user_id = p_target_id and p.status = 'published'
      union all
      select 1
      from public.role_tenant rt
      join public.account_roles ar
        on ar.user_id = rt.user_id and ar.role = 'tenant' and ar.status = 'active'
      where rt.user_id = p_target_id
      union all
      select 1
      from public.roommate_card c
      where c.user_id = p_target_id
    ), exists (select 1 from public.users u where u.id = p_target_id)
      into v_owner, v_visible, v_found;
  end if;

  if not coalesce(v_found, false) then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_owner = v_uid then
    return jsonb_build_object('ok', false, 'error', 'self');
  end if;
  if not v_visible then
    return jsonb_build_object('ok', false, 'error', 'not_visible');
  end if;
  if exists (
    select 1 from public.blocks
    where (blocker_id = v_uid and blocked_user_id = v_owner)
       or (blocker_id = v_owner and blocked_user_id = v_uid)
  ) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;

  select count(*) into v_recent
  from public.interests
  where actor_user_id = v_uid
    and created_at > now() - interval '1 hour';
  if v_recent >= 200 then
    return jsonb_build_object('ok', false, 'error', 'rate_limited');
  end if;

  select id into v_existing
  from public.interests
  where actor_user_id = v_uid
    and target_type = p_target_type
    and target_id = p_target_id
    and action = p_action;

  if v_existing is not null then
    update public.interests set updated_at = now() where id = v_existing;
    if p_action = 'like' then
      v_match := public._try_mutual_match(v_uid, v_owner);
    end if;
    return jsonb_build_object(
      'ok', true,
      'interest_id', v_existing,
      'idempotent', true,
      'match', v_match
    );
  end if;

  if p_action in ('like', 'pass') then
    delete from public.interests
    where actor_user_id = v_uid
      and target_type = p_target_type
      and target_id = p_target_id
      and action in ('like', 'pass');
  end if;

  insert into public.interests (actor_user_id, target_type, target_id, action)
  values (v_uid, p_target_type, p_target_id, p_action)
  returning id into v_id;

  if p_action = 'like' then
    v_match := public._try_mutual_match(v_uid, v_owner);
  end if;

  return jsonb_build_object(
    'ok', true,
    'interest_id', v_id,
    'idempotent', false,
    'match', v_match
  );
end;
$$;

revoke all on function public.create_interest(public.interest_target_type, uuid, public.interest_action) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function public.create_interest(public.interest_target_type, uuid, public.interest_action) from anon;
  end if;
end $$;
grant execute on function public.create_interest(public.interest_target_type, uuid, public.interest_action) to authenticated;
