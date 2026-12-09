-- Let an unanswered occupancy stay empty instead of the default 1.
-- Only relaxes the column: existing rows are not changed or deleted.
-- NOT applied to hosted staging by this PR: Deep approves that separately.

alter table public.tenant_preferences alter column occupancy drop not null;
alter table public.tenant_preferences alter column occupancy drop default;
