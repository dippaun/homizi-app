-- This file lives in supabase/rollback/ so it is NOT a forward migration
-- and will not be auto-applied. Run it by hand only if you need to undo
-- 20261203120000_disable_unused_tables.sql.
-- Undo 20261203120000_disable_unused_tables.sql: move every disabled
-- table back to public and give the app its access back.
begin;
do $$
declare t text;
begin
  foreach t in array array['property_nearby','property_listing_details','match_priority',
                           'match_office','match_commute_setting','match_signal','match_decision',
                           'match_visit','match_share','subscriptions'] loop
    continue when to_regclass('archive.' || t) is null;
    execute format('alter table archive.%I set schema public', t);
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    end if;
    execute format('comment on table public.%I is null', t);
    raise notice 'restored %', t;
  end loop;
end $$;
commit;
