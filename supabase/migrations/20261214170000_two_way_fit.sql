-- HOM-68 part 4: two-way fit for ordering, learned rank weights, Today's best pick.
--
-- Order only. The match % a card shows still comes from flat_fit / flatmate_fit
-- / seeker_fit_for_host, unchanged. Two-way fit and learned weights only decide
-- which card comes first.

-- 1) The home's side of a home match: how well the seeker fits the home's own
-- rules (food, pets, who the home is for). Taken from the rules engine's
-- factors; only answered factors count. Null when nothing is comparable.
create or replace function private.home_side_fit(p_factors jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when sum((f ->> 'weight')::numeric) > 0
              then round(100 * sum((f ->> 'weight')::numeric * (f ->> 'credit')::numeric)
                         / sum((f ->> 'weight')::numeric))::integer
         end
  from jsonb_array_elements(coalesce(p_factors, '[]'::jsonb)) f
  where f ->> 'key' in ('food', 'pets', 'household')
    and jsonb_typeof(f -> 'credit') = 'number'
    and jsonb_typeof(f -> 'weight') = 'number';
$$;

revoke all on function private.home_side_fit(jsonb) from public, anon, authenticated;

-- least(seeker -> home, home -> seeker), from one flat_fit row.
create or replace function private.mutual_from(p_score integer, p_factors jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_score is null then null
              else least(p_score, coalesce(private.home_side_fit(p_factors), p_score)) end;
$$;

revoke all on function private.mutual_from(integer, jsonb) from public, anon, authenticated;

-- 2) Two-way fit. kind 'listing': a = seeker, b = home.
-- kind 'flatmate': a and b are people. kind 'seeker': a = host, b = seeker
-- (best of the host's live homes in the seeker's city).
create or replace function private.mutual_fit(p_a uuid, p_b uuid, p_kind text)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_f record;
  v_mine jsonb;
  v_theirs jsonb;
  v_one integer;
  v_two integer;
  v_out integer;
begin
  if p_a is null or p_b is null or p_a = p_b then
    return null;
  end if;
  if p_kind = 'listing' then
    select f.score, f.factors into v_f
    from private.flat_fit_as(p_a, array[p_b]) f
    limit 1;
    if not found then
      return null;
    end if;
    return private.mutual_from(v_f.score, v_f.factors);
  elsif p_kind = 'flatmate' then
    if not private.same_search_city(p_a, p_b) then
      return 0;
    end if;
    v_mine := private.mate_direction(p_a, p_b);
    v_theirs := private.mate_direction(p_b, p_a);
    v_one := (v_mine ->> 'score')::integer;
    v_two := (v_theirs ->> 'score')::integer;
    v_out := case when v_one is null then v_two
                  when v_two is null then v_one
                  else least(v_one, v_two) end;
    if coalesce((v_mine ->> 'misses_must')::boolean, false)
       or coalesce((v_theirs ->> 'misses_must')::boolean, false) then
      v_out := least(v_out, 49);
    end if;
    return v_out;
  elsif p_kind = 'seeker' then
    select max(private.mutual_from(f.score, f.factors)) into v_out
    from public.properties pr
    cross join lateral private.flat_fit_as(p_b, array[pr.id]) f
    where pr.host_user_id = p_a
      and pr.status = 'published'::public.listing_status
      and (pr.published_until is null or pr.published_until > now())
      and private.same_city(pr.city, private.person_city(p_b));
    return v_out;
  end if;
  raise exception 'Unknown fit kind.' using errcode = '22023';
end;
$$;

revoke all on function private.mutual_fit(uuid, uuid, text) from public, anon, authenticated;

-- 3) Learned rank weights, one per person per home feature, 0.5..1.5.
create table if not exists public.user_rank_weights (
  user_id uuid not null references public.users (id) on delete cascade,
  feature text not null,
  weight numeric(3, 2) not null default 1,
  passes integer not null default 0,
  positives integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, feature),
  constraint user_rank_weights_bounds check (weight between 0.5 and 1.5)
);

comment on table public.user_rank_weights is
  'Per-person ordering weights for home features, learned from passes, likes and detail views. Order only; never changes the match %.';

alter table public.user_rank_weights enable row level security;

drop policy if exists user_rank_weights_own on public.user_rank_weights;
create policy user_rank_weights_own on public.user_rank_weights
  for select to authenticated
  using (user_id = auth.uid());

revoke all on public.user_rank_weights from anon, authenticated;
grant select on public.user_rank_weights to authenticated;
grant all on public.user_rank_weights to service_role;

-- The features a home is learned on. Only facts the owner actually entered.
create or replace function private.listing_features(p_listing uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array_remove(array[
           case when p.furnishing is not null then 'furnishing:' || p.furnishing::text end,
           case when p.property_type is not null then 'type:' || p.property_type::text end,
           case when p.parking is not null then 'parking:' || p.parking::text end,
           case when p.pets_allowed is not null then 'pets:' || p.pets_allowed::text end,
           case when p.non_veg_allowed is not null then 'non_veg:' || p.non_veg_allowed::text end,
           case when p.gated_society is not null then 'gated:' || p.gated_society::text end,
           case when nullif(btrim(p.bedroom_privacy), '') is not null then 'privacy:' || p.bedroom_privacy end
         ], null)
  from public.properties p
  where p.id = p_listing;
$$;

revoke all on function private.listing_features(uuid) from public, anon, authenticated;

-- 5+ passes on homes with a feature lowers it 0.1 per extra pass; 5+ likes or
-- detail views (of homes not passed) raise it 0.05 each. Bounded 0.5..1.5.
create or replace function private.learn_rank_weights(p_user uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if p_user is null then
    return 0;
  end if;
  with acts as (
    select e.listing_id as pid, e.action
    from public.card_engagements e
    where e.actor_user_id = p_user
      and e.listing_id is not null
      and e.action in ('like', 'pass')
    union all
    select v.property_id, 'view'
    from public.listing_views v
    where v.viewer_id = p_user
      and not exists (
        select 1 from public.card_engagements e2
        where e2.actor_user_id = p_user
          and e2.listing_id = v.property_id
          and e2.action = 'pass'
      )
  ), feats as (
    select f.feature,
           count(*) filter (where a.action = 'pass')::integer as passes,
           count(*) filter (where a.action in ('like', 'view'))::integer as positives
    from acts a
    cross join lateral unnest(coalesce(private.listing_features(a.pid), '{}'::text[])) f(feature)
    group by f.feature
  )
  insert into public.user_rank_weights as w (user_id, feature, weight, passes, positives, updated_at)
  select p_user, feats.feature,
         greatest(0.5, least(1.5,
           1
           - case when feats.passes >= 5 then 0.1 * (feats.passes - 4) else 0 end
           + case when feats.positives >= 5 then 0.05 * (feats.positives - 4) else 0 end)),
         feats.passes, feats.positives, now()
  from feats
  on conflict (user_id, feature) do update
    set weight = excluded.weight,
        passes = excluded.passes,
        positives = excluded.positives,
        updated_at = now()
    where (w.weight, w.passes, w.positives) is distinct from (excluded.weight, excluded.passes, excluded.positives);
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function private.learn_rank_weights(uuid) from public, anon, authenticated;

create or replace function private.learn_on_engagement()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'listing_views' then
    perform private.learn_rank_weights(new.viewer_id);
  elsif new.listing_id is not null and new.action in ('like', 'pass') then
    perform private.learn_rank_weights(new.actor_user_id);
  end if;
  return null;
end;
$$;

revoke all on function private.learn_on_engagement() from public, anon, authenticated;

drop trigger if exists card_engagements_learn_weights on public.card_engagements;
create trigger card_engagements_learn_weights
  after insert or update of action on public.card_engagements
  for each row execute function private.learn_on_engagement();

drop trigger if exists listing_views_learn_weights on public.listing_views;
create trigger listing_views_learn_weights
  after insert on public.listing_views
  for each row execute function private.learn_on_engagement();

-- One ordering multiplier per person per home (product of its features' weights).
create or replace function private.rank_weight(p_user uuid, p_listing uuid)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(0.5, least(1.5, coalesce(exp(sum(ln(w.weight))), 1)))
  from public.user_rank_weights w
  where w.user_id = p_user
    and w.feature = any (coalesce(private.listing_features(p_listing), '{}'::text[]));
$$;

revoke all on function private.rank_weight(uuid, uuid) from public, anon, authenticated;

-- Learn once from what is already there.
select private.learn_rank_weights(u.actor_user_id)
from (select distinct e.actor_user_id from public.card_engagements e where e.listing_id is not null) u;

-- 4) deck_rank now orders by two-way fit (x learned weight for homes) + activity.
-- Same columns as before; the app is unchanged.
create or replace function public.deck_rank(p_kind text, p_ids uuid[])
returns table (id uuid, rank_key integer, visible boolean, active text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_ids uuid[] := coalesce(p_ids[1:300], '{}'::uuid[]);
begin
  if v_me is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if p_kind = 'listing' then
    return query
    with fit as (
      select f.listing_id, private.mutual_from(f.score, f.factors) as mutual
      from public.flat_fit(v_ids) f
    )
    select pr.id,
           (round(coalesce(fit.mutual, -1) * 10 * private.rank_weight(v_me, pr.id))
             + coalesce(private.activity_bonus(pr.host_user_id), 0))::integer,
           true,
           case
             when private.activity_bonus(pr.host_user_id) = 60 then 'today'
             when private.activity_bonus(pr.host_user_id) = 30 then 'week'
           end
    from public.properties pr
    left join fit on fit.listing_id = pr.id
    where pr.id = any (v_ids);
  elsif p_kind in ('flatmate', 'seeker') then
    return query
    with fit as (
      select f.user_id,
             case when f.score = 0 then 0
                  when f.misses_must then least(coalesce(least(f.my_side, f.their_side), f.my_side, f.their_side), 49)
                  else coalesce(least(f.my_side, f.their_side), f.my_side, f.their_side, f.score)
             end as mutual
      from public.flatmate_fit(v_ids) f
      where p_kind = 'flatmate'
      union all
      select s.user_id,
             coalesce(private.mutual_fit(v_me, s.user_id, 'seeker'), s.score) as mutual
      from public.seeker_fit_for_host(v_ids) s
      where p_kind = 'seeker'
    )
    select p.user_id,
           (coalesce(fit.mutual, -1) * 10 + coalesce(private.activity_bonus(p.user_id), 0))::integer,
           coalesce(private.last_seen(p.user_id) > now() - interval '30 days', true),
           case
             when p.last_active_at > now() - interval '1 day' then 'today'
             when p.last_active_at > now() - interval '7 days' then 'week'
           end
    from public.profiles p
    left join fit on fit.user_id = p.user_id
    where p.user_id = any (v_ids);
  else
    raise exception 'Unknown deck kind.' using errcode = '22023';
  end if;
end;
$$;

revoke all on function public.deck_rank(text, uuid[]) from public, anon;
grant execute on function public.deck_rank(text, uuid[]) to authenticated;

-- 5) One best pick for a person: a home in their city by two-way fit x weight;
-- if no home, a flatmate (for people open to flatmates) by two-way fit.
create or replace function private.best_pick_for(p_user uuid)
returns table (kind text, target uuid, score integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_city text := private.person_city(p_user);
  v_best record;
begin
  if p_user is null then
    return;
  end if;
  if v_city is not null then
    select f.listing_id, f.score into v_best
    from private.flat_fit_as(
      p_user,
      array(
        select pr.id
        from public.properties pr
        where pr.status = 'published'::public.listing_status
          and (pr.published_until is null or pr.published_until > now())
          and pr.host_user_id <> p_user
          and private.same_city(pr.city, v_city)
          and not exists (
            select 1 from public.interests i
            where i.actor_user_id = p_user
              and i.target_type = 'property'::public.interest_target_type
              and i.target_id = pr.id
          )
          and not exists (
            select 1 from public.card_engagements e
            where e.actor_user_id = p_user and e.listing_id = pr.id
          )
        limit 300
      )
    ) f
    where f.score is not null
    order by private.mutual_from(f.score, f.factors) * private.rank_weight(p_user, f.listing_id) desc,
             f.score desc, f.listing_id
    limit 1;
    if v_best.listing_id is not null then
      kind := 'listing';
      target := v_best.listing_id;
      score := v_best.score;
      return next;
      return;
    end if;
  end if;
  if not exists (
    select 1 from public.role_tenant t
    where t.user_id = p_user
      and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false)
  ) then
    return;
  end if;
  select c.user_id, private.mutual_fit(p_user, c.user_id, 'flatmate') as mutual into v_best
  from (
    select t.user_id
    from public.role_tenant t
    join public.profiles p on p.user_id = t.user_id
    where t.user_id <> p_user
      and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false)
      and coalesce(private.last_seen(t.user_id) > now() - interval '30 days', true)
      and private.same_search_city(p_user, t.user_id)
      and not exists (
        select 1 from public.blocks b
        where (b.blocker_id = p_user and b.blocked_user_id = t.user_id)
           or (b.blocker_id = t.user_id and b.blocked_user_id = p_user)
      )
      and not exists (
        select 1 from public.card_engagements e
        where e.actor_user_id = p_user and e.target_user_id = t.user_id
      )
      and not exists (
        select 1 from public.interests i
        where i.actor_user_id = p_user
          and i.target_type = 'user'::public.interest_target_type
          and i.target_id = t.user_id
      )
    order by p.last_active_at desc nulls last, t.user_id
    limit 100
  ) c
  order by 2 desc nulls last, c.user_id
  limit 1;
  if v_best.user_id is not null and v_best.mutual is not null then
    kind := 'flatmate';
    target := v_best.user_id;
    score := null;
    return next;
  end if;
end;
$$;

revoke all on function private.best_pick_for(uuid) from public, anon, authenticated;

create or replace function private.build_daily_picks(p_for_date date)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer := 0;
  v_seeker record;
  v_pick record;
begin
  for v_seeker in
    select p.user_id
    from public.profiles p
    where p.last_active_at > now() - interval '7 days'
      and exists (
        select 1 from public.account_roles r
        where r.user_id = p.user_id
          and r.role = 'tenant'::public.registration_role
          and r.status = 'active'::public.role_registration_status
      )
      and not exists (
        select 1 from public.daily_picks d
        where d.user_id = p.user_id and d.for_date = p_for_date
      )
  loop
    select b.kind, b.target, b.score into v_pick
    from private.best_pick_for(v_seeker.user_id) b
    limit 1;
    if v_pick.target is null then
      continue;
    end if;
    insert into public.daily_picks (user_id, for_date, kind, target, score)
    values (v_seeker.user_id, p_for_date, v_pick.kind, v_pick.target, v_pick.score)
    on conflict (user_id, for_date) do nothing;
    v_count := v_count + 1;
    v_pick := null;
  end loop;
  return v_count;
end;
$$;

revoke all on function private.build_daily_picks(date) from public, anon, authenticated;

-- 6) Today's best pick for the signed-in person. Today's built pick when it is
-- still live; otherwise worked out now (nothing is saved). Never another
-- city's home. The % shown on the card comes from flat_fit / flatmate_fit.
create or replace function public.my_best_pick()
returns table (kind text, target uuid, title text, locality text, city text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_kind text;
  v_target uuid;
begin
  if v_me is null
     or coalesce(current_setting('role', true), '') not in ('authenticated', 'anon') then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  select d.kind, d.target into v_kind, v_target
  from public.daily_picks d
  join lateral (select private.person_city(v_me) as c) me on true
  where d.user_id = v_me
    and d.for_date = private.ist_today()
    and (
      (d.kind = 'listing' and exists (
         select 1 from public.properties pr
         where pr.id = d.target
           and pr.status = 'published'::public.listing_status
           and (pr.published_until is null or pr.published_until > now())
           and private.same_city(pr.city, me.c)
           and not exists (
             select 1 from public.card_engagements e
             where e.actor_user_id = v_me and e.listing_id = pr.id
           )))
      or (d.kind = 'flatmate' and exists (
         select 1 from public.role_tenant t
         where t.user_id = d.target
           and coalesce(t.discoverable_as_flatmate, t.open_to_flatmates, false)
           and not exists (
             select 1 from public.blocks b
             where (b.blocker_id = v_me and b.blocked_user_id = d.target)
                or (b.blocker_id = d.target and b.blocked_user_id = v_me)
           )))
    );
  if v_target is null then
    select b.kind, b.target into v_kind, v_target
    from private.best_pick_for(v_me) b
    limit 1;
  end if;
  if v_target is null then
    return;
  end if;
  if v_kind = 'listing' then
    return query
    select 'listing'::text, pr.id, pr.title, pr.locality, pr.city
    from public.properties pr
    where pr.id = v_target;
  else
    return query
    select 'flatmate'::text, p.user_id,
           coalesce(nullif(btrim(p.first_name), ''), nullif(btrim(p.display_name), ''), 'Flatmate'),
           null::text,
           private.person_city(p.user_id)
    from public.profiles p
    where p.user_id = v_target;
  end if;
end;
$$;

revoke all on function public.my_best_pick() from public, anon;
grant execute on function public.my_best_pick() to authenticated;
