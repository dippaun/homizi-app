-- Down for 20261214211412_one_office_source.sql. Loses nothing: the old
-- columns were kept in step, so role_tenant.organisation_name still has every name.
drop trigger if exists profiles_company_to_office on public.profiles;
drop trigger if exists role_tenant_org_to_office on public.role_tenant;
drop trigger if exists account_offices_org_to_legacy on public.account_offices;
drop function if exists private.legacy_org_to_office();
drop function if exists private.office_org_to_legacy();
update public.registration_fields
   set store_table = 'role_tenant', store_column = 'organisation_name'
 where field_key = 'organisation_name';
drop function if exists public.save_my_office(text, text, double precision, double precision, text, text, integer, boolean);
-- save_linked_registration_answer: restore the previous definition from
-- supabase/migrations (the account_offices branch that sets area only).
alter table public.account_offices drop constraint if exists ao_org;
alter table public.account_offices drop column if exists organisation_name;
drop table if exists private.office_backfill_conflicts;
delete from public.member_app_state where key = 'homizi.commute_reask';
