-- get_registration_plan: alias registration_steps so the owner_match filter reads the
-- table row, not the empty loop variable. Without it every role got an empty plan.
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
    select rs.* from public.registration_steps rs
     where p_role = any (rs.asked_for)
       and (p_after_post or rs.step_key <> 'owner_match')
     order by rs.sort_order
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
