-- Restore security_invoker on the three analytics views after
-- 20261204100000_declare_missing_live_objects replaced them without
-- that option. Do not change public.user_badges (already flagged).

alter view public.analytics_funnel set (security_invoker = true);
alter view public.analytics_funnel_daily set (security_invoker = true);
alter view public.analytics_funnel_steps set (security_invoker = true);
