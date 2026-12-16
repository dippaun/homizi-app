-- Faster lookups for the screens people open most (Home feed, Explore,
-- Notifications, chat visits). Indexes only: no table, column, row or
-- policy changes, so nothing the app reads or writes changes, it only
-- comes back sooner.
--
-- Each index matches a query the app already sends:
-- 1. Home feed: properties where status = 'published' order by published_at desc.
-- 2. Notifications "new homes": same filter, order by created_at desc, limit 24.
-- 3. Explore saved searches: saved_searches where user_id = me order by updated_at desc.
-- 4. Explore recent searches: recent_searches where user_id = me order by created_at desc.
-- 5. Explore recently viewed: listing_views where viewer_id = me order by viewed_on desc.
-- 6. Chat visits: visit_requests where match_id = x order by created_at.
-- 7. Chat listing detail: property_features where feature_key = x.
--
-- Safe to run twice (if not exists). Undo: drop index each name below.

create index if not exists properties_published_recent_idx
  on public.properties (published_at desc)
  where status = 'published';

create index if not exists properties_published_created_idx
  on public.properties (created_at desc)
  where status = 'published';

create index if not exists saved_searches_user_updated_idx
  on public.saved_searches (user_id, updated_at desc);

create index if not exists recent_searches_user_created_idx
  on public.recent_searches (user_id, created_at desc);

create index if not exists listing_views_viewer_day_idx
  on public.listing_views (viewer_id, viewed_on desc);

create index if not exists visit_requests_match_created_idx
  on public.visit_requests (match_id, created_at);

create index if not exists property_features_key_idx
  on public.property_features (feature_key);
