# Homizi design handoff: gap analysis
Date: 3 Dec 2026, IST. Built from main at 833eb5c and a read-only check of the live database (SELECT only, nothing applied).
Handoff files: `docs/handoff/` (README_FOR_GROK.md, screen-flow.md, screens/*.html, database/*.sql, flow-legend.md).

## 0. Headline
- 87 real screen designs (89 files in `screens/`; `Loops` and `Main` are animation sheets, not screens). **84 already have a Flutter screen. 3 are missing** (AdminHome, AdminUsers, AdminReview). All 84 need a **restyle** because the theme tokens differ (see 1.3). None needs a ground-up rebuild except the 3 admin screens.
- Every table, view and RPC named in README section 6 **already exists on the live database**. Only one thing is missing from the database side: the **`start-kyc` edge function is not deployed** (the app calls it). `create-esign` and `create-razorpay-order` are also called by the app and not deployed (they are the payment/e-sign path, left off on purpose under "no real payments").
- `20261129120000_central_registration.sql`: everything in it is already live. **Do not run it** (verdict in section 4).
- All `→ Screen` targets in screen-flow.md (about 341 taps) point at screens that exist, except the three Admin ones.
- Biggest real risk is not missing screens: it is **sample data reaching real users** (section 3) and **`staff_review_role` having no app caller**.

## 1. Screens: design → Flutter
Status key: **restyle** = exists, needs the new look and a data check. **missing** = build new.

| Design (screens/) | Flutter file | Route | Status |
|---|---|---|---|
| Splash | features/bootstrap/splash_screen.dart | /splash | restyle |
| Login | features/auth/login_screen.dart | /login | restyle |
| Otp | features/auth/contact_otp_screen.dart | /login/phone, /account/verify | restyle |
| RoleSelect | features/roles/role_onboarding_screen.dart | /role | restyle |
| SignUp | features/profile_create/profile_create_screen.dart + core/backend/registration_repository.dart | /profile/create | restyle |
| Office | features/office/office_location_screen.dart | /office | restyle |
| Personalize | features/personalize/personalize_screen.dart | /personalize | restyle |
| Kyc | features/verification/kyc_screen.dart | /verify | restyle, **broken: start-kyc not deployed** |
| SignupDone | features/auth/registration_finish_screen.dart | /register/finish | restyle |
| ProfileGaps | features/profile/profile_gaps_screen.dart | (opened from profile) | restyle |
| Home | features/home/home_screen.dart + discovery/flats_swipe_deck.dart | /home, /flats | restyle |
| TenantHome | features/tenant_flow/tenant_flow_screen.dart | /flow/tenant, /tenant | restyle |
| Search | features/search_properties/search_properties_screen.dart | /search/matches | restyle |
| Explore | features/discovery/explore_screen.dart | /explore | restyle |
| Listing | features/discovery/listing_detail_screen.dart | /listing/:id | restyle |
| Nearby | features/nearby/nearby_places_page.dart | (from listing) | restyle |
| Visits | features/tenant/tenant_visits_screen.dart | /tenant/visits | restyle |
| Saved | features/saved/saved_screen.dart | /saved | restyle |
| Recent | features/explore/recently_viewed_screen.dart | /recently-viewed | restyle |
| SavedSearches | features/explore/saved_searches_screen.dart | /saved-searches | restyle |
| Chat | features/chat/chat_screen.dart | /matches/:matchId/chat, /chats/:id | restyle |
| Inbox | features/chat/chat_inbox_screen.dart | /chats | restyle |
| Matches | features/matches/matches_screen.dart | /matches | restyle |
| Likes | features/likes/tenant_likes_screen.dart | /likes | restyle |
| MutualLike | features/roommates/mutual_interest_screen.dart | /flatmate/mutual | restyle |
| Match | features/roommates/finder/roommate_match_screen.dart | /roommate/match/:id | restyle |
| Finder | features/roommates/finder/roommate_finder_screen.dart (+ roommate_swipe_deck) | /roommate | restyle |
| RoommateDetail | features/roommates/roommate_detail_screen.dart | /flatmate/person/:id | restyle |
| SharedRooms | features/roommates/shared_rooms_screen.dart | /flatmate/rooms | restyle |
| SharedRoom | features/shared_home/host_shared_home_screen.dart | /post-property/shared | restyle |
| SharedHomeDetail | features/shared_home/shared_home_detail_screen.dart | /shared-homes/home/:id | restyle |
| JoinRequest | features/shared_home/join_request_screen.dart | /shared-homes/home/:id/join | restyle |
| JoinStatus | features/shared_home/join_status_screen.dart | /shared-homes/request/:id | restyle |
| OccupancySearch | features/shared_home/occupancy_search_screen.dart | (shared homes) | restyle |
| RoomieRequest / RoomieConfirm / RoomieConnect | features/find_roomie/find_roomie_{request,confirm,connect}_screen.dart | /find-roomie/request/:id, /confirm/:id, /match/:id | restyle |
| MyProfile, MyProfileStory | features/profile/profile_me_screen.dart | /profile/me | restyle (Story variant: check it is a mode of this screen) |
| Hub | features/profile/profile_hub_screen.dart | /profile | restyle |
| EditProfile | features/profile_create/profile_create_screen.dart (edit mode) | /profile/create | restyle |
| TenantProfile | features/profile/tenant_profile_screen.dart | /profile/tenant | restyle |
| Priorities | features/priorities/priorities_screen.dart | /priorities | restyle |
| AddRole | features/roles/role_setup_screens.dart, role_circle_screen.dart, role_ready_screen.dart | /onboarding/* | restyle |
| HostProfile | features/profile/host_profile_screen.dart | /profile/host | restyle |
| Inquiries | features/profile/profile_inquiries_screen.dart | /profile/inquiries | restyle |
| Settings | features/settings/settings_screen.dart | /settings | restyle |
| Notifications | features/notifications/notifications_screen.dart | /notifications | restyle |
| More | features/more/more_screen.dart | /more | restyle |
| Help | features/support/help_screen.dart | /help | restyle |
| Report | features/safety/report_block_screen.dart | /safety/report | restyle |
| HostHome | features/host/host_home_screen.dart | /host | restyle |
| ForOwners | features/owner/for_owners_screen.dart | /owners | restyle |
| OwnerDash | features/owner/owner_dashboard_screen.dart | /owner | restyle |
| ListingEditor | features/listings/listing_editor_screen.dart | /listings/edit | restyle |
| PhotoManager | features/listings/photo_manager_screen.dart | /listings/photos | restyle |
| PostChooser | features/post_property/ (route /post-property) | /post-property | restyle |
| PostOtp | features/post_property/post_otp_screen.dart | /post-property/partner/otp | restyle |
| PostConfirm | features/post_property/post_confirm_screen.dart | /post-property/owner | restyle |
| ListingPosted | OwnerPostedScreen in post_confirm_screen.dart | /post-property/owner/done | restyle |
| ListingPreview | features/listings/listing_preview_screen.dart | /listings/preview | restyle |
| ListingStats | features/owner/listing_stats_screen.dart | /owner/overview/:id | restyle |
| Leads | features/host/host_leads_screen.dart | /host/leads | restyle |
| Seekers | features/roles/seeker_matches_screen.dart | /host/top-matches, /seekers/preview/:id | restyle |
| PartnerPost | features/post_property/partner_flow_screen.dart | /post-property/partner | restyle |
| Broker | features/broker/ (route /broker) | /broker | restyle |
| BrokerBriefs / BrokerListings / BrokerVisits / BrokerChats | features/broker/broker_*_screen.dart | /broker/* | restyle |
| Brief, BriefLive | features/shared_home/tenant_home_intake.dart, features/publish/brief_live_screen.dart | (brief flow) | restyle |
| ToolsHub | features/tools/tools_screen.dart | /tools | restyle |
| Agreement | features/tools/agreement_screen.dart | /tools/agreement | restyle, sample names in fields |
| Deposit | features/tools/deposit_screen.dart | /tools/deposit | restyle |
| Receipts | features/tools/receipt_screen.dart | /tools/receipt | restyle |
| RentSplit | features/tools/split_screen.dart | /tools/split | restyle |
| Checklist | features/tools/checklist_screen.dart | /tools/checklist | restyle |
| SmartMove | features/tools/smart_move_screen.dart | /tools/smart-move | restyle |
| ServicesHub / ServiceRequest | features/services/*.dart | /services, /services/request | restyle |
| Payments | features/payments/payments_screen.dart | /payments | restyle, demo payments only |
| Premium | features/premium/premium_screen.dart | /premium | restyle, on-device demo only |
| Moderation | features/moderation/moderation_screen.dart | /moderation | restyle |
| StaffLeads | features/services/staff_service_leads_screen.dart | /moderation/service-leads | restyle |
| **AdminHome** | none | none | **missing** |
| **AdminUsers** | none | none | **missing** |
| **AdminReview** | none (no caller for `staff_review_role`) | none | **missing** |
| Loops, Main | animation sheets | n/a | not screens |

Counts: 84 exist and need restyle, 3 missing, 2 non-screens.

### 1.2 Shared widgets (README section 1)
| Widget | In lib/? | Status |
|---|---|---|
| AppBar | homizi_tab_header.dart, homizi_back.dart, section_masthead.dart | exists, different look |
| BottomNav (5 labelled tabs) | features/shell/homizi_nav.dart (HomiziBottomNav), glassy_nav_bar.dart | exists, check 5 labels |
| IconTile | only a private `_IconTile` in roommate_requirements_board.dart | **missing** (shared) |
| RowTile | option_tile.dart is closest | **missing** (shared) |
| Chip | ~15 private chips (HomiziChipView, IconChoiceChip, etc.) | **scattered**, no single shared chip |
| PrimaryButton | only private `_PrimaryButton` in auth_celebration.dart; sticky_cta.dart | **missing** (shared) |
| SecondaryButton | none | **missing** |
| StatCard | none | **missing** |
| InfoNote | none | **missing** |
| Toast | SnackBar used 75 times, no shared wrapper | **missing** (shared) |
| SwipeDeck | interest/swipe_deck.dart, roommate_swipe_deck.dart, flats_swipe_deck.dart (3 copies) | exists x3, unify |
So: 6 missing, 3 scattered or duplicated, 2 exist.

### 1.3 Theme tokens
| Token | Handoff | App today |
|---|---|---|
| CTA primary | #D63E12 | accent #F47B0B (brandOrange) |
| ink | #171A21 | #172033 |
| page bg | #F6F5F3 | soft #F7F8FA |
| card border | #EEECE8 | line #E5E7EB |
| success / danger | #E9F6EE / #14632F, #FDECEC / #B42318 | close (successWash E7F6EC, errorWash FDECEC) |
| roommates purple | bg #F1EDFD fg #5B3CC4 | homiziPurple #6A3DE8, lavender #F3EEFF |
| Fonts | Plus Jakarta Sans 700 + Inter | both bundled in pubspec, OK |
| Icon tile gradients | 8 meanings | none |
CTA height 52 / radius 14, 44x44 tap size: `withMinTouchTargets` exists. Semantics used 48 times across 664 files, so the icon-label rule is mostly unmet.

## 2. Data sources vs the live database
Checked with SELECTs on pg_class, pg_proc, information_schema, pg_policies and the edge-function list.

### 2.1 README section 6 objects
| Object | Live DB | In repo migrations | Used by app |
|---|---|---|---|
| get_registration_plan, start_role_registration, submit_role_registration | exists | yes | yes (registration_repository.dart) |
| account_identity, account_contacts, account_consents, account_offices, account_roles, match_preferences | exists | yes | yes |
| role_tenant, role_tenant_lifestyle, role_owner, role_pg_owner, role_broker, role_documents | exists | yes | yes |
| registration_steps (18 rows), registration_fields (110 rows), registration_documents | exists | yes | yes |
| identity_checks | exists | yes | KYC edge function writes it |
| views member_profile, roommate_card, tenant_brief | exist | yes | yes (member_profile 18 uses) |
| get_my_account | exists | yes (PR 174) | yes |
| prefill_shared_room_listing, shared_room_publish_check | exist | yes | yes |
| shared_home_housemates | exists | yes | yes |
| staff_review_role | exists | yes | **no caller in lib (admin missing)** |
| edge function kyc-webhook | deployed | yes | server side |
| **edge function start-kyc** | **NOT deployed** | yes (supabase/functions/start-kyc) | called 3 times by supabase_kyc_gateway.dart: **broken** |

### 2.2 Tools, services and other items you listed
| Item | Live table / RPC | Status |
|---|---|---|
| Agreement | agreements, rent_agreement_drafts, create_agreement, send_agreement, apply_esign_result | exists. Edge `create-esign` not deployed (app calls it) |
| Deposit | deposit_trackers, deposit_deductions, remind_own_deposit | exists |
| Receipts | rent_receipts | exists |
| Rent split | rent_splits | exists |
| Checklist | move_in_checklists, move_in_items | exists |
| Services | service_leads, notify_service_lead | exists. Edge `notify-service-lead` not deployed |
| Saved searches | saved_searches, saved_search_alert_log, saved_search_new_count | exists |
| Recently viewed | recent_searches, clear_recently_viewed | exists |
| Payments | payments, create_demo_payment, complete_demo_payment | exists, demo only. Edge `create-razorpay-order`, `razorpay-webhook` not deployed (intended: no real payments) |
| Premium | no table. App uses on-device DemoPremiumService (no RevenueCat key) | **no DB object**, no real premium |
| Moderation / admin | reports, staff_roles, is_staff, staff_list_reports, staff_review_report, staff_hide_listing, staff_suspend_user, staff_review_role | exists. Admin Home/People/Review screens missing |
| Push / SMS | device_tokens, notification_preferences, notifications. Edges `send-push`, `send-sms-msg91` not deployed | tables exist, senders not deployed |
| Notifications, visits, chats, matches, interests, blocks | exist | ok |

### 2.3 Every table, RPC and edge call in lib/ vs live
- `.from('x')`: 45 distinct tables/views plus storage buckets `avatars`, `listing-photos`. **0 missing on the live database.**
- `.rpc('x')`: 25 distinct (list in the checklist). **0 missing on the live database.**
- `functions.invoke`: `start-kyc` (not deployed), `create-esign` (not deployed), `create-razorpay-order` (not deployed).
- 10 old tables were archived today (property_nearby, property_listing_details, match_priority, match_commute_setting, match_office, match_signal, match_decision, match_visit, match_share, subscriptions). No lib code reads them.
- Live objects with no repo migration: views analytics_funnel, analytics_funnel_daily, analytics_funnel_steps, user_badges; functions decide_seeker_request, list_incoming_likes, list_my_request_outcomes. Repo and live are out of step here. Add them to migrations (docs only first).

## 3. Broken, dead-end or sample-data items in the app today
Checked by reading lib/, not by clicking through a build. "Verify" means the code path exists and needs a live click-test.

| # | Item | Status | File | Fix needed |
|---|---|---|---|---|
| 1 | ID check (S6) calls `start-kyc` | **broken** (function not deployed) | features/verification/supabase_kyc_gateway.dart | Deploy the `start-kyc` edge function from the repo (needs Deep's ok and KYC keys, not done by me) |
| 2 | e-sign agreement calls `create-esign` | broken in live mode | features/agreements/supabase_agreement_gateway.dart | Deploy later, or hide button until then |
| 3 | Pay flow calls `create-razorpay-order` | broken in live mode (intended, no real payments) | features/payments/payments_screen.dart | Keep demo-only, label it clearly, do not deploy |
| 4 | Partner/broker "enquiries" are a hard-coded list (Ananya Sharma, Rohan Mehta, Priya Iyer) used on the partner dashboard and chats | **sample data** (always, for real users too) | features/post_property/partner_enquiries.dart, partner_dashboard_screen.dart, partner_property_chats.dart | Read from owner_leads / list_owner_leads, empty state when none |
| 5 | "Rohan S." trust example panel and `rohanTrustName` | **sample data** | features/trust/host_trust_panels.dart, host/host_onboarding.dart, host_flow/host_spec_pages.dart | Show the real host or remove |
| 6 | Host public profile fallback persona + reviews ("Rohan M.", "Ananya S.") | sample data (demo hosts only, check real hosts never hit it) | features/discovery/host_public_profile.dart | Verify, remove fallback for real ids |
| 7 | Roommate finder falls back to the bundled catalog when the live list is empty (`usedSample`) | **sample data** | features/roommates/finder/finder_controller.dart, finder_catalog.dart | Empty state instead of catalog for signed-in users |
| 8 | Home and Search feed: sample homes mixed in for signed-in users, full sample list when no real homes (found earlier today) | **sample data** | features/discovery/data/demo_catalog.dart, coverage_listings.dart, filter_gap_listings.dart, search_flow/flow_decks.dart, listing_rank.dart, browse/browse_place.dart | Real listings only (already offered to Deep) |
| 9 | Intelligent match deck uses a bundled catalog | sample data (verify gating) | features/matching/match_catalog.dart, match_controller.dart | Read real data, empty state |
| 10 | Shared homes use shared_home_catalog | sample data (gated by `!demo` for remote, verify the fallback) | features/shared_home/shared_home_catalog.dart, shared_home_providers.dart | Empty state when no real homes |
| 11 | Find-roomie / roomie flow uses roomie_catalog, which lists Pune sample people | **sample data** | features/roommates/roomie/roomie_catalog.dart, find_roomie/* | Read roommate_card |
| 12 | Seeker boards and demo seekers | sample data (demo mode) | features/roles/demo_seekers.dart, seekers/domain/seeker_profile.dart, interest/demo_tenants.dart | Confirm unreachable when signed in |
| 13 | Payments screen puts a fake match "demo-match-lst_koramangala / Rohan M." in the list when demo | sample (demo only) | features/payments/payments_screen.dart | OK when gated, verify |
| 14 | Agreement and receipt form placeholders "Rohan Mehta", "Ananya Iyer" | sample data (hint text and agreement default fields) | features/tools/agreement_screen.dart:196-202, receipt_screen.dart | Replace with profile name via get_my_account, or neutral hint |
| 15 | Profile hub activity "Rohan M.", "Ananya Iyer" | sample (demo gateway) | features/profile/demo_profile_hub_gateway.dart | Demo only, verify |
| 16 | Premium is on-device only, nothing on the server | non-functional | features/premium/* | Decide: hide Premium or add real plan later. No real payments |
| 17 | `staff_review_role` has no UI | missing | n/a | Build Admin Review (phase 9) |
| 18 | Demo gateways (about 25 `demo_*` files) are chosen by `forceDemoModeProvider` | by design | lib/features/**/demo_*.dart | Keep for the demo login only. Never reach real accounts |
| 19 | Hard-coded Pune/Bengaluru demo city lists in catalogs | conflicts with same-city logic | finder_catalog.dart, demo_catalog.dart, roomie_catalog.dart | Same city only, no fixed city list |
| 20 | Accessibility: icons without labels | partial (48 Semantics uses) | whole app | Do while restyling each screen |

### 3.1 Every Supabase object the app calls, status
- Tables/views, all **ok on live DB**: member_profile, properties, property_photos, property_features, property_private_details, messages, role_tenant, recent_searches, shared_home_join_requests, saved_searches, move_in_items, interests, account_offices, account_identity, visit_requests, user_badges, tenant_brief, support_tickets, service_leads, roommate_shortlists, roommate_joint_requests, notifications, matches, conversations, shared_home_housemates, shared_home_details, roommate_card, role_tenant_lifestyle, role_pg_owner, role_owner, role_broker, rent_receipts, rent_agreement_drafts, notification_preferences, move_in_checklists, match_preferences, device_tokens, deposit_trackers, deposit_deductions, conversation_members, account_contacts, staff_roles, role_documents, reports, rent_splits, payments, localities, listing_views, identity_checks, contact_consents, blocks, analytics_events, agreements, account_consents.
- RPCs, all **ok**: clear_recently_viewed, delete_my_verification, delete_own_account, ensure_own_account, get_my_account, host_live_seekers, list_my_listings, open_conversation, prefill_shared_room_listing, profile_activity, propose_visit_time, public_listings, request_mock_verification, request_visit, respond_visit, seekers_for_my_listings, send_message, shared_room_publish_check, staff_hide_listing, staff_list_reports, staff_review_report, staff_suspend_user, plus registration RPCs in registration_repository.dart.
- Storage buckets used: avatars, listing-photos (not checked for existence in this pass, only table/RPC catalog).

## 4. central_registration.sql vs live
- Tables (17), views (3), functions (10), enum types (8), indexes, the 3 guard triggers, and the 2 documented policies: **all already exist live**. 216 of 216 documented columns exist.
- Live has **extra** columns beyond the doc: identity_checks.id_last4, role_pg_owner.gate_closing_time, role_tenant.open_to_flatmates, roommate_seeking_role, visible_to_hosts, role_tenant_lifestyle.flatmate_note, flatmate_occupancy, pets_welcome. Live also has own-row insert/select/update policies on every central table, which the doc does not list.
- Live functions have been changed after this file (single-source switch, answered-only score, fix_listing_match, restore_roommate_optin). Re-running the file would **overwrite them with older bodies** (it uses `create or replace function` 10 times).
- It uses plain `create type` (8 times) and `create table` (17 times, no `if not exists`), so it would **fail on the first statement** inside its transaction and change nothing.
- The other two docs files (`get_my_account`, `disable_unused_tables`) are byte-identical to `supabase/migrations/20261203120100` and `...120000` which are already applied.
- Verdict: **not needed and not safe to run.** Keep it in docs/handoff/database/ as a reference only. Do not put it in supabase/migrations.

## 5. Conflicts with Deep's standing rules
1. **Pune only.** README says Homizi is "for Pune". Deep's rule is same city only. Build same-city logic from the user's own city, with no fixed Pune list. Catalogs with Pune lists must go.
2. **Sample names.** Screens carry Asha, Rohan, Priya, ₹14,500, 15 Jan. Rule: no fake data. Every value must come from the database, empty state otherwise (README rule 2 agrees).
3. **Payments and Premium.** Designs have Payments and Premium screens. Rule: no real payments. Keep them demo-only, with no Razorpay or RevenueCat go-live.
4. **Never default an answer.** Designs show pre-selected chips and sliders. Start them unselected. Only answered fields count in scores.
5. **Ask once.** Several designs (Priorities city, Office, Brief) re-ask things. Read them from get_my_account instead.
6. **Never apply migrations without Deep's yes.** README tells us to "run the SQL in order". Not applicable: all three are already live or must not run.
7. **Phone privacy** (README rule 3) matches our contact-consent tables. No conflict.
8. **New outside services.** start-kyc needs a KYC vendor key, e-sign and push need vendor keys. Ask Deep before deploying any.
9. **Design colours** change the brand CTA from #F47B0B to #D63E12. Confirm that with Deep before the theme phase.

## 6. Screen-flow taps (S1 to S34 and the named screens)
- About 341 table rows, 45 "Stays here" toast messages. Every `→` target resolves to an existing route except Admin: home, Admin: people, Admin: review (Staff: reports maps to /moderation, Staff: service leads to /moderation/service-leads).
- Every "Stays here" toast needs a check that the app shows exactly that message from real data (about 45 toasts, none checked yet). Examples with sample names such as "Your home was sent to Asha" and "It's a match with Priya!" must use the real person's name.
- A per-tap click test needs a build and the demo login. Not done in this pass. That would be the first QA task of phase 2.

## 7. Phase plan (README section 5)
Draft migration names only. No SQL written.

| Phase | Screens | DB objects | New migrations needed |
|---|---|---|---|
| 1 Theme + shared widgets | AppBar, BottomNav, IconTile, RowTile, Chip, PrimaryButton, SecondaryButton, StatCard, InfoNote, Toast, SwipeDeck (unify 3) | none | none |
| 2 Routes | route for every screen in screen-flow, add the 3 admin routes (guarded by staff/admin), tap-by-tap click test | `is_staff` | none |
| 3 Start / sign-up | Splash, Login, Otp, RoleSelect, SignUp, Office, Personalize, Kyc, SignupDone | registration RPCs and tables (exist), `start-kyc` edge function | none for tables. **Deploy start-kyc** (needs Deep's ok and keys) |
| 4 Tenant | Home, Search, Listing, Nearby, Visits, Saved, Recent, Chat, Inbox, Matches, Likes, Brief, BriefLive, TenantHome, ProfileGaps | existing | `20261204100000_declare_missing_live_objects.sql` (docs-only capture of the 4 views and 3 functions that exist live without a migration, so repo = live). Remove sample catalogs from the Home/Search feed. |
| 5 Roommates | Finder, MutualLike, RoommateDetail, SharedRooms, SharedHomeDetail, JoinRequest, JoinStatus, OccupancySearch, Roomie*, Match | roommate_card, shared_home_*, list_roommate_seekers | none expected. Remove roomie_catalog and finder fallback |
| 6 Profile | MyProfile (+Story), EditProfile, TenantProfile, Priorities, AddRole, HostProfile, Hub, More, Settings, Notifications, Inquiries | get_my_account, member_profile, match_preferences | none expected |
| 7 Owner / PG / broker | HostHome, ForOwners, OwnerDash, ListingEditor, PhotoManager, PostChooser, PostOtp, PostConfirm, ListingPosted, ListingPreview, ListingStats, Leads, Seekers, PartnerPost, Broker*, SharedRoom (host a room) | owner_leads, list_owner_leads, tenant_brief, role_* | none expected. Replace hard-coded partner_enquiries with owner_leads |
| 8 Tools | ToolsHub, Agreement, Deposit, Receipts, RentSplit, Checklist, SmartMove, ServicesHub, ServiceRequest, SavedSearches, Payments, Premium | tables exist | Likely none. If Premium is wanted: `20261205100000_premium_status.sql` (draft name). `create-esign` and razorpay edges stay off |
| 9 Admin | AdminHome, AdminUsers, AdminReview, Moderation, StaffLeads | staff_review_role, staff_list_reports, staff_review_report, staff_hide_listing, staff_suspend_user | Probably `20261206100000_admin_overview_rpcs.sql` (draft name) for an admin home count RPC and a people list RPC, if existing RPCs are not enough |
