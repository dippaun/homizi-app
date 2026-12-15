-- HOM-86: friendly match reasons for owners, brokers and PG owners.
--
-- PENDING. Apply only with Deep's yes for this exact migration.
--
-- What this adds (additive; nothing existing is replaced):
--   1. private.host_safe_factors(jsonb, boolean): turns the rules engine's own
--      factors for one seeker + one home into an owner-safe list. Pure.
--   2. private.host_view_factors(uuid, uuid): runs private.flat_fit_as for that
--      seeker and the owner's home, then applies (1). Returns [] unless the
--      caller owns the home and the seeker has not hidden from hosts.
--   3. public.seeker_fit_reasons_for_host(uuid[]): the same rows as
--      public.seeker_fit_for_host (it calls it) plus listing_title and factors.
--
-- Scores cannot move: seeker_fit_for_host, flat_fit, flat_fit_as, fit_result,
-- home_side_fit and mutual_fit are not touched, and the new function reads
-- score, band, estimated and misses_must straight from seeker_fit_for_host.
-- It keeps the seeker's own city rule, blocks and "best home" choice.
--
-- What an owner never receives: the seeker's budget figures, their wanted
-- areas, commute minutes, office address or coordinates, exact move-in day,
-- exact weights, must-have flags, learned multipliers, phone, email, salary,
-- age or date of birth. The "verified" factor (the seeker's own priority) is
-- left out, and so is "commute" unless the seeker chose to show their office
-- on their profile (account_offices.show_on_profile).

-- ------------------------------------------------------------------ 1
create or replace function private.host_safe_factors(p_factors jsonb, p_show_office boolean)
returns jsonb
language sql
stable
set search_path = ''
as $fn$
  select coalesce(jsonb_agg(m.item order by m.ord), '[]'::jsonb)
    from (
      select x.ord,
             jsonb_build_object(
               'key', x.e ->> 'key',
               'state', x.e ->> 'state',
               'credit', x.e -> 'credit',
               -- coarse importance only; the seeker's exact weights stay private
               'weight_tier', case when (x.e ->> 'weight')::numeric >= 18 then 'high'
                                   when (x.e ->> 'weight')::numeric >= 10 then 'medium'
                                   else 'low' end,
               -- true only for rules the HOST set: household, and pets / non-veg
               -- when the host explicitly said no. Never the seeker's must-haves.
               'host_rule', coalesce(
                   (x.e ->> 'key') = 'household'
                   or ((x.e ->> 'key') in ('pets', 'food') and (x.e -> 'theirs') = 'false'::jsonb),
                   false),
               -- the seeker's side, cut down to what an owner may read
               'mine', case
                   when x.e ->> 'state' = 'gap' then null
                   else case x.e ->> 'key'
                          when 'budget'   then null  -- relation only, never the figure
                          when 'location' then null  -- the host's own locality is in "theirs"
                          when 'commute'  then null  -- no minutes, no office
                          when 'move_in'  then to_jsonb(to_char((x.e ->> 'mine')::date, 'YYYY-MM'))
                          when 'amenities' then to_jsonb(jsonb_array_length(x.e -> 'mine'))
                          else x.e -> 'mine' end
                   end,
               -- the host's own home values
               'theirs', case when x.e ->> 'key' = 'commute' then null else x.e -> 'theirs' end,
               'gap_side', case
                   when x.e ->> 'state' <> 'gap' then null
                   when x.e ->> 'key' = 'commute' then 'unknown'
                   when mb.mine_blank and tb.theirs_blank then 'both'
                   when mb.mine_blank then 'seeker'
                   when tb.theirs_blank then 'home'
                   else 'rule' end
             ) as item
        from jsonb_array_elements(coalesce(p_factors, '[]'::jsonb)) with ordinality as x(e, ord)
        cross join lateral (
          select (x.e -> 'mine') is null
                 or (x.e -> 'mine') in ('null'::jsonb, '[]'::jsonb, '""'::jsonb, '"undisclosed"'::jsonb)
                 or ((x.e ->> 'key') = 'budget' and (x.e -> 'mine' ->> 1) is null) as mine_blank
        ) mb
        cross join lateral (
          select (x.e -> 'theirs') is null
                 or (x.e -> 'theirs') in ('null'::jsonb, '[]'::jsonb, '""'::jsonb) as theirs_blank
        ) tb
       where (x.e ->> 'key') <> 'verified'  -- the seeker's own priority, not the owner's business
         and not ((x.e ->> 'key') = 'commute' and not coalesce(p_show_office, false))
    ) m
$fn$;

-- ------------------------------------------------------------------ 2
create or replace function private.host_view_factors(p_seeker uuid, p_listing uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_host    uuid := auth.uid();
  v_prop    public.properties;
  v_show    boolean;
  v_factors jsonb;
begin
  if v_host is null then
    return '[]'::jsonb;
  end if;
  -- Only the caller's own home.
  select p.* into v_prop
    from public.properties p
   where p.id = p_listing and p.host_user_id = v_host;
  if v_prop.id is null then
    return '[]'::jsonb;
  end if;
  -- A seeker who switched off "visible to hosts" shows a score, never reasons.
  if exists (select 1 from public.role_tenant t
              where t.user_id = p_seeker and t.visible_to_hosts is false) then
    return '[]'::jsonb;
  end if;
  -- seeker_fit_for_host's own fallback: no home of this host in the seeker's
  -- city, so the row is 0%. Say only that.
  if lower(btrim(v_prop.city)) is distinct from (
       select lower(split_part(btrim(coalesce(t.search_city, '')), ',', 1))
         from public.role_tenant t where t.user_id = p_seeker) then
    return jsonb_build_array(jsonb_build_object(
      'key', 'location', 'state', 'miss', 'credit', 0, 'weight_tier', 'high',
      'host_rule', false, 'mine', null, 'theirs', v_prop.city, 'gap_side', null));
  end if;
  -- Same primary-office pick as flat_fit_as.
  select o.show_on_profile into v_show
    from public.account_offices o
   where o.user_id = p_seeker
   order by o.is_primary desc, o.updated_at desc
   limit 1;
  select f.factors into v_factors
    from private.flat_fit_as(p_seeker, array[p_listing]) f
   limit 1;
  return private.host_safe_factors(v_factors, coalesce(v_show, false));
end;
$fn$;

-- ------------------------------------------------------------------ 3
create or replace function public.seeker_fit_reasons_for_host(p_user_ids uuid[])
returns table(
  user_id       uuid,
  listing_id    uuid,
  listing_title text,
  score         integer,
  band          text,
  estimated     boolean,
  misses_must   boolean,
  factors       jsonb
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select s.user_id, s.listing_id, s.listing_title, s.score, s.band,
         s.estimated, s.misses_must,
         private.host_view_factors(s.user_id, s.listing_id)
    from public.seeker_fit_for_host(p_user_ids) s
$fn$;

revoke all on function public.seeker_fit_reasons_for_host(uuid[]) from public, anon;
grant execute on function public.seeker_fit_reasons_for_host(uuid[]) to authenticated;

revoke all on function private.host_safe_factors(jsonb, boolean) from public, anon, authenticated;
revoke all on function private.host_view_factors(uuid, uuid) from public, anon, authenticated;

comment on function public.seeker_fit_reasons_for_host(uuid[]) is
  'HOM-86: seeker_fit_for_host plus owner-safe factors (state, credit, weight_tier, host_rule, values) so an owner sees why a seeker fits their home. Scores are read from seeker_fit_for_host, never recomputed.';
