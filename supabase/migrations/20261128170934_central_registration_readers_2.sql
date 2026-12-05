-- =====================================================================
-- HOMIZI · Central registration, migration 4b: remaining readers
-- Part of migration 4 approved by Deep, 29 Nov 2026 (card t194s1702).
--
-- Each function is patched in place from its live definition
-- (pg_get_functiondef), so the name, arguments, return type,
-- volatility, SECURITY DEFINER, search_path and grants stay identical.
-- A checksum guard refuses to patch an unexpected version.
--
-- What now comes from the new tables first (legacy as fallback):
--   profile_activity               match partner name   -> account_identity.public_name
--   list_property_interests        name, avatar         -> account_identity
--   seekers_for_my_listings        seeker name          -> account_identity
--   list_roommate_seekers          name, photo          -> account_identity
--                                  verified badge       -> + identity_checks
--   property_matches_saved_search  verified host        -> + identity_checks
--   saved_search_new_count         verified host        -> + identity_checks
--                                  "flatmate" host chip -> + role_tenant.has_place_to_share
--                                    (see REPORTED below)
-- Left as they are (no legacy profile table read, or the new values use a
-- different vocabulary, so scores would change):
--   requirement_listing_match, score_compatibility  (read listings/args only)
--   _roommate_compatibility_detail                  (lifestyle vocab differs)
-- =====================================================================

create or replace function pg_temp.regen_patch(p_fn regprocedure, p_md5 text, p_pairs text[])
returns void language plpgsql as $$
declare
  v_def text;
  v_src text;
  i int;
begin
  select pg_get_functiondef(p_fn), prosrc into v_def, v_src from pg_proc where oid = p_fn;
  if md5(v_src) <> p_md5 then
    raise exception 'refusing to patch %: unexpected version (md5 %)', p_fn, md5(v_src);
  end if;
  for i in 1 .. coalesce(array_length(p_pairs, 1), 0) by 2 loop
    if strpos(v_def, p_pairs[i]) = 0 then
      raise exception 'patch text not found in %: %', p_fn, left(p_pairs[i], 80);
    end if;
    v_def := replace(v_def, p_pairs[i], p_pairs[i + 1]);
  end loop;
  execute v_def;
end;
$$;

-- profile_activity: match partner name
select pg_temp.regen_patch('public.profile_activity()'::regprocedure, '92555a24cae9def07a26ffb1b25b10c7', array[
  $a$coalesce(nullif(btrim(pr.display_name), ''), 'Match')$a$,
  $b$coalesce((select nullif(btrim(ai.public_name), '') from public.account_identity ai where ai.user_id = pr.user_id), nullif(btrim(pr.display_name), ''), 'Match')$b$
]);

-- list_property_interests: who liked my home
select pg_temp.regen_patch('public.list_property_interests(uuid)'::regprocedure, 'd4193b5397945b09333b26beba281c59', array[
  E'      pr.display_name,\n',
  E'      coalesce(ai.public_name, pr.display_name) as display_name,\n',
  E'      pr.avatar_path,\n',
  E'      coalesce(ai.avatar_path, pr.avatar_path) as avatar_path,\n',
  E'    left join public.tenant_preferences tp on tp.user_id = i.actor_user_id\n',
  E'    left join public.tenant_preferences tp on tp.user_id = i.actor_user_id\n    left join public.account_identity ai on ai.user_id = i.actor_user_id\n'
]);

-- seekers_for_my_listings: seeker name
-- Hash is the body created by 20261019103000 (join is split across two lines,
-- and there is no coalesce around the seeker name).
select pg_temp.regen_patch('public.seekers_for_my_listings()'::regprocedure, '45ed8b759cd18a83ddc52358a02445e4', array[
  E'left join public.profiles as pr\n    on pr.user_id = r.user_id',
  E'left join public.profiles as pr\n    on pr.user_id = r.user_id\n  left join public.account_identity as ai\n    on ai.user_id = r.user_id',
  E'    pr.display_name,\n',
  E'    coalesce(ai.public_name, pr.display_name) as display_name,\n'
]);

-- list_roommate_seekers: name, photo, verified badge
select pg_temp.regen_patch('public.list_roommate_seekers(text,integer,integer,text,text,date)'::regprocedure, '1a52b5874568cb810868b4f4ccf13f86', array[
  'join public.profiles p on p.user_id = rp.user_id',
  E'join public.profiles p on p.user_id = rp.user_id\n    left join public.account_identity ai on ai.user_id = rp.user_id',
  E'      p.display_name,\n      public._roommate',
  E'      coalesce(ai.public_name, p.display_name) as display_name,\n      public._roommate',
  $a$'display_name', p.display_name,$a$,
  $b$'display_name', coalesce(ai.public_name, p.display_name),$b$,
  $a$'photo_url', p.avatar_path,$a$,
  $b$'photo_url', coalesce(ai.avatar_path, p.avatar_path),$b$,
  $a$or p.verification_status = 'mock_verified',$a$,
  $b$or p.verification_status = 'mock_verified'
          or exists (select 1 from public.identity_checks ic where ic.user_id = rp.user_id and ic.status = 'verified'),$b$
]);

-- saved-search matchers: verified host + flatmate host
select pg_temp.regen_patch('public.property_matches_saved_search(uuid,uuid)'::regprocedure, 'b0737cca9bc5bd3de7f78c58de36b590', array[
  $a$and pr.verification_status = 'mock_verified'$a$,
  $b$and (pr.verification_status = 'mock_verified' or exists (select 1 from public.identity_checks ic where ic.user_id = p.host_user_id and ic.status = 'verified'))$b$,
  $a$and h.host_category = 'flatmate'$a$,
  $b$and h.host_category = 'flatmate'
            ) or exists (select 1 from public.role_tenant rt where rt.user_id = p.host_user_id and rt.has_place_to_share$b$
]);

select pg_temp.regen_patch('public.saved_search_new_count(uuid)'::regprocedure, 'b5e45fbbca4ae1657f6660858c6c2dca', array[
  $a$and pr.verification_status = 'mock_verified'$a$,
  $b$and (pr.verification_status = 'mock_verified' or exists (select 1 from public.identity_checks ic where ic.user_id = p.host_user_id and ic.status = 'verified'))$b$,
  $a$and h.host_category = 'flatmate'$a$,
  $b$and h.host_category = 'flatmate'
          ) or exists (select 1 from public.role_tenant rt where rt.user_id = p.host_user_id and rt.has_place_to_share$b$
]);
