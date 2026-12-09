-- Approved by Deep on 8 Dec 2026. Staging already has the bedroom_privacy column.
-- Supersedes the idea in 20261213140000_private_room_credits_room_in_flats.sql
-- (that file stays ON HOLD and must not be applied: shared-room posts are also
-- stored as room_in_2bhk, so it would credit shared bedrooms).
--
-- New question for every room poster: "Private bedroom or shared bedroom?"
-- It is stored in its own column, public.properties.bedroom_privacy
-- ('private' | 'shared' | null). It is never inferred from property_type.
-- Existing posts stay null (not answered) and show as a neutral gap.
--
-- Rules engine (private.flat_fit_as, the only place the kind-of-home factor is
-- computed): for a seeker who asked for "A private room", a room post is
--   Full  only when bedroom_privacy = 'private'
--   Miss  when bedroom_privacy = 'shared'
--   Gap   when bedroom_privacy is null (left out of the score)
-- "Room post" = property_type in (private_room, shared_room, room_in_2bhk,
-- room_in_3bhk, room_in_4bhk). Whole homes and PGs keep today's scoring.
-- Seekers who did not ask for a private room are scored exactly as before
-- (their other choices still match on property_type as today).

alter table public.properties
  add column if not exists bedroom_privacy text;

do $c$
begin
  if not exists (
    select 1 from pg_constraint
     where conrelid = 'public.properties'::regclass
       and conname = 'properties_bedroom_privacy_check'
  ) then
    alter table public.properties
      add constraint properties_bedroom_privacy_check
      check (bedroom_privacy is null or bedroom_privacy in ('private', 'shared'));
  end if;
end
$c$;

comment on column public.properties.bedroom_privacy is
  'Room poster answer to "Private bedroom or shared bedroom?": private, shared, or null when not answered. Never inferred from property_type.';

-- Same column-level rights the app already has on the other listing columns.
grant insert (bedroom_privacy), update (bedroom_privacy)
  on public.properties to authenticated;

do $mig$
declare
  def text := pg_get_functiondef('private.flat_fit_as'::regproc);
  old_credit text := $o$or ('private_room' = any(t.looking_for) and p.property_type::text = 'private_room')$o$;
  new_credit text := $n$or ('private_room' = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
                              and p.bedroom_privacy = 'private')$n$;
  old_theirs text := $o$'mine', to_jsonb(t.looking_for), 'theirs', p.property_type,$o$;
  new_theirs text := $n$'mine', to_jsonb(t.looking_for), 'theirs', case
          when 'private_room' = any(t.looking_for)
           and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
          then case p.bedroom_privacy when 'private' then to_jsonb('Private bedroom'::text)
                                      when 'shared' then to_jsonb('Shared bedroom'::text)
                                      else to_jsonb('Not answered'::text) end
          else to_jsonb(p.property_type) end,$n$;
  old_else text := $o$                              and p.property_type::text in ('private_room','shared_room')) then 1
                       else 0 end),
      -- BHK: whole homes only$o$;
  new_else text := $n$                              and p.property_type::text in ('private_room','shared_room')) then 1
                       -- a room post that never answered "Private bedroom or
                       -- shared bedroom?" is a gap for a private-room seeker
                       when ('private_room' = any(t.looking_for)
                              and p.property_type::text in ('private_room','shared_room','room_in_2bhk','room_in_3bhk','room_in_4bhk')
                              and p.bedroom_privacy is null) then null
                       else 0 end),
      -- BHK: whole homes only$n$;
  n int;
begin
  -- Already rewritten (staging has it): all three new snippets are present
  -- and no old one is left. Skip, so the file can be run again safely.
  if position(new_credit in def) > 0
     and position(new_theirs in def) > 0
     and position(new_else in def) > 0
     and position(old_credit in def) = 0 then
    raise notice 'flat_fit_as already has the bedroom_privacy rewrite; skipped';
    return;
  end if;
  n := (length(def) - length(replace(def, old_credit, ''))) / length(old_credit);
  if n <> 1 then
    raise exception 'flat_fit_as private_room credit found % times (expected 1); migration not applied', n;
  end if;
  n := (length(def) - length(replace(def, old_theirs, ''))) / length(old_theirs);
  if n <> 1 then
    raise exception 'flat_fit_as property_type theirs found % times (expected 1); migration not applied', n;
  end if;
  n := (length(def) - length(replace(def, old_else, ''))) / length(old_else);
  if n <> 1 then
    raise exception 'flat_fit_as property_type else found % times (expected 1); migration not applied', n;
  end if;
  def := replace(def, old_credit, new_credit);
  def := replace(def, old_theirs, new_theirs);
  def := replace(def, old_else, new_else);
  execute def;
end
$mig$;
