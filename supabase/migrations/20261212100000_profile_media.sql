-- =====================================================================
-- HOMIZI · Profile photos (up to 6) and three short prompt answers
-- Migration: 20261212100000_profile_media.sql
-- Needs:     public.users, public.account_identity, public.role_tenant
--
-- NOT APPLIED. Deep applies this. Additive only: new tables, indexes,
-- policies, a storage bucket, and security-definer functions.
-- Nothing is dropped, renamed, or deleted.
--
-- Maps the spec's users.photos / users.prompts onto the live schema as
-- normalized rows (one photo per position, one answer per prompt).
-- Email and phone are never returned.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Photos. Position 1 is the first tile. At most six per person.
-- ---------------------------------------------------------------------
create table if not exists public.profile_photos (
  user_id      uuid not null references public.users (id) on delete cascade,
  position     smallint not null check (position between 1 and 6),
  storage_path text not null check (
    char_length(storage_path) between 3 and 300
    and storage_path !~ '\.\.'
    and storage_path like user_id::text || '/%'
  ),
  created_at   timestamptz not null default now(),
  primary key (user_id, position),
  unique (user_id, storage_path)
);

create index if not exists profile_photos_user_idx
  on public.profile_photos (user_id, position);

alter table public.profile_photos enable row level security;

drop policy if exists profile_photos_own_select on public.profile_photos;
create policy profile_photos_own_select
  on public.profile_photos
  for select to authenticated
  using (user_id = (select auth.uid()));

revoke insert, update, delete on public.profile_photos from authenticated, anon;
grant select on public.profile_photos to authenticated;

-- ---------------------------------------------------------------------
-- Three prompts. An empty answer is not stored.
-- ---------------------------------------------------------------------
create table if not exists public.profile_prompts (
  user_id    uuid not null references public.users (id) on delete cascade,
  prompt_key text not null check (prompt_key in (
    'sunday_at_home',
    'the_flatmate_i_am',
    'what_i_do_differently'
  )),
  answer     text not null check (char_length(btrim(answer)) between 1 and 150),
  updated_at timestamptz not null default now(),
  primary key (user_id, prompt_key)
);

alter table public.profile_prompts enable row level security;

drop policy if exists profile_prompts_own_select on public.profile_prompts;
create policy profile_prompts_own_select
  on public.profile_prompts
  for select to authenticated
  using (user_id = (select auth.uid()));

revoke insert, update, delete on public.profile_prompts from authenticated, anon;
grant select on public.profile_prompts to authenticated;

-- ---------------------------------------------------------------------
-- City used only to refuse a visitor from another city. Not shown.
-- ---------------------------------------------------------------------
create or replace function private.person_city(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $f$
  select nullif(btrim(coalesce(
    (select ai.current_city from public.account_identity ai where ai.user_id = p_user),
    (select t.search_city from public.role_tenant t where t.user_id = p_user)
  )), '')
$f$;

revoke all on function private.person_city(uuid) from public, anon, authenticated;

create or replace function private.profile_prompt_question(p_key text)
returns text
language sql
immutable
set search_path = ''
as $f$
  select case p_key
    when 'sunday_at_home' then 'A perfect Sunday at home looks like'
    when 'the_flatmate_i_am' then 'The flatmate I am'
    when 'what_i_do_differently' then 'What I do differently'
    else null
  end
$f$;

revoke all on function private.profile_prompt_question(text) from public, anon, authenticated;

-- Own photos and answers, or a same-city visitor's. No email, no phone.
create or replace function public.profile_media(p_user uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  who uuid := coalesce(p_user, auth.uid());
  mine text;
  theirs text;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if who is null or who = me then
    who := me;
  else
    mine := private.person_city(me);
    theirs := private.person_city(who);
    if mine is null or theirs is null or lower(mine) <> lower(theirs) then
      return jsonb_build_object('ok', false, 'error', 'not_same_city');
    end if;
    if exists (
      select 1 from public.blocks b
      where (b.blocker_id = me and b.blocked_user_id = who)
         or (b.blocker_id = who and b.blocked_user_id = me)
    ) then
      return jsonb_build_object('ok', false, 'error', 'blocked');
    end if;
  end if;
  return jsonb_build_object(
    'ok', true,
    'user_id', who,
    'photos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'position', p.position,
               'path', p.storage_path
             ) order by p.position)
      from public.profile_photos p
      where p.user_id = who
    ), '[]'::jsonb),
    'prompts', coalesce((
      select jsonb_agg(jsonb_build_object(
               'key', a.prompt_key,
               'question', private.profile_prompt_question(a.prompt_key),
               'answer', a.answer
             ) order by a.prompt_key)
      from public.profile_prompts a
      where a.user_id = who
    ), '[]'::jsonb)
  );
end;
$f$;

create or replace function public.save_profile_photo(p_position int, p_storage_path text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  path text := btrim(coalesce(p_storage_path, ''));
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_position is null or p_position < 1 or p_position > 6 then
    return jsonb_build_object('ok', false, 'error', 'position');
  end if;
  if path !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]+$'
     or split_part(path, '/', 1) <> me::text
     or path like '%..%' then
    return jsonb_build_object('ok', false, 'error', 'path');
  end if;
  insert into public.profile_photos (user_id, position, storage_path)
  values (me, p_position, path)
  on conflict (user_id, position) do update
    set storage_path = excluded.storage_path,
        created_at = now();
  return jsonb_build_object('ok', true, 'position', p_position, 'path', path);
end;
$f$;

create or replace function public.remove_profile_photo(p_position int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  removed text;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  select storage_path into removed
  from public.profile_photos
  where user_id = me and position = p_position;
  if removed is null then
    return jsonb_build_object('ok', true, 'removed', false);
  end if;
  delete from public.profile_photos
  where user_id = me and position = p_position;
  -- Compact the remaining tiles so the grid stays 1..n.
  update public.profile_photos
     set position = -position
   where user_id = me;
  update public.profile_photos p
     set position = n.rn
    from (
      select storage_path, row_number() over (order by position desc) as rn
      from public.profile_photos
      where user_id = me
    ) n
   where p.user_id = me and p.storage_path = n.storage_path;
  return jsonb_build_object('ok', true, 'removed', true, 'path', removed);
end;
$f$;

-- p_order is the current positions in the new order, for example {2,1,3}.
create or replace function public.reorder_profile_photos(p_order int[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  have int;
  want int;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_order is null or cardinality(p_order) = 0 or cardinality(p_order) > 6 then
    return jsonb_build_object('ok', false, 'error', 'order');
  end if;
  select count(*) into have from public.profile_photos where user_id = me;
  select count(distinct x) into want from unnest(p_order) x;
  if want <> cardinality(p_order) or want <> have then
    return jsonb_build_object('ok', false, 'error', 'order');
  end if;
  if exists (
    select 1 from unnest(p_order) x
    where not exists (
      select 1 from public.profile_photos p
      where p.user_id = me and p.position = x
    )
  ) then
    return jsonb_build_object('ok', false, 'error', 'order');
  end if;
  update public.profile_photos
     set position = -position
   where user_id = me;
  update public.profile_photos p
     set position = n.rn::smallint
    from unnest(p_order) with ordinality as n(old_pos, rn)
   where p.user_id = me and p.position = -n.old_pos;
  return public.profile_media(me);
end;
$f$;

create or replace function public.save_profile_prompt(p_key text, p_answer text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $f$
declare
  me uuid := auth.uid();
  body text := btrim(coalesce(p_answer, ''));
begin
  if me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if private.profile_prompt_question(p_key) is null then
    return jsonb_build_object('ok', false, 'error', 'prompt');
  end if;
  if body = '' then
    delete from public.profile_prompts
    where user_id = me and prompt_key = p_key;
    return public.profile_media(me);
  end if;
  if char_length(body) > 150 then
    return jsonb_build_object('ok', false, 'error', 'length');
  end if;
  insert into public.profile_prompts (user_id, prompt_key, answer)
  values (me, p_key, body)
  on conflict (user_id, prompt_key) do update
    set answer = excluded.answer,
        updated_at = now();
  return public.profile_media(me);
end;
$f$;

revoke all on function public.profile_media(uuid) from public, anon;
revoke all on function public.save_profile_photo(int, text) from public, anon;
revoke all on function public.remove_profile_photo(int) from public, anon;
revoke all on function public.reorder_profile_photos(int[]) from public, anon;
revoke all on function public.save_profile_prompt(text, text) from public, anon;
grant execute on function public.profile_media(uuid) to authenticated;
grant execute on function public.save_profile_photo(int, text) to authenticated;
grant execute on function public.remove_profile_photo(int) to authenticated;
grant execute on function public.reorder_profile_photos(int[]) to authenticated;
grant execute on function public.save_profile_prompt(text, text) to authenticated;

-- ---------------------------------------------------------------------
-- Storage. Public read, like the avatars bucket. Writes stay in the
-- caller's own folder. Skipped when the storage schema is absent.
-- ---------------------------------------------------------------------
do $bucket$
begin
  if to_regclass('storage.buckets') is null or to_regclass('storage.objects') is null then
    raise notice 'storage schema not present; profile-photos bucket skipped';
    return;
  end if;
  insert into storage.buckets (id, name, public)
  values ('profile-photos', 'profile-photos', true)
  on conflict (id) do nothing;
  execute 'drop policy if exists profile_photos_public_read on storage.objects';
  execute 'drop policy if exists profile_photos_insert_own on storage.objects';
  execute 'drop policy if exists profile_photos_update_own on storage.objects';
  execute 'drop policy if exists profile_photos_delete_own on storage.objects';
  execute $p$
    create policy profile_photos_public_read on storage.objects
      for select to public
      using (bucket_id = 'profile-photos')
  $p$;
  execute $p$
    create policy profile_photos_insert_own on storage.objects
      for insert to authenticated
      with check (
        bucket_id = 'profile-photos'
        and (storage.foldername(name))[1] = (select auth.uid()::text)
      )
  $p$;
  execute $p$
    create policy profile_photos_update_own on storage.objects
      for update to authenticated
      using (
        bucket_id = 'profile-photos'
        and (storage.foldername(name))[1] = (select auth.uid()::text)
      )
  $p$;
  execute $p$
    create policy profile_photos_delete_own on storage.objects
      for delete to authenticated
      using (
        bucket_id = 'profile-photos'
        and (storage.foldername(name))[1] = (select auth.uid()::text)
      )
  $p$;
exception when others then
  raise notice 'profile-photos storage policies skipped: %', sqlerrm;
end;
$bucket$;

commit;
