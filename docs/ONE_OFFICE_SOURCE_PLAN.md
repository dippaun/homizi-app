# One office/college place per person (HOM-93 plan, DRAFT)

Status: approved by Deep on 15 Dec 2026 and applied to the database
(versions 20261214211412 and 20261214211416). The 11 offices on the old defaults
are asked once more (member_app_state key homizi.commute_reask). Flatmate cards
show no office-to-office distance. Scoring (flat_fit, flatmate_fit, seeker_fit_for_host) is
not changed; it already reads the primary office row.

## 1. Audit (your database, read-only SELECTs, counts only)

| Where | What it holds | Rows / people |
|---|---|---|
| `account_offices` (primary row) | area, place_id, lat/lng, travel mode, longest trip | 30 rows = 30 people, all primary. 24 have coordinates, 6 none; only 1 has a place_id; 11 hold the column defaults (two_wheeler + 30 min) |
| `office_locations` (legacy) | same, older | 0 rows (Dart still reads it as a fallback) |
| `role_tenant.organisation_name` | company or college name | 23 of 32 tenants |
| `profiles.company_name` | company name, written by Edit profile | 45 of 73: 23 tenants (all equal to role_tenant, 0 conflicts), 11 PG owners + 11 brokers (a business name, not a commute place) |
| `tenant_preferences.work_location, commute` | free text (legacy) | 0 rows |
| `listing_requirements.work_location, commute` | free text on a requirement post | 1 row, both empty |
| `profile_details.company_name`, `host_profiles.company_*`, `host_onboarding.company_name` | legacy host tables | 0 rows |
| `role_owner.company_name` | owner business name | 0 of 15 |
| `role_broker.office_address` | broker's business office | 11 of 12 (business address, not a commute place; left alone) |
| `role_tenant_lifestyle.work_from_home`, `role_tenant_flatmate_wants.work_style` | how they work, not where | 27 of 32, 1 of 17 set to a value other than any |
| views `member_profile`, `roommate_card`, `tenant_brief` | office_area from account_offices, organisation_name from role_tenant | n/a |
| RPCs | `save_linked_registration_answer` (office: sets area only), `save_registration_answer` (commute mode / minutes), `apply_profile_verification` (company_name), `save_my_requirement` (work_location, commute), `regen_sync_user` (legacy to new sync), `registration_value`, `get_my_account` (primary_office), `flat_fit_as` (Commute factor) | |
| Browser | localStorage `flutter.homizi.office_locations` | per device |

Dart screens that ask or edit it: sign-up plan stepper "Office or college area"
(plain text box), Office screen `/office` and SavedOfficeField, Home/search
"Use my office" (`search_properties_screen`), Profile hub and Edit profile
("Company"), shared_answers (publish), roommate finder profile pane ("Office"),
requirement form "Work and commute" (free text), listing detail
"Commute from Office", host/broker "Company name" (business, separate).

Where commute is computed today: flat_fit_as measures straight-line km from the
primary office to the home's approximate point and converts it to minutes
(private.km + private.commute_minutes); that feeds the match % and its
reasons. The minutes shown to the user come from Dart: only the listing detail
page ("Commute from Office") calls Google (Maps JS Distance Matrix on web),
once per open, with no cache. Cards on Home, the swipe decks and flatmate
cards have no commute line (the label falls back to "Distance unavailable").

Why the first card shows none: (a) no card asks for it; (b) the sign-up office
step saves text only, so a new person has no coordinates and the engine
cannot measure; (c) changing the place keeps the old coordinates; (d) the
company name is saved in three other places and the Office screen copies the
place label into it.

## 2. Design

1. One place: `account_offices` row with `is_primary`. Reuse, add one column
   (`organisation_name`, 2-120 chars). Nothing else new for the data.
2. One writer: `save_my_office()`. Sign-up, Edit profile, Office screen,
   search "use my office" and requirement posts all call it (through
   `save_linked_registration_answer`, whose office branch now calls it).
   A new place drops the old coordinates unless new ones come with it.
3. Backfill from `role_tenant.organisation_name` and `profiles.company_name`
   onto the existing primary office. Newest non-empty value wins; any
   disagreement is logged in `private.office_backfill_conflicts`. Nothing is
   invented; people without an office row are not given one. Today there are
   0 conflicts and 23 names to copy. Owner/broker business names are left.
4. Old columns stay as mirrors kept in step by triggers, so the old screens
   and the three views keep working until the Dart release; dropping them is a
   later, separate yes.
5. Dart: every office input uses PlaceAutocompleteField and sends place_id,
   lat and lng; delete the device copy, the office_locations fallback and the
   draft.companyName copy; requirement form drops its "Work and commute"
   text (reads the office); Edit profile "Company" edits the same row.
6. Commute on the first card: one call per page of cards,
   `commute_to_my_office(listing_ids)`, returns km and minutes from the same
   formula the Commute factor uses, so card and match % always agree, plus the
   saved Google time when there is one. No Google call is needed to draw the card.
7. Google refinement and cache: the app measures only the cards on screen, in
   one Distance Matrix request (up to 25 homes per request), then saves each
   result with `save_measured_commute`. Cached per (office, home, travel mode)
   and ignored when either end moves.
8. Cost: Distance Matrix is billed per origin x destination element. With the
   cache each person pays once per home they actually see. Today: 62 homes,
   30 offices, so at most about 1,900 elements ever, and a typical page of
   10-20 cards is 10-20 elements once. Check the current Google rate card; the
   Maps key and its quota are unchanged. If Deep wants zero Google cost, ship
   only the estimate and keep Google on the detail page.
9. Flatmate cards: show their company or college and area (only if they
   allow it on their profile, as today). Distance between two people's
   offices is not drafted; it needs Deep's call.
10. Unchanged: flat_fit, flatmate_fit, seeker_fit_for_host, weights, rules.

## 3. Migrations needing Deep's yes (supabase/pending/)

1. `20261214211412_one_office_source.sql`: add the column, backfill 23 names,
   point the engine's "Company or college" field at it (asked_for unchanged,
   so sign-up asks the same questions), add `save_my_office`, replace the
   office branch of `save_linked_registration_answer`, add the mirror triggers.
   Down: `supabase/rollback/20261214211412_one_office_source_down.sql`.
2. `20261214211416_office_commute_cache.sql`: cache table (own rows, read-only
   for the app), `commute_to_my_office`, `save_measured_commute`.
   Down: `supabase/rollback/20261214211416_office_commute_cache_down.sql`.

Tests: `supabase/pending/tests/S48_one_office_source.sql` (not run; needs CI
once the migrations are approved).

## 4. Open points for Deep

- 11 of 30 offices hold travel mode two_wheeler + 30 min, which are the column
  defaults. The data cannot show whether they were answered. The columns are
  NOT NULL, and flat_fit_as would score a missing limit as a miss, so making
  them nullable needs a scoring change. Not drafted.
- 6 offices have no coordinates. They need the person to pick the place once
  from the suggestions; no guessing from the text.
- Flatmate cards: office text only, or also distance between the two offices?
- Should "Company or college" be asked at sign-up? Today the engine does not
  ask it (asked_for is empty); this plan does not change that.
