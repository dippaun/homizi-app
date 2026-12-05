-- Live two-account fixes. Additive only.
-- listing_viewers uses viewed_on (listing_views has no created_at).
-- host_live_seekers stays in the caller's city.
-- Accurate matching is asked after a listing is posted, not during sign-up.

begin;

create or replace function public.listing_viewers(p_property_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
  v_host uuid;
  v_rows jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  select host_user_id into v_host
  from public.properties
  where id = p_property_id;
  if v_host is null or v_host <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'not_owner');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'user_id', v.viewer_id,
    'display_name', coalesce(
      nullif(btrim(mp.public_name), ''),
      nullif(btrim(pr.display_name), ''),
      ''
    ),
    'viewed_on', v.viewed_on
  ) order by v.viewed_on desc), '[]'::jsonb)
  into v_rows
  from (
    select viewer_id, max(viewed_on) as viewed_on
    from public.listing_views
    where property_id = p_property_id
    group by viewer_id
    order by max(viewed_on) desc
    limit 50
  ) v
  left join public.member_profile mp on mp.user_id = v.viewer_id
  left join public.profiles pr on pr.user_id = v.viewer_id;
  return jsonb_build_object('ok', true, 'viewers', v_rows);
end;
$fn$;

create or replace function public.host_live_seekers()
returns table(user_id uuid, display_name text, occupation text, avatar_path text, city text,
              localities text[], budget_min_inr integer, budget_max_inr integer,
              property_types text[], room_type text[], move_in_date date)
language sql stable security definer
set search_path = public
as $$
  with caller as (
    select lower(split_part(btrim(coalesce(
      nullif(btrim(rt.search_city), ''),
      nullif(btrim(ai.current_city), ''),
      ''
    )), ',', 1)) as city
    from (select auth.uid() as uid) me
    left join public.role_tenant rt on rt.user_id = me.uid
    left join public.account_identity ai on ai.user_id = me.uid
  )
  select b.user_id,
         b.public_name,
         b.occupation_type,
         b.avatar_path,
         coalesce(b.city, ''),
         coalesce(b.localities, '{}'::text[]),
         b.budget_min_inr,
         b.budget_max_inr,
         coalesce(b.looking_for, '{}'::text[]),
         '{}'::text[],
         b.move_in_date
  from public.tenant_brief b
  cross join caller c
  where auth.uid() is not null
    and b.user_id <> auth.uid()
    and c.city <> ''
    and lower(split_part(btrim(coalesce(b.city, '')), ',', 1)) = c.city;
$$;

create or replace function public.get_registration_plan(
  p_role public.registration_role,
  p_after_post boolean
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  s      public.registration_steps;
  f      public.registration_fields;
  steps  jsonb := '[]';
  fields jsonb;
  req    boolean;
  st     jsonb;
  done   boolean;
  nxt    jsonb;
  total  int := 0;
  ok     int := 0;
begin
  for s in
    select * from public.registration_steps
     where p_role = any (asked_for)
       and (p_after_post or s.step_key <> 'owner_match')
     order by sort_order
  loop
    fields := '[]';
    done := true;
    for f in select * from public.registration_fields
              where step_key = s.step_key and p_role = any (asked_for)
              order by sort_order, field_key loop
      continue when not public.registration_condition(f.show_if);
      req := p_role = any (f.required_for) and public.registration_condition(f.required_if);
      st  := public.registration_field_state(f.field_key);
      total := total + 1;
      if st ->> 'state' = 'answered' then ok := ok + 1; end if;
      if req and st ->> 'state' <> 'answered' then done := false; end if;
      if nxt is null and f.input_type not in ('consent','kyc','photo','phone','email')
         and (st ->> 'state' = 'prefilled' or (req and st ->> 'state' = 'empty')) then
        nxt := jsonb_build_object('step', s.step_key, 'key', f.field_key);
      end if;
      fields := fields || jsonb_build_object(
        'key', f.field_key, 'label', f.label, 'help', f.help_text,
        'input', f.input_type, 'options', f.options, 'validation', f.validation,
        'required', req, 'value', st -> 'value', 'state', st ->> 'state',
        'default', st -> 'default', 'default_source', st ->> 'default_source');
    end loop;
    continue when jsonb_array_length(fields) = 0;
    steps := steps || jsonb_build_object(
      'step', s.step_key, 'title', s.title, 'subtitle', s.subtitle,
      'shared', s.is_shared, 'complete', done, 'fields', fields);
  end loop;

  return jsonb_build_object(
    'role', p_role,
    'status', (select status from public.account_roles where user_id = auth.uid() and role = p_role),
    'next', nxt,
    'progress', jsonb_build_object('answered', ok, 'total', total),
    'steps', steps,
    'documents', coalesce((
      select jsonb_agg(jsonb_build_object(
               'type', d.doc_type, 'label', d.label, 'accepted', d.accepted,
               'required', d.required, 'any_of_group', d.any_of_group,
               'uploaded', exists (select 1 from public.role_documents r
                                    where r.user_id = auth.uid() and r.role = p_role
                                      and r.doc_type = d.doc_type
                                      and r.status in ('uploaded','under_review','verified')))
             order by d.required desc, d.doc_type)
        from public.registration_documents d
       where d.role = p_role and public.registration_condition(d.show_if)), '[]'));
end;
$$;

create or replace function public.get_registration_plan(p_role public.registration_role)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select public.get_registration_plan(p_role, false);
$$;

revoke all on function public.get_registration_plan(public.registration_role, boolean)
  from public, anon;
grant execute on function public.get_registration_plan(public.registration_role, boolean)
  to authenticated;

-- Phone, email, consent, office, photo and identity stay on the one plan.
-- save_registration_answer refuses those screens; this writes the same tables.
create or replace function public.save_linked_registration_answer(
  p_role public.registration_role,
  p_field text,
  p_value jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  uid uuid := auth.uid();
  f public.registration_fields;
  v_text text;
  v_bool boolean;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  select * into f from public.registration_fields where field_key = p_field;
  if not found or not (p_role = any (f.asked_for)) then
    raise exception 'This question is not asked for %', p_role using errcode = '22023';
  end if;
  if not public.registration_condition(f.show_if) then
    raise exception 'This question does not apply to your answers' using errcode = '22023';
  end if;
  perform public.start_role_registration(p_role);
  v_text := nullif(btrim(p_value #>> '{}'), '');
  if p_value = 'null'::jsonb then
    v_text := null;
  end if;

  if f.store_table = 'account_consents' then
    v_bool := p_value = 'true'::jsonb;
    if v_bool then
      insert into public.account_consents (user_id, consent, policy_version)
      values (uid, f.store_column::public.consent_kind, '2026-10-17-dpdp')
      on conflict (user_id, consent, policy_version) do update
        set withdrawn_at = null;
    end if;
  elsif f.store_table = 'account_offices' then
    if v_text is null or char_length(v_text) < 2 then
      raise exception '"%" is required', f.label using errcode = '22023';
    end if;
    update public.account_offices
       set area = v_text, updated_at = now()
     where user_id = uid and is_primary;
    if not found then
      insert into public.account_offices (user_id, area, is_primary)
      values (uid, v_text, true);
    end if;
  elsif f.store_table = 'account_contacts' and f.store_column = 'mobile' then
    v_text := regexp_replace(coalesce(v_text, ''), '\D', '', 'g');
    if length(v_text) = 10 then
      v_text := '91' || v_text;
    end if;
    if v_text !~ '^91[6-9][0-9]{9}$' then
      raise exception '"%" needs an Indian mobile', f.label using errcode = '22023';
    end if;
    update public.account_contacts
       set mobile = '+' || v_text, updated_at = now()
     where user_id = uid;
  elsif f.store_table = 'identity_checks' and f.input_type = 'kyc' then
    if v_text is null or v_text not in ('pending', 'verified') then
      v_text := 'pending';
    end if;
    update public.identity_checks
       set status = v_text::public.kyc_status
     where user_id = uid;
  elsif f.input_type = 'photo' then
    if v_text is null or char_length(v_text) < 2 then
      raise exception '"%" is required', f.label using errcode = '22023';
    end if;
    execute format(
      'update public.%I set %I = $1 where user_id = $2',
      f.store_table, f.store_column
    ) using v_text, uid;
  else
    if v_text is null and f.input_type <> 'toggle' then
      raise exception '"%" is required', f.label using errcode = '22023';
    end if;
    if f.input_type = 'toggle' then
      execute format(
        'update public.%I set %I = $1 where user_id = $2',
        f.store_table, f.store_column
      ) using coalesce(p_value = 'true'::jsonb, false), uid;
    else
      execute format(
        'update public.%I set %I = $1 where user_id = $2',
        f.store_table, f.store_column
      ) using v_text, uid;
    end if;
  end if;

  insert into public.registration_events (user_id, role, field_key, kind)
  values (uid, p_role, p_field, 'answered');
  return public.get_registration_plan(p_role);
end;
$fn$;

revoke all on function public.save_linked_registration_answer(public.registration_role, text, jsonb)
  from public, anon;
grant execute on function public.save_linked_registration_answer(public.registration_role, text, jsonb)
  to authenticated;

-- A photo can be added from the profile. Sign-up does not invent one.
update public.registration_fields
set required_for = '{}'
where field_key in ('selfie', 'avatar');

-- The app calls this as the signed-in user. It was an invoker, so a new
-- account could not insert its own account_identity row.
create or replace function public.start_role_registration(p_role public.registration_role)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  insert into public.account_identity (user_id) values (uid) on conflict do nothing;
  insert into public.account_contacts (user_id) values (uid) on conflict do nothing;
  insert into public.identity_checks (user_id) values (uid) on conflict do nothing;
  insert into public.account_roles (user_id, role) values (uid, p_role) on conflict do nothing;

  case p_role
    when 'tenant' then
      insert into public.role_tenant (user_id) values (uid) on conflict do nothing;
      insert into public.role_tenant_lifestyle (user_id) values (uid) on conflict do nothing;
    when 'owner' then
      insert into public.role_owner (user_id) values (uid) on conflict do nothing;
    when 'pg_owner' then
      insert into public.role_pg_owner (user_id) values (uid) on conflict do nothing;
    when 'broker' then
      insert into public.role_broker (user_id) values (uid) on conflict do nothing;
  end case;
end;
$$;

revoke all on function public.start_role_registration(public.registration_role) from public, anon;
grant execute on function public.start_role_registration(public.registration_role) to authenticated;

-- The signed-in app reads and writes its own rows on these tables.
-- RLS still limits each statement to auth.uid(). The privilege was missing,
-- so a new account could not select or save its lifestyle and identity.
grant select, insert, update on
  public.account_identity,
  public.account_contacts,
  public.account_consents,
  public.identity_checks,
  public.account_roles,
  public.account_offices,
  public.role_tenant,
  public.role_tenant_lifestyle,
  public.role_owner,
  public.role_pg_owner,
  public.role_broker
to authenticated;

grant select on
  public.registration_steps,
  public.registration_fields,
  public.registration_documents
to authenticated;

commit;
