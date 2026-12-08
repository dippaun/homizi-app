# Tests for pending migrations

These pgTAP files test the migrations in `supabase/pending/`. CI runs only
`supabase/tests/`, which matches `supabase/migrations/`, so these stay here
until their migration is approved.

When a pending migration is moved into `supabase/migrations/`, move its test
into `supabase/tests/` in the same commit.

| Test | Pending migration |
|---|---|
| `S32_private_room_credits_room_in_flats.sql` | `20261213140000_private_room_credits_room_in_flats.sql` (on hold; superseded by S33's migration) |
| `S33_room_bedroom_privacy.sql` | `20261213150000_room_bedroom_privacy.sql` |
| `S34_publish_min_rent_500.sql` | `20261213160000_publish_min_rent_500.sql` |

Note (8 Dec 2026): staging already has the `properties.bedroom_privacy` column, and the app code on `main` reads it. Confirm whether the rest of `20261213150000_room_bedroom_privacy.sql` was applied, then move it and S33 together.
