-- Not applied. Do not run this from the app.
--
-- role_tenant_lifestyle.food has no value for "Both". Signup stores that
-- answer as undisclosed until this check allows 'both'. The app keeps Both
-- on the signed-in profile draft and retries the lifestyle save without the
-- food column when rtl_food rejects it.

alter table public.role_tenant_lifestyle
  drop constraint if exists rtl_food;

alter table public.role_tenant_lifestyle
  add constraint rtl_food check (
    food is null
    or food in ('veg', 'eggetarian', 'non_veg', 'vegan', 'both', 'undisclosed')
  );
