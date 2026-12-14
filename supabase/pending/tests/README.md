# Tests for pending migrations

These pgTAP files test the migrations in `supabase/pending/`. CI runs only
`supabase/tests/`, which matches `supabase/migrations/`, so these stay here
until their migration is approved.

When a pending migration is moved into `supabase/migrations/`, move its test
into `supabase/tests/` in the same commit.

| Test | Pending migration |
|---|---|
| `S32_private_room_credits_room_in_flats.sql` | `20261213140000_private_room_credits_room_in_flats.sql` (on hold; superseded by S33's migration) |
| `S46_roommate_seekers_rank_by_fit.sql` | `20261214231500_roommate_seekers_rank_by_fit.sql` (waiting for Deep's yes) |


S33 and its migration moved to `supabase/tests/` and `supabase/migrations/` on 8 Dec 2026 (approved).

`20261213170000_mobile_help_text.sql` went back to `pending/` on 9 Dec 2026: Deep chose to leave staging as is.

`S43_fix_profile_photo_remove_reorder.sql (named S35 while pending)` and `20261213180000_fix_profile_photo_remove_reorder.sql` moved to `supabase/tests/` and `supabase/migrations/` on 14 Dec 2026 (applied by Deep), as `20261214200000_fix_profile_photo_remove_reorder.sql` because version 20261213180000 was already taken.

`20261213160000_publish_min_rent_500.sql` moved to `supabase/migrations/` (applied on 8 Dec 2026), as `20261213160100_publish_min_rent_500.sql` because version 20261213160000 was already taken; its test is `supabase/tests/S44_publish_min_rent_500.sql`.
