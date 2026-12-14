-- PENDING. NOT APPLIED. Step 4 of the single-source plan: retire old tables.
-- Needs Deep's yes for this exact file before it is applied.
--
-- Plan: docs/single-source/flow-legend-target.md, step 4 ("disable the Retire
-- tables" once no app or server code calls them). Step 1
-- (20261203120000_disable_unused_tables.sql) moved 10 unused tables to schema
-- archive. Step 4 finishes the job: drop what nothing references any more.
--
-- Checked read-only on 14 Dec 2026 against functions (pg_proc.prosrc), views,
-- triggers, policies, foreign keys, cron jobs, publications, lib/,
-- supabase/functions and migrations up to 20261214190000.
--
-- Dropped here (zero references, 0 rows each):
--   archive.*  the 10 tables disabled on 3 Dec: property_nearby,
--              property_listing_details, match_priority, match_commute_setting,
--              match_office, match_signal, match_decision, match_visit,
--              match_share, subscriptions
--   public.host_roles, public.host_authorizations,
--   public.property_partner_applications
--
-- NOT dropped (still referenced; see the PR for the list):
--   profiles, private_contacts, listing_requirements, identity_verifications,
--   roommate_profiles, tenant_preferences, profile_details, host_profiles,
--   host_onboarding, and the leftovers read only by the detached old sync
--   function private.regen_sync_user (consent_records, broker_profiles,
--   office_locations, priority_rank, priority_preferences, roommate_lifestyle).
--
-- Backup: every dropped table is copied to archive.<name>_step4_backup first
-- (a plain copy of the rows; all 13 are empty today). No CASCADE is used, so
-- the drop fails instead of removing anything that started depending on them.
--
-- Safety: before dropping, this file re-checks the live database. If a
-- function, view, policy, cron job or foreign key from outside the drop list
-- points at one of these tables, it stops with an error and changes nothing.

do $$
declare
  drop_public  text[] := array['host_roles', 'host_authorizations', 'property_partner_applications'];
  drop_archive text[] := array[
    'match_commute_setting', 'match_office', 'property_nearby', 'property_listing_details',
    'match_priority', 'match_signal', 'match_decision', 'match_visit', 'match_share', 'subscriptions'];
  t        text;
  rel      regclass;
  problems text[] := '{}';
  n_rows   bigint;
begin
  create schema if not exists archive;
  revoke all on schema archive from public;

  -- 1. re-check references
  foreach t in array drop_public || drop_archive loop
    rel := coalesce(to_regclass('public.' || t), to_regclass('archive.' || t));
    if rel is null then
      raise notice 'skip %: already gone', t;
      continue;
    end if;
    if t = any (drop_public) then
      rel := to_regclass('public.' || t);
      if rel is null then continue; end if;
    else
      rel := to_regclass('archive.' || t);
      if rel is null then continue; end if;
    end if;

    problems := problems || array(
      select format('function %s.%s uses %s', n.nspname, p.proname, t)
        from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname not in ('pg_catalog', 'information_schema', 'realtime')
         and p.prosrc ~* ('\m' || t || '\M'));

    problems := problems || array(
      select distinct format('view %s depends on %s', v.oid::regclass, t)
        from pg_depend d
        join pg_rewrite r on r.oid = d.objid
        join pg_class v   on v.oid = r.ev_class
       where d.refobjid = rel and v.oid <> rel);

    problems := problems || array(
      select format('policy %s on %s mentions %s', pol.polname, pol.polrelid::regclass, t)
        from pg_policy pol
       where pol.polrelid <> rel
         and coalesce(pg_get_expr(pol.polqual, pol.polrelid), '') || ' ' ||
             coalesce(pg_get_expr(pol.polwithcheck, pol.polrelid), '') ~* ('\m' || t || '\M'));

    problems := problems || array(
      select format('foreign key %s on %s references %s', c.conname, c.conrelid::regclass, t)
        from pg_constraint c
       where c.contype = 'f' and c.confrelid = rel
         and not exists (
           select 1 from pg_class fc join pg_namespace fn on fn.oid = fc.relnamespace
            where fc.oid = c.conrelid
              and ((fn.nspname = 'public'  and fc.relname = any (drop_public))
                or (fn.nspname = 'archive' and fc.relname = any (drop_archive)))));

    if exists (select 1 from pg_extension where extname = 'pg_cron') then
      problems := problems || array(
        select format('cron job %s uses %s', j.jobname, t)
          from cron.job j where j.command ~* ('\m' || t || '\M'));
    end if;
  end loop;

  if cardinality(problems) > 0 then
    raise exception 'Not retiring anything; still in use: %', array_to_string(problems, '; ');
  end if;

  -- 2. back up, then drop (commute setting before match_office: it references it)
  foreach t in array drop_public loop
    if to_regclass('public.' || t) is null then continue; end if;
    execute format('create table if not exists archive.%I as table public.%I', t || '_step4_backup', t);
    execute format('select count(*) from public.%I', t) into n_rows;
    execute format('comment on table archive.%I is %L', t || '_step4_backup',
      format('Step 4 backup of public.%s taken before it was dropped (%s rows).', t, n_rows));
    execute format('drop table public.%I', t);
    raise notice 'retired public.%, % rows backed up to archive.%_step4_backup', t, n_rows, t;
  end loop;

  foreach t in array drop_archive loop
    if to_regclass('archive.' || t) is null then continue; end if;
    execute format('create table if not exists archive.%I as table archive.%I', t || '_step4_backup', t);
    execute format('select count(*) from archive.%I', t) into n_rows;
    execute format('comment on table archive.%I is %L', t || '_step4_backup',
      format('Step 4 backup of archive.%s taken before it was dropped (%s rows).', t, n_rows));
    execute format('drop table archive.%I', t);
    raise notice 'retired archive.%, % rows backed up to archive.%_step4_backup', t, n_rows, t;
  end loop;
end $$;
