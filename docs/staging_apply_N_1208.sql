-- Paste into the staging SQL editor (loraalfiuklespaldotd). Safe to run more than once.
-- 1) Bedroom privacy: staging already has the column; this makes sure the rules-engine part is in too.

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

-- 2) Mobile help text: no OTP is sent, so the question no longer says it is verified by OTP.

-- The sign-up mobile question said "Indian mobile, verified by OTP", but
-- no code is sent: phone OTP is not switched on for this project. The help
-- text now says what happens. Change it back when SMS OTP is live.
--
-- Approved by Deep on 8 Dec 2026. Paste docs/staging_apply_N_1208.sql on staging.
update public.registration_fields
   set help_text = 'Your 10-digit Indian mobile number.'
 where field_key = 'mobile'
   and help_text = 'Indian mobile, verified by OTP';
