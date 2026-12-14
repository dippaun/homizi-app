-- Down for 20261214211416_office_commute_cache.sql. The cache can be rebuilt.
drop function if exists public.save_measured_commute(uuid, integer, integer);
drop function if exists public.commute_to_my_office(uuid[]);
drop table if exists public.office_commute_cache;
