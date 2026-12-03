-- =====================================================================
-- HOMIZI · Disable database tables that nothing uses
-- Proposed migration: 20261203120000_disable_unused_tables.sql
--
-- Checked on main a4b77c5 (3 Dec 2026):
--   * not called from the Flutter app (lib/)
--   * not called from any edge function (supabase/functions)
--   * not used inside any SQL function, view, trigger or foreign key
--     (other than match_commute_setting -> match_office, moved together)
--
-- "Disable" = move to schema `archive` and remove app access.
-- Nothing is deleted. Data, policies and triggers move with the table.
-- The `archive` schema is not exposed through the Supabase API, so the
-- app cannot read or write these tables any more.
--
-- Safety: before moving anything, this migration re-checks the live
-- database. If any function body, view or foreign key still points at
-- one of these tables, it stops with an error and changes NOTHING.
--
-- Restore one table:   alter table archive.<name> set schema public;
-- Restore all:         run 20261203120001_restore_unused_tables.sql
-- =====================================================================

begin;

create schema if not exists archive;
revoke all on schema archive from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on schema archive from anon, authenticated;
  end if;
end $$;
comment on schema archive is
  'Disabled tables kept for their data. Not exposed to the app. See 20261203120000_disable_unused_tables.sql.';

do $$
declare
  targets text[] := array[
    'property_nearby',          -- nearby places now come from Google Places
    'property_listing_details', -- listing wizard stores wizard:* keys in property_features
    'match_priority',           -- replaced by match_preferences
    'match_commute_setting',    -- replaced by account_offices (moved before match_office: it references it)
    'match_office',             -- replaced by account_offices
    'match_signal',             -- never wired
    'match_decision',           -- never wired
    'match_visit',              -- app uses visit_requests
    'match_share',              -- never wired
    'subscriptions'             -- placeholder; premium plan not built yet
  ];
  t        text;
  problems text[] := '{}';
  n_rows   bigint;
begin
  -- 1. re-check: who still points at these tables?
  foreach t in array targets loop
    continue when to_regclass('public.' || t) is null;

    -- functions (SQL / plpgsql bodies) in app schemas
    problems := problems || array(
      select format('function %s.%s uses %s', n.nspname, p.proname, t)
        from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname in ('public', 'private')
         and p.prosrc ~* ('\m' || t || '\M'));

    -- views / materialized views depending on the table
    problems := problems || array(
      select distinct format('view %s depends on %s', v.oid::regclass, t)
        from pg_depend d
        join pg_rewrite r on r.oid = d.objid
        join pg_class v   on v.oid = r.ev_class
       where d.refobjid = ('public.' || t)::regclass
         and v.oid <> ('public.' || t)::regclass);

    -- foreign keys from tables that are NOT being moved too
    problems := problems || array(
      select format('foreign key %s on %s references %s', c.conname, c.conrelid::regclass, t)
        from pg_constraint c
       where c.contype = 'f'
         and c.confrelid = ('public.' || t)::regclass
         and c.conrelid::regclass::text not in (select 'public.' || x from unnest(targets) x)
         and c.conrelid::regclass::text not in (select x from unnest(targets) x));
  end loop;

  if cardinality(problems) > 0 then
    raise exception 'Not disabling anything; still in use: %', array_to_string(problems, '; ');
  end if;

  -- 2. move
  foreach t in array targets loop
    if to_regclass('public.' || t) is null then
      raise notice 'skip %: not in public', t;
      continue;
    end if;

    execute format('select count(*) from public.%I', t) into n_rows;

    -- leave realtime, if the table was published
    if exists (select 1 from pg_publication_tables
                where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime drop table public.%I', t);
    end if;

    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on public.%I from anon, authenticated', t);
    end if;
    execute format('alter table public.%I set schema archive', t);
    execute format('comment on table archive.%I is %L', t,
      format('Disabled 2026-12-03 (unused). %s rows kept. Restore: alter table archive.%s set schema public;', n_rows, t));
    raise notice 'disabled %, % rows kept in archive', t, n_rows;
  end loop;
end $$;

commit;
