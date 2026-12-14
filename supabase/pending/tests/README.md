# Tests for pending migrations

These pgTAP files test the migrations in `supabase/pending/`. CI runs only
`supabase/tests/`, which matches `supabase/migrations/`, so these stay here
until their migration is approved.

When a pending migration is moved into `supabase/migrations/`, move its test
into `supabase/tests/` in the same commit.

| Test | Pending migration |
|---|---|
| `S32_private_room_credits_room_in_flats.sql` | `20261213140000_private_room_credits_room_in_flats.sql` (on hold; superseded by S33's migration) |


S33 and its migration moved to `supabase/tests/` and `supabase/migrations/` on 8 Dec 2026 (approved).

`20261213170000_mobile_help_text.sql` went back to `pending/` on 9 Dec 2026: Deep chose to leave staging as is.

`S43_fix_profile_photo_remove_reorder.sql (named S35 while pending)` and `20261213180000_fix_profile_photo_remove_reorder.sql` moved to `supabase/tests/` and `supabase/migrations/` on 14 Dec 2026 (applied by Deep), as `20261214200000_fix_profile_photo_remove_reorder.sql` because version 20261213180000 was already taken.

`20261213160000_publish_min_rent_500.sql` moved to `supabase/migrations/` (applied on 8 Dec 2026), as `20261213160100_publish_min_rent_500.sql` because version 20261213160000 was already taken; its test is `supabase/tests/S44_publish_min_rent_500.sql`.

`20261214210000_quality_photo_account_avatar.sql` and its test S45 moved to `supabase/migrations/` (as `20261214132314_quality_photo_account_avatar.sql`, the version Deep applied) and `supabase/tests/` on 14 Dec 2026 (applied by Deep).

The same SQL was applied again as quality_photo_account_avatar_replay (recorded in the database as 20261214133408). The repo file is `supabase/migrations/20261214220000_quality_photo_account_avatar_replay.sql`, named later so a rebuild from the repo ends with the avatar check (20261214180000 and 20261214190000 would otherwise overwrite it).

`20261214230000_visit_links_liked_home.sql` and its test S46 moved to `supabase/migrations/` and `supabase/tests/` on 15 Dec 2026 (applied by Deep), as `20261214185620_visit_links_liked_home.sql`, the version recorded in the database (the min-rent pending file uses the 20261214230000 prefix).

<<<<<<< HEAD

`20261215120000_one_office_source.sql`, `20261215121000_office_commute_cache.sql` and their test S48 moved to `supabase/migrations/` and `supabase/tests/` on 15 Dec 2026 (approved by Deep), as `20261214211412_one_office_source.sql` and `20261214211416_office_commute_cache.sql`, the versions recorded in the database.
=======
`S47_friendly_match_reasons_scores_unchanged.sql` (HOM-83, Dart-only change, no migration) went straight to `supabase/tests/` on 15 Dec 2026 (approved by Deep).
>>>>>>> origin/main
