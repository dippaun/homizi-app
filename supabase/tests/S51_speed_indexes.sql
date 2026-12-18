-- Speed indexes: tests supabase/migrations/20261216190000_speed_indexes.sql.
-- Checks each index exists on the right columns, and that the Home feed
-- query can use the published-homes index.
begin;
create extension if not exists pgtap;
select plan(9);

select has_index('public', 'properties', 'properties_published_recent_idx',
                 array['published_at'], 'feed index on published homes by date');
select has_index('public', 'properties', 'properties_published_created_idx',
                 array['created_at'], 'new-homes index on published homes');
select has_index('public', 'saved_searches', 'saved_searches_user_updated_idx',
                 array['user_id', 'updated_at'], 'saved searches by person');
select has_index('public', 'recent_searches', 'recent_searches_user_created_idx',
                 array['user_id', 'created_at'], 'recent searches by person');
select has_index('public', 'listing_views', 'listing_views_viewer_day_idx',
                 array['viewer_id', 'viewed_on'], 'recently viewed by person');
select has_index('public', 'visit_requests', 'visit_requests_match_created_idx',
                 array['match_id', 'created_at'], 'visits by match');
select has_index('public', 'property_features', 'property_features_key_idx',
                 array['feature_key'], 'features by key');

-- The two property indexes only hold published homes.
select ok(
  (select pg_get_indexdef(indexrelid) like '%WHERE (status = ''published''%'
     from pg_index where indexrelid = 'public.properties_published_recent_idx'::regclass),
  'feed index holds only published homes'
);

-- With sequential scans off, the planner picks the feed index for the
-- Home feed query, so that query can use it.
create function pg_temp.s51_feed_plan() returns text
language plpgsql as $$
declare
  r record;
  plan_text text := '';
begin
  for r in execute
    'explain select id from public.properties '
    || 'where status = ''published'' order by published_at desc limit 20'
  loop
    plan_text := plan_text || r."QUERY PLAN" || ' ';
  end loop;
  return plan_text;
end;
$$;

set local enable_seqscan = off;
select ok(pg_temp.s51_feed_plan() like '%properties_published_recent_idx%',
          'the Home feed query uses the feed index');
reset enable_seqscan;

select * from finish();
rollback;
