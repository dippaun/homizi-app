# Homizi flow legend — single source (target)

Companion to `flow-all-in-one.png`. Starts from main `a4b77c5` (PRs 171–173) and shows how every screen should connect so each detail is **asked once at sign-up and read from the same place everywhere**. 3 Dec 2026, Asia/Calcutta.

Use the numbers to say what to keep or cut, for example: **remove C12**, or **connect S5 to T3**. IDs from the old legend are kept; new ones start at S34, T106, C194.

- **S#** = screen
- **T#** = table, view, RPC, storage, Maps, or sample source the app calls
- **C#** = one connection from a screen to a source
- **U#** = a database table or view the Flutter app does not call
- Style on the diagram: **solid** = writes or reads/writes, **dashed** = reads only

Tools, agreements, payments, support, moderation and services are not drawn here; they are in `screen-data-map.md`.

## The rule

1. Sign-up (S3) asks each question once and writes it to one central table (T1–T13).
2. Every other screen **reads** that same row. A screen that shows an answer (Priorities, Profile, Roommate finder, Host a room) shows it filled in; its **Edit** writes the same row.
3. People are always shown through `member_profile` (T60) or `roommate_card` (T61); owners and brokers see tenants through `tenant_brief` (T15).
4. Adding a second role (owner, PG, broker) runs only that role's missing questions through T63–T65. Nothing already answered is asked again.

## What changes, in numbers

| | Old legend | This legend |
|---|---|---|
| Connections | 193 | 184 (34 removed, 25 added) |
| Screens reading or writing old profile tables | 19 of 33 | 0 of 34 |
| Writes per profile save | 2–3 (old table + new table + sync trigger) | 1 |
| Calls to load the signed-in account | 6 | 1 (`get_my_account`) |

## Release order

| Step | What | Files | Safe to do now? |
|---|---|---|---|
| 1 | Disable 10 tables nothing uses (U7–U15, U21). Moved to schema `archive`, data kept, one-line restore. Stops by itself if anything still uses them. | `20261203120000_disable_unused_tables.sql`, `20261203120001_restore_unused_tables.sql` | Yes |
| 1 | Add `get_my_account` (T106). | `20261203120100_get_my_account.sql` | Yes |
| 1 | Turn `docs/staging_apply_VERIFY_1021.sql` into a real migration, or delete `apply_profile_verification` from the app. Today a database built from migrations does not have it. | — | Yes |
| 2 | App release: change the connections marked *Changed*, *New* and *Removed* below. | Flutter | After step 1 |
| 3 | Same release, server side: point the 20 functions listed under **Server functions** at the central tables, make `kyc-webhook` write `identity_checks`, then drop the `zz_regen_sync` triggers. | SQL | **Together with step 2** — while the old→new sync runs, an old value overwrites a newer central value (it uses `coalesce(old, new)`). |
| 4 | When no app or server code calls them (check with the same script as step 1), disable the *Retire* tables. | SQL | After 2–3 are live for a week |

## Screens

| ID | Screen | File | Stage |
|---|---|---|---|
| S1 | Login | `login_screen.dart` | Sign-in / Sign-up |
| S2 | Contact OTP | `contact_otp_screen.dart` | Sign-in / Sign-up |
| S3 | Sign-up wizard | `profile_create_screen.dart + role_questions.dart` | Sign-in / Sign-up |
| S4 | Office during sign-up | `office_location_screen.dart` | Sign-in / Sign-up |
| S5 | Personalize (optional) | `personalize_screen.dart` | Sign-in / Sign-up |
| S6 | Verify identity / KYC | `kyc_screen.dart` | Verify |
| S7 | Home swipe | `home_screen.dart` | Home / Search |
| S8 | Search + matches | `search_properties_screen.dart` | Home / Search |
| S9 | Explore | `explore_screen.dart` | Home / Search |
| S10 | Listing detail | `listing_detail_screen.dart` | Listing |
| S11 | Commute from office | `listing_detail_sections.dart` | Listing |
| S12 | Nearby places | `nearby_places_page.dart` | Listing |
| S13 | Priorities | `priorities_screen.dart` | Priorities |
| S14 | Roommate finder | `roommate_finder_screen.dart` | Roommates / Likes / Chats / Matches |
| S15 | Roommate preview / detail / match | `roommate_*_screen.dart` | Roommates / Likes / Chats / Matches |
| S16 | Likes | `tenant_likes_screen.dart` | Roommates / Likes / Chats / Matches |
| S17 | Matches | `matches_screen.dart` | Roommates / Likes / Chats / Matches |
| S18 | Chat inbox | `chat_inbox_screen.dart` | Roommates / Likes / Chats / Matches |
| S19 | Match chat + direct chat | `chat_screen.dart / direct_chat_screen.dart` | Roommates / Likes / Chats / Matches |
| S20 | My profile | `profile_me_screen.dart` | Profile |
| S21 | Profile hub | `profile_hub_screen.dart` | Profile |
| S22 | Edit profile | `edit_profile_screen.dart` | Profile |
| S23 | Tenant profile | `tenant_profile_screen.dart` | Profile |
| S24 | Host profile | `host_profile_screen.dart` | Profile |
| S25 | Settings / delete account | `settings_screen.dart` | Profile |
| S26 | Listing editor / photos | `listing_editor_screen.dart` | Owner listings |
| S27 | Owner dashboard / stats | `owner_dashboard_screen.dart` | Owner listings |
| S28 | Host onboarding | `host_onboarding_screen.dart` | Owner listings |
| S29 | Host leads + visits | `host_leads_screen.dart / host_visits_screen.dart` | Owner listings |
| S30 | Seekers for my listings | `seeker_matches_screen.dart / host_match_deck.dart` | Owner listings |
| S31 | Partner / PG post flow | `partner_flow_screen.dart` | Owner listings |
| S32 | Shared-room post | `host_shared_home_screen.dart` | Owner listings |
| S33 | Broker registration + listings | `broker_*.dart` | Owner listings |
| S34 | Notifications | `notifications_screen.dart` | Profile |

## Sources (T#)

| ID | Source | Group | Status |
|---|---|---|---|
| T1 | account_identity | New central table | Single source |
| T2 | account_contacts | New central table | Single source |
| T3 | account_consents | New central table | Single source |
| T4 | role_tenant | New central table | Single source |
| T5 | role_tenant_lifestyle | New central table | Single source |
| T6 | role_owner | New central table | Single source |
| T7 | role_pg_owner | New central table | Single source |
| T8 | role_broker | New central table | Single source |
| T9 | role_documents | New central table | Single source |
| T10 | account_offices | New central table | Single source |
| T11 | match_preferences | New central table | Single source |
| T12 | identity_checks | New central table | Single source |
| T13 | shared_home_housemates | New central table | Single source |
| T15 | tenant_brief (view) | New central view | Single source |
| T20 | profiles | Older table | Retire (step 3): no app calls after step 2 |
| T21 | users | Older table | Keep: core account row (id, status); role now from account_roles |
| T22 | private_contacts | Older table | Retire (step 3): no app calls after step 2 |
| T23 | consent_records | Older table | Retire (step 3): no app calls after step 2 |
| T24 | tenant_preferences | Older table | Retire (step 3): no app calls after step 2 |
| T25 | host_profiles | Older table | Retire (step 3): no app calls after step 2 |
| T26 | broker_profiles | Older table | Retire (step 3): no app calls after step 2 |
| T27 | profile_details | Older table | Retire (step 3): no app calls after step 2 |
| T28 | office_locations | Older table | Retire (step 3): no app calls after step 2 |
| T29 | properties | Older table | Keep |
| T30 | property_features | Older table | Keep |
| T31 | property_photos | Older table | Keep |
| T32 | property_private_details | Older table | Keep |
| T33 | listing_requirements | Older table | Retire (step 3): no app calls after step 2 |
| T34 | interests | Older table | Keep |
| T35 | matches | Older table | Keep |
| T36 | conversations | Older table | Keep |
| T37 | conversation_members | Older table | Keep |
| T38 | messages | Older table | Keep |
| T39 | visit_requests | Older table | Keep |
| T40 | contact_consents | Older table | Keep |
| T41 | priority_rank | Older table | Retire (step 3): no app calls after step 2 |
| T42 | priority_preferences | Older table | Retire (step 3): no app calls after step 2 |
| T43 | roommate_profiles | Older table | Retire (step 3): no app calls after step 2 |
| T44 | roommate_lifestyle | Older table | Retire (step 3): no app calls after step 2 |
| T45 | listing_views | Older table | Keep |
| T46 | saved_searches | Older table | Keep |
| T47 | recent_searches | Older table | Keep |
| T48 | localities | Older table | Keep |
| T49 | analytics_events | Older table | Keep |
| T50 | identity_verifications | Older table | Retire (step 3): no app calls after step 2 |
| T51 | property_partner_applications | Older table | Retire (step 3): no app calls after step 2 |
| T52 | shared_home_details | Older table | Keep: occupancy_type only; housemates jsonb no longer written |
| T53 | shared_home_join_requests | Older table | Keep: requester name comes from member_profile |
| T54 | notification_preferences | Older table | Keep |
| T55 | device_tokens | Older table | Keep |
| T60 | member_profile (view) | View or RPC | Keep |
| T61 | roommate_card (view) | View or RPC | Keep |
| T62 | user_badges (view) | View or RPC | Keep |
| T63 | RPC start_role_registration | View or RPC | Keep |
| T64 | RPC get_registration_plan | View or RPC | Keep |
| T65 | RPC submit_role_registration | View or RPC | Keep |
| T66 | RPC ensure_own_account | View or RPC | Keep: server body must read central tables (step 3) |
| T67 | RPC staging_create_test_user | View or RPC | Keep |
| T68 | RPC public_listings | View or RPC | Keep |
| T69 | RPC create_interest | View or RPC | Keep: server body must read central tables (step 3) |
| T70 | RPC undo_last_interest | View or RPC | Keep |
| T71 | RPC create_mutual_match | View or RPC | Keep |
| T72 | RPC requirement_listing_match | View or RPC | Keep: server body must read central tables (step 3) |
| T73 | RPC record_listing_view | View or RPC | Keep |
| T74 | RPC get_listing_view_counts | View or RPC | Keep |
| T75 | RPC saved_search_new_count | View or RPC | Keep |
| T76 | RPC request_listing_photos | View or RPC | Keep |
| T77 | RPC get_precise_address | View or RPC | Keep |
| T78 | RPC owner_reply_hours | View or RPC | Keep |
| T79 | RPC list_roommate_seekers | View or RPC | Keep: server body must read central tables (step 3) |
| T80 | RPC roommate_compatibility_breakdown | View or RPC | Keep: server body must read central tables (step 3) |
| T81 | RPC open_conversation | View or RPC | Keep |
| T82 | RPC send_message | View or RPC | Keep |
| T83 | RPC get_or_create_direct_conversation | View or RPC | Keep |
| T84 | RPC mark_conversation_read | View or RPC | Keep |
| T85 | RPC request_visit / propose_visit_time / respond_visit / get_visit_address | View or RPC | Keep |
| T86 | RPC profile_activity | View or RPC | Keep: server body must read central tables (step 3) |
| T87 | RPC delete_own_account | View or RPC | Keep |
| T88 | RPC publish_listing | View or RPC | Keep |
| T90 | RPC list_my_listings | View or RPC | Keep |
| T91 | RPC get_my_listing_stats | View or RPC | Keep |
| T92 | RPC list_owner_leads | View or RPC | Keep |
| T93 | RPC list_property_interests | View or RPC | Keep |
| T94 | RPC set_my_listing_status | View or RPC | Keep |
| T95 | RPC set_owner_lead_status | View or RPC | Keep |
| T96 | RPC apply_host_onboarding | View or RPC | Retire (step 3): owner/PG sign-up goes through the registration RPCs |
| T97 | RPC host_live_seekers | View or RPC | Keep: server body must read central tables (step 3) |
| T98 | RPC seekers_for_my_listings | View or RPC | Keep: server body must read central tables (step 3) |
| T99 | RPC prefill_shared_room_listing | View or RPC | Keep |
| T100 | RPC shared_room_publish_check | View or RPC | Keep |
| T101 | RPC record_kyc_consent | View or RPC | Keep |
| T102 | RPC delete_my_verification | View or RPC | Keep |
| T103 | RPC apply_profile_verification | View or RPC | Remove: not in migrations (only docs/staging_apply_VERIFY_1021.sql); KYC uses start-kyc |
| T104 | RPC request_mock_verification | View or RPC | Keep |
| T105 | RPC grant_contact_consent / revoke_contact_consent | View or RPC | Keep: server body must read central tables (step 3) |
| T106 | RPC get_my_account | View or RPC | New: 20261203120100_get_my_account.sql |
| T110 | supabase.auth (OTP, password, OAuth, session) | Auth / storage / Maps / device | Keep |
| T111 | Storage avatars | Auth / storage / Maps / device | Keep |
| T112 | Storage listing-photos | Auth / storage / Maps / device | Keep |
| T113 | Device store (office, priorities, personalize) | Auth / storage / Maps / device | Keep for app settings only (language, theme); no profile data |
| T114 | Google Maps / Places / Distance Matrix | Auth / storage / Maps / device | Keep |
| T115 | Edge function start-kyc | Auth / storage / Maps / device | Keep |
| T120 | DemoCatalog homes (bundled sample listings) | Sample / demo data | Keep |
| T121 | finder_catalog (bundled sample roommates) | Sample / demo data | Keep |
| T122 | demo_inbox (bundled sample chats) | Sample / demo data | Keep |
| T123 | realisticNearbyPlaces (bundled estimates) | Sample / demo data | Keep |

## Connections

Only the connections the app should have. *Changed* shows what it pointed to before.

| ID | From | To | Direction | Change | Note |
|---|---|---|---|---|---|
| C1 | S1 Login | T110 supabase.auth (OTP, password, OAuth, session) | writes | Same | signInWithOtp, signInWithPassword, signUp, signInWithOAuth |
| C2 | S1 Login | T67 RPC staging_create_test_user | writes | Same | demo login only, when DEMO_LOGIN=true |
| C3 | S1 Login | T66 RPC ensure_own_account | writes | Same, note updated | after sign-in; server body must create central rows (step 3) |
| C194 | S1 Login | T106 RPC get_my_account | reads | New | one call: identity, contacts, roles, consents, KYC, office; decides sign-up or home |
| C10 | S2 Contact OTP | T110 supabase.auth (OTP, password, OAuth, session) | writes | Same | verifyOTP and signInWithOtp resend |
| C11 | S3 Sign-up wizard | T63 RPC start_role_registration | writes | Same | start_role_registration |
| C12 | S3 Sign-up wizard | T64 RPC get_registration_plan | reads | Same | get_registration_plan |
| C13 | S3 Sign-up wizard | T65 RPC submit_role_registration | writes | Same | submit_role_registration |
| C14 | S3 Sign-up wizard | T1 account_identity | reads/writes | Same | persist / overlay draft |
| C15 | S3 Sign-up wizard | T2 account_contacts | writes | Same | mirror contacts |
| C16 | S3 Sign-up wizard | T3 account_consents | writes | Same | mirror consents |
| C17 | S3 Sign-up wizard | T4 role_tenant | reads/writes | Same | persist tenant role |
| C18 | S3 Sign-up wizard | T5 role_tenant_lifestyle | reads/writes | Same | persist lifestyle |
| C19 | S3 Sign-up wizard | T6 role_owner | writes | Same | owner questions in role_questions.dart |
| C20 | S3 Sign-up wizard | T7 role_pg_owner | writes | Same | PG owner questions in role_questions.dart |
| C21 | S3 Sign-up wizard | T8 role_broker | writes | Same | broker questions in role_questions.dart |
| C22 | S3 Sign-up wizard | T9 role_documents | writes | Same | role document uploads |
| C23 | S3 Sign-up wizard | T11 match_preferences | writes | Same | mirrorMatch during persist |
| C24 | S3 Sign-up wizard | T60 member_profile (view) | reads | Same, note updated | member_profile only (drop the profiles fallback) |
| C25 | S3 Sign-up wizard | T61 roommate_card (view) | reads | Same | roommate_card overlay |
| C26 | S3 Sign-up wizard | T12 identity_checks | reads | Same | identity_checks is read-only from the app |
| C195 | S3 Sign-up wizard | T10 account_offices | reads | New | office already saved (shown, not asked again) |
| C196 | S3 Sign-up wizard | T111 Storage avatars | writes | New | profile photo upload |
| C197 | S3 Sign-up wizard | T115 Edge function start-kyc | reads/writes | New | identity check during sign-up |
| C29 | S4 Office during sign-up | T10 account_offices | reads/writes | Same | load prefers account_offices; save mirrors here |
| C32 | S4 Office during sign-up | T114 Google Maps / Places / Distance Matrix | reads | Same | Google Places suggestions |
| C33 | S5 Personalize (optional) | T113 Device store (office, priorities, personalize) | reads/writes | Same, note updated | app settings only (language, theme); no profile data |
| C35 | S5 Personalize (optional) | T114 Google Maps / Places / Distance Matrix | reads | Same | Google Places city suggestions |
| C198 | S5 Personalize (optional) | T1 account_identity | reads/writes | New | city: same field as sign-up, pre-filled |
| C37 | S6 Verify identity / KYC | T12 identity_checks | reads | Same | identity_checks is read-only from the app |
| C38 | S6 Verify identity / KYC | T115 Edge function start-kyc | reads/writes | Same | start-kyc status, refresh, and start |
| C39 | S6 Verify identity / KYC | T101 RPC record_kyc_consent | writes | Same | record_kyc_consent |
| C40 | S6 Verify identity / KYC | T102 RPC delete_my_verification | writes | Same | delete_my_verification |
| C42 | S6 Verify identity / KYC | T104 RPC request_mock_verification | writes | Same | request_mock_verification, staging only |
| C43 | S7 Home swipe | T68 RPC public_listings | reads | Same | public_listings for guest published cards |
| C44 | S7 Home swipe | T29 properties | reads | Same | properties |
| C45 | S7 Home swipe | T30 property_features | reads | Same | property_features |
| C46 | S7 Home swipe | T31 property_photos | reads | Same | property_photos |
| C47 | S7 Home swipe | T60 member_profile (view) | reads | Changed (was T20 profiles) | host name, photo, verified badge |
| C48 | S7 Home swipe | T4 role_tenant | reads | Changed (was T24 tenant_preferences) | ranking uses the tenant answers from sign-up |
| C49 | S7 Home swipe | T62 user_badges (view) | reads | Same | user_badges view |
| C50 | S7 Home swipe | T111 Storage avatars | reads | Same | avatar public URLs |
| C51 | S7 Home swipe | T112 Storage listing-photos | reads | Same | listing photo public URLs |
| C52 | S7 Home swipe | T1 account_identity | reads | Same | current_city used as the same-city filter |
| C53 | S7 Home swipe | T34 interests | reads | Same | saved / liked ids |
| C54 | S7 Home swipe | T69 RPC create_interest | writes | Same | swipe interest |
| C55 | S7 Home swipe | T70 RPC undo_last_interest | writes | Same | undo last interest |
| C56 | S7 Home swipe | T35 matches | reads | Same | existing matches |
| C57 | S7 Home swipe | T120 DemoCatalog homes (bundled sample listings) | reads | Same, note updated | guest / demo mode only; never mixed into a signed-in live feed |
| C199 | S7 Home swipe | T11 match_preferences | reads | New | priority order for ranking |
| C58 | S8 Search + matches | T29 properties | reads | Same | same listing feed as Home |
| C59 | S8 Search + matches | T72 RPC requirement_listing_match | reads | Same, note updated | server body must read role_tenant (step 3) |
| C60 | S8 Search + matches | T4 role_tenant | reads | Changed (was T33 listing_requirements) | requirements = tenant answers (budget, areas, move-in) |
| C61 | S8 Search + matches | T10 account_offices | reads | Same | saved office for commute score |
| C62 | S8 Search + matches | T1 account_identity | reads | Same | viewer city from account_identity.current_city |
| C63 | S8 Search + matches | T4 role_tenant | reads | Same | viewer city fallback: role_tenant.search_city |
| C64 | S9 Explore | T29 properties | reads | Same | same listing feed |
| C65 | S9 Explore | T45 listing_views | reads | Same | listing_views counts |
| C66 | S9 Explore | T48 localities | reads | Same | localities (0 rows in the live database) |
| C67 | S9 Explore | T46 saved_searches | reads/writes | Same | saved_searches |
| C68 | S9 Explore | T47 recent_searches | reads/writes | Same | recent_searches |
| C69 | S9 Explore | T73 RPC record_listing_view | writes | Same | record_listing_view |
| C70 | S9 Explore | T74 RPC get_listing_view_counts | reads | Same | get_listing_view_counts |
| C71 | S9 Explore | T75 RPC saved_search_new_count | reads | Same | saved_search_new_count |
| C72 | S9 Explore | T76 RPC request_listing_photos | writes | Same | request_listing_photos |
| C73 | S10 Listing detail | T29 properties | reads | Same | listing row |
| C74 | S10 Listing detail | T31 property_photos | reads | Same | property_photos |
| C75 | S10 Listing detail | T77 RPC get_precise_address | reads | Same | get_precise_address |
| C76 | S10 Listing detail | T78 RPC owner_reply_hours | reads | Same | owner_reply_hours |
| C77 | S10 Listing detail | T73 RPC record_listing_view | writes | Same | record_listing_view |
| C78 | S10 Listing detail | T49 analytics_events | writes | Same | analytics_events listing_view |
| C79 | S10 Listing detail | T69 RPC create_interest | writes | Same | interest from the detail page |
| C80 | S10 Listing detail | T105 RPC grant_contact_consent / revoke_contact_consent | writes | Same | grant or revoke contact consent |
| C200 | S10 Listing detail | T60 member_profile (view) | reads | New | host card: name, photo, verified, response time |
| C81 | S11 Commute from office | T10 account_offices | reads | Same | OfficeRepository: account_offices first |
| C84 | S11 Commute from office | T114 Google Maps / Places / Distance Matrix | reads | Same | Distance Matrix minutes and Maps Static |
| C85 | S12 Nearby places | T114 Google Maps / Places / Distance Matrix | reads | Same | Google Places Nearby |
| C86 | S12 Nearby places | T123 realisticNearbyPlaces (bundled estimates) | reads | Same | only if the Places call fails |
| C90 | S13 Priorities | T11 match_preferences | reads/writes | Changed (direction) | factor order + must-haves only; values come from T4/T5 |
| C91 | S13 Priorities | T1 account_identity | reads | Same | city seeded from account_identity.current_city |
| C92 | S13 Priorities | T4 role_tenant | reads | Same | city seeded from role_tenant.search_city |
| C201 | S13 Priorities | T4 role_tenant | reads | New | budget, areas, move-in shown as filled; "Edit" opens S23 |
| C202 | S13 Priorities | T5 role_tenant_lifestyle | reads | New | lifestyle shown as filled; "Edit" opens S23 |
| C93 | S14 Roommate finder | T79 RPC list_roommate_seekers | reads | Same, note updated | server body must read roommate_card (step 3) |
| C94 | S14 Roommate finder | T61 roommate_card (view) | reads | Same | roommate_card |
| C97 | S14 Roommate finder | T34 interests | reads | Same | interests |
| C98 | S14 Roommate finder | T69 RPC create_interest | writes | Same | create_interest |
| C99 | S14 Roommate finder | T71 RPC create_mutual_match | writes | Same | create_mutual_match |
| C100 | S14 Roommate finder | T121 finder_catalog (bundled sample roommates) | reads | Same, note updated | guest / demo mode only |
| C101 | S15 Roommate preview / detail / match | T79 RPC list_roommate_seekers | reads | Same, note updated | server body must read roommate_card (step 3) |
| C102 | S15 Roommate preview / detail / match | T80 RPC roommate_compatibility_breakdown | reads | Same, note updated | server body must read role_tenant_lifestyle (step 3) |
| C103 | S15 Roommate preview / detail / match | T69 RPC create_interest | writes | Same | create_interest |
| C104 | S15 Roommate preview / detail / match | T71 RPC create_mutual_match | writes | Same | create_mutual_match |
| C105 | S16 Likes | T34 interests | reads | Same | liked home ids; UUIDs only, samples excluded when signed in |
| C106 | S16 Likes | T35 matches | reads | Same | mutual matches |
| C107 | S16 Likes | T79 RPC list_roommate_seekers | reads | Same | liked roommates; skipped when the finder deck is sample |
| C108 | S16 Likes | T36 conversations | reads | Same | chat count |
| C109 | S17 Matches | T35 matches | reads | Same | matches table |
| C110 | S17 Matches | T34 interests | reads | Same | realtime on interests |
| C111 | S17 Matches | T120 DemoCatalog homes (bundled sample listings) | reads | Same, note updated | demo mode only |
| C112 | S18 Chat inbox | T36 conversations | reads | Same | conversations, signed-in |
| C113 | S18 Chat inbox | T37 conversation_members | reads | Same | conversation_members |
| C114 | S18 Chat inbox | T38 messages | reads | Same | messages preview |
| C115 | S18 Chat inbox | T35 matches | reads | Same | matches linked to threads |
| C116 | S18 Chat inbox | T60 member_profile (view) | reads | Changed (was T20 profiles) | other person: name, photo, badge |
| C117 | S18 Chat inbox | T29 properties | reads | Same | listing preview on a thread |
| C118 | S18 Chat inbox | T122 demo_inbox (bundled sample chats) | reads | Same | only when signed out, force-demo, or no Supabase |
| C119 | S19 Match chat + direct chat | T81 RPC open_conversation | reads/writes | Same | open_conversation |
| C120 | S19 Match chat + direct chat | T82 RPC send_message | writes | Same | send_message |
| C121 | S19 Match chat + direct chat | T83 RPC get_or_create_direct_conversation | reads/writes | Same | get_or_create_direct_conversation |
| C122 | S19 Match chat + direct chat | T84 RPC mark_conversation_read | writes | Same | mark_conversation_read |
| C123 | S19 Match chat + direct chat | T85 RPC request_visit / propose_visit_time / respond_visit / get_visit_address | reads/writes | Same | visit request / propose / respond / get_visit_address |
| C124 | S19 Match chat + direct chat | T38 messages | reads/writes | Same | messages |
| C125 | S19 Match chat + direct chat | T39 visit_requests | reads/writes | Same | visit_requests |
| C126 | S19 Match chat + direct chat | T36 conversations | reads | Same | conversations |
| C203 | S19 Match chat + direct chat | T60 member_profile (view) | reads | New | chat header: name, photo, badge |
| C132 | S20 My profile | T60 member_profile (view) | reads | Same | member_profile |
| C133 | S20 My profile | T86 RPC profile_activity | reads | Same | profile_activity |
| C135 | S20 My profile | T10 account_offices | reads | Same | account_offices first |
| C139 | S20 My profile | T35 matches | reads | Same | matches activity |
| C140 | S20 My profile | T29 properties | reads | Same | own / related properties |
| C141 | S20 My profile | T39 visit_requests | reads | Same | visit_requests |
| C142 | S20 My profile | T11 match_preferences | reads | Changed (was T42 priority_preferences) | priorities summary |
| C143 | S20 My profile | T111 Storage avatars | reads | Same | avatar |
| C204 | S20 My profile | T106 RPC get_my_account | reads | New | own account: contacts, roles, KYC |
| C144 | S21 Profile hub | T86 RPC profile_activity | reads | Same | profile_activity |
| C145 | S21 Profile hub | T60 member_profile (view) | reads | Changed (was T20 profiles) | how others see you |
| C146 | S21 Profile hub | T10 account_offices | reads | Same | account_offices |
| C147 | S21 Profile hub | T12 identity_checks | reads | Changed (was T50 identity_verifications) | KYC status |
| C148 | S21 Profile hub | T11 match_preferences | reads | Changed (was T42 priority_preferences) | priorities summary |
| C205 | S21 Profile hub | T106 RPC get_my_account | reads | New | own account summary |
| C150 | S22 Edit profile | T1 account_identity | reads/writes | Changed (direction) | name, public name, city, languages, show-age |
| C151 | S22 Edit profile | T2 account_contacts | reads/writes | Changed (direction) | email (mobile changes go through OTP) |
| C152 | S22 Edit profile | T111 Storage avatars | writes | Same | avatar upload |
| C153 | S23 Tenant profile | T4 role_tenant | reads/writes | Changed (was T24 tenant_preferences) | same budget/areas/move-in fields as sign-up |
| C206 | S23 Tenant profile | T5 role_tenant_lifestyle | reads/writes | New | same lifestyle fields as sign-up |
| C154 | S24 Host profile | T6 role_owner | reads/writes | Changed (was T25 host_profiles) | owner answers from sign-up |
| C207 | S24 Host profile | T7 role_pg_owner | reads/writes | New | PG owner answers from sign-up |
| C156 | S25 Settings / delete account | T55 device_tokens | reads/writes | Same | device_tokens |
| C157 | S25 Settings / delete account | T87 RPC delete_own_account | writes | Same | delete_own_account |
| C158 | S25 Settings / delete account | T110 supabase.auth (OTP, password, OAuth, session) | writes | Same | signOut |
| C159 | S26 Listing editor / photos | T29 properties | reads/writes | Same | properties |
| C160 | S26 Listing editor / photos | T30 property_features | reads/writes | Same | property_features |
| C161 | S26 Listing editor / photos | T31 property_photos | reads/writes | Same | property_photos |
| C162 | S26 Listing editor / photos | T32 property_private_details | reads/writes | Same | property_private_details |
| C163 | S26 Listing editor / photos | T112 Storage listing-photos | writes | Same | listing-photos upload |
| C164 | S26 Listing editor / photos | T88 RPC publish_listing | writes | Same | publish_listing |
| C165 | S27 Owner dashboard / stats | T90 RPC list_my_listings | reads | Same | list_my_listings |
| C166 | S27 Owner dashboard / stats | T91 RPC get_my_listing_stats | reads | Same | get_my_listing_stats |
| C167 | S27 Owner dashboard / stats | T92 RPC list_owner_leads | reads | Same | list_owner_leads |
| C168 | S27 Owner dashboard / stats | T93 RPC list_property_interests | reads | Same | list_property_interests |
| C169 | S27 Owner dashboard / stats | T78 RPC owner_reply_hours | reads | Same | owner_reply_hours |
| C170 | S27 Owner dashboard / stats | T94 RPC set_my_listing_status | writes | Same | set_my_listing_status |
| C171 | S27 Owner dashboard / stats | T95 RPC set_owner_lead_status | writes | Same | set_owner_lead_status |
| C172 | S27 Owner dashboard / stats | T29 properties | reads | Same | properties |
| C173 | S27 Owner dashboard / stats | T31 property_photos | reads | Same | property_photos |
| C174 | S27 Owner dashboard / stats | T62 user_badges (view) | reads | Same | user_badges |
| C209 | S28 Host onboarding | T63 RPC start_role_registration | writes | New | add owner / PG role (only that role's questions) |
| C210 | S28 Host onboarding | T64 RPC get_registration_plan | reads | New | role questions not yet answered |
| C211 | S28 Host onboarding | T65 RPC submit_role_registration | writes | New | submit owner / PG role |
| C176 | S29 Host leads + visits | T92 RPC list_owner_leads | reads | Same | list_owner_leads |
| C177 | S29 Host leads + visits | T95 RPC set_owner_lead_status | writes | Same | set_owner_lead_status |
| C178 | S30 Seekers for my listings | T97 RPC host_live_seekers | reads | Same, note updated | server body must read tenant_brief (step 3) |
| C179 | S30 Seekers for my listings | T98 RPC seekers_for_my_listings | reads | Same, note updated | server body must read tenant_brief (step 3) |
| C180 | S30 Seekers for my listings | T15 tenant_brief (view) | reads | Changed (was T33 listing_requirements) | tenant_brief view (built live from tenant answers) |
| C181 | S30 Seekers for my listings | T60 member_profile (view) | reads | Changed (was T20 profiles) | seeker name, photo, badge |
| C183 | S31 Partner / PG post flow | T112 Storage listing-photos | writes | Same | listing-photos |
| C212 | S31 Partner / PG post flow | T63 RPC start_role_registration | writes | New | add PG / owner / broker role |
| C213 | S31 Partner / PG post flow | T64 RPC get_registration_plan | reads | New | only the missing questions |
| C214 | S31 Partner / PG post flow | T65 RPC submit_role_registration | writes | New | submit role |
| C215 | S31 Partner / PG post flow | T9 role_documents | writes | New | ownership / lease / licence documents |
| C184 | S32 Shared-room post | T99 RPC prefill_shared_room_listing | reads | Same | prefill_shared_room_listing |
| C185 | S32 Shared-room post | T100 RPC shared_room_publish_check | reads | Same | shared_room_publish_check |
| C186 | S32 Shared-room post | T52 shared_home_details | reads/writes | Same, note updated | occupancy_type only; housemates go to T13 |
| C187 | S32 Shared-room post | T53 shared_home_join_requests | reads/writes | Same | shared_home_join_requests |
| C188 | S32 Shared-room post | T13 shared_home_housemates | reads/writes | Changed (direction) | linked members; filled from prefill_shared_room_listing |
| C216 | S32 Shared-room post | T60 member_profile (view) | reads | New | housemate cards |
| C190 | S33 Broker registration + listings | T8 role_broker | reads/writes | Same | role_broker |
| C191 | S33 Broker registration + listings | T90 RPC list_my_listings | reads | Same | list_my_listings |
| C192 | S33 Broker registration + listings | T92 RPC list_owner_leads | reads | Same | list_owner_leads |
| C193 | S33 Broker registration + listings | T9 role_documents | writes | Same | role_documents (proof) |
| C217 | S33 Broker registration + listings | T63 RPC start_role_registration | writes | New | add broker role |
| C218 | S33 Broker registration + listings | T65 RPC submit_role_registration | writes | New | submit broker role |
| C208 | S34 Notifications | T54 notification_preferences | reads/writes | New | notification settings |

## Removed connections

| ID | Was | Why |
|---|---|---|
| C4 | S1 Login → T21 users (reads/writes) | routing now from get_my_account.roles |
| C5 | S1 Login → T20 profiles (reads) | covered by get_my_account |
| C6 | S1 Login → T22 private_contacts (reads) | covered by get_my_account |
| C7 | S1 Login → T23 consent_records (reads/writes) | missing consents come from get_my_account; consents written in sign-up (C16) |
| C8 | S1 Login → T24 tenant_preferences (reads) | covered by get_my_account |
| C9 | S1 Login → T25 host_profiles (reads) | covered by get_my_account |
| C27 | S3 Sign-up wizard → T20 profiles (reads/writes) | old profiles row; member_profile is the read model |
| C28 | S3 Sign-up wizard → T27 profile_details (writes) | old profile_details copy |
| C30 | S4 Office during sign-up → T28 office_locations (reads/writes) | old office copy; account_offices only |
| C31 | S4 Office during sign-up → T113 Device store (office, priorities, personalize) (reads/writes) | office lives in account_offices only |
| C34 | S5 Personalize (optional) → T24 tenant_preferences (writes) | city is account_identity.current_city (C198) |
| C36 | S6 Verify identity / KYC → T50 identity_verifications (reads) | KYC status read from identity_checks (C37) |
| C41 | S6 Verify identity / KYC → T103 RPC apply_profile_verification (writes) | wrong screen (it was S3) and the RPC is not in migrations |
| C82 | S11 Commute from office → T28 office_locations (reads) | old office copy |
| C83 | S11 Commute from office → T113 Device store (office, priorities, personalize) (reads) | office lives in account_offices only |
| C87 | S13 Priorities → T42 priority_preferences (reads/writes) | old priorities copy (also held budget/areas/lifestyle copies) |
| C88 | S13 Priorities → T41 priority_rank (reads/writes) | old priorities copy |
| C89 | S13 Priorities → T113 Device store (office, priorities, personalize) (reads/writes) | priorities live in match_preferences only |
| C95 | S14 Roommate finder → T5 role_tenant_lifestyle (reads) | lifestyle already inside roommate_card |
| C96 | S14 Roommate finder → T20 profiles (reads) | names/photos already inside roommate_card |
| C127 | S20 My profile → T20 profiles (reads) | member_profile + get_my_account |
| C128 | S20 My profile → T21 users (reads) | get_my_account.roles |
| C129 | S20 My profile → T24 tenant_preferences (reads) | tenant answers come from member_profile |
| C130 | S20 My profile → T25 host_profiles (reads) | member_profile |
| C131 | S20 My profile → T22 private_contacts (reads) | get_my_account.contacts |
| C134 | S20 My profile → T1 account_identity (reads) | get_my_account.identity |
| C136 | S20 My profile → T28 office_locations (reads) | old office copy |
| C137 | S20 My profile → T12 identity_checks (reads) | get_my_account.kyc_status |
| C138 | S20 My profile → T50 identity_verifications (reads) | get_my_account.kyc_status |
| C149 | S22 Edit profile → T20 profiles (reads/writes) | edit account_identity directly (C150) |
| C155 | S25 Settings / delete account → T54 notification_preferences (reads/writes) | wrong screen: notification settings are on S34 Notifications (C208) |
| C175 | S28 Host onboarding → T96 RPC apply_host_onboarding (writes) | owner/PG role added through the registration RPCs (C209–C211) |
| C182 | S31 Partner / PG post flow → T51 property_partner_applications (writes) | partner/PG role added through the registration RPCs (C212–C215) |
| C189 | S33 Broker registration + listings → T26 broker_profiles (reads/writes) | broker answers live in role_broker (C190) |

## Writes that exist today but the old legend did not draw

Remove these in step 2.

| Screen | Source | Where |
|---|---|---|
| S3 Sign-up wizard | T43 roommate_profiles | `LiveAccountSync.roommateBrief (profile_create_screen.dart:3010)` |
| S3 Sign-up wizard | T24 tenant_preferences | `saveTenantProfile in supabase_account_gateway.dart` |
| S3 Sign-up wizard | T20 profiles | `saveTenantProfile / saveProfilePhoto` |
| S3 Sign-up wizard | T103 apply_profile_verification | `profile_create_store.dart:369` |
| S14 Roommate finder | T43 roommate_profiles, T44 roommate_lifestyle | `roommate_profile_gateway.dart` |

## Server functions that still read old tables (step 3)

Found in the database built from the migrations. Two of them (`seekers_for_my_listings`, `list_roommate_seekers`) differ on the live database; check those there.

| Function | Old tables it reads | Point it at |
|---|---|---|
| `_roommate_compatibility_detail` | roommate_profiles | role_tenant_lifestyle |
| `apply_host_onboarding` | host_onboarding, host_profiles, host_roles, host_authorizations | retire; use start/submit_role_registration |
| `create_interest` | listing_requirements | role_tenant |
| `delete_my_verification` | identity_verifications | identity_checks |
| `delete_own_account` | listing_requirements | (cascade already covers central tables) |
| `ensure_own_account` | profiles, private_contacts, tenant_preferences | account_identity, account_contacts |
| `get_contact_visibility` | private_contacts | account_contacts |
| `handle_new_auth_user` | profiles, private_contacts, tenant_preferences | account_identity, account_contacts |
| `host_live_seekers` | listing_requirements, profiles, roommate_profiles, tenant_preferences | tenant_brief |
| `list_property_interests` | profiles, tenant_preferences | member_profile, role_tenant |
| `list_roommate_seekers` | profiles, roommate_profiles | roommate_card |
| `profile_activity` | listing_requirements, profiles | role_tenant, member_profile |
| `profile_photo_for_viewer` | profiles | account_identity |
| `read_own_private_profile` | profiles | get_my_account |
| `record_kyc_consent` | identity_verifications | account_consents, identity_checks |
| `request_mock_verification` | profiles | identity_checks |
| `requirement_listing_match` | listing_requirements | role_tenant |
| `seekers_for_my_listings` | listing_requirements, profiles | tenant_brief |
| `staging_create_test_user` | profiles | account_identity |
| `viewer_is_verified` | identity_verifications, profiles | identity_checks |

Edge function `kyc-webhook` writes `identity_verifications`; make it write `identity_checks`.

## Connections as one-liners

Copy a line to say what to change.

- `C1 : S1 Login -> T110 supabase.auth (OTP, password, OAuth, session) (writes)`
  - signInWithOtp, signInWithPassword, signUp, signInWithOAuth
- `C2 : S1 Login -> T67 RPC staging_create_test_user (writes)`
  - demo login only, when DEMO_LOGIN=true
- `C3 : S1 Login -> T66 RPC ensure_own_account (writes)`
  - after sign-in; server body must create central rows (step 3) — Same, note updated
- `C194 : S1 Login -> T106 RPC get_my_account (reads)`
  - one call: identity, contacts, roles, consents, KYC, office; decides sign-up or home — New
- `C10 : S2 Contact OTP -> T110 supabase.auth (OTP, password, OAuth, session) (writes)`
  - verifyOTP and signInWithOtp resend
- `C11 : S3 Sign-up wizard -> T63 RPC start_role_registration (writes)`
  - start_role_registration
- `C12 : S3 Sign-up wizard -> T64 RPC get_registration_plan (reads)`
  - get_registration_plan
- `C13 : S3 Sign-up wizard -> T65 RPC submit_role_registration (writes)`
  - submit_role_registration
- `C14 : S3 Sign-up wizard -> T1 account_identity (reads/writes)`
  - persist / overlay draft
- `C15 : S3 Sign-up wizard -> T2 account_contacts (writes)`
  - mirror contacts
- `C16 : S3 Sign-up wizard -> T3 account_consents (writes)`
  - mirror consents
- `C17 : S3 Sign-up wizard -> T4 role_tenant (reads/writes)`
  - persist tenant role
- `C18 : S3 Sign-up wizard -> T5 role_tenant_lifestyle (reads/writes)`
  - persist lifestyle
- `C19 : S3 Sign-up wizard -> T6 role_owner (writes)`
  - owner questions in role_questions.dart
- `C20 : S3 Sign-up wizard -> T7 role_pg_owner (writes)`
  - PG owner questions in role_questions.dart
- `C21 : S3 Sign-up wizard -> T8 role_broker (writes)`
  - broker questions in role_questions.dart
- `C22 : S3 Sign-up wizard -> T9 role_documents (writes)`
  - role document uploads
- `C23 : S3 Sign-up wizard -> T11 match_preferences (writes)`
  - mirrorMatch during persist
- `C24 : S3 Sign-up wizard -> T60 member_profile (view) (reads)`
  - member_profile only (drop the profiles fallback) — Same, note updated
- `C25 : S3 Sign-up wizard -> T61 roommate_card (view) (reads)`
  - roommate_card overlay
- `C26 : S3 Sign-up wizard -> T12 identity_checks (reads)`
  - identity_checks is read-only from the app
- `C195 : S3 Sign-up wizard -> T10 account_offices (reads)`
  - office already saved (shown, not asked again) — New
- `C196 : S3 Sign-up wizard -> T111 Storage avatars (writes)`
  - profile photo upload — New
- `C197 : S3 Sign-up wizard -> T115 Edge function start-kyc (reads/writes)`
  - identity check during sign-up — New
- `C29 : S4 Office during sign-up -> T10 account_offices (reads/writes)`
  - load prefers account_offices; save mirrors here
- `C32 : S4 Office during sign-up -> T114 Google Maps / Places / Distance Matrix (reads)`
  - Google Places suggestions
- `C33 : S5 Personalize (optional) -> T113 Device store (office, priorities, personalize) (reads/writes)`
  - app settings only (language, theme); no profile data — Same, note updated
- `C35 : S5 Personalize (optional) -> T114 Google Maps / Places / Distance Matrix (reads)`
  - Google Places city suggestions
- `C198 : S5 Personalize (optional) -> T1 account_identity (reads/writes)`
  - city: same field as sign-up, pre-filled — New
- `C37 : S6 Verify identity / KYC -> T12 identity_checks (reads)`
  - identity_checks is read-only from the app
- `C38 : S6 Verify identity / KYC -> T115 Edge function start-kyc (reads/writes)`
  - start-kyc status, refresh, and start
- `C39 : S6 Verify identity / KYC -> T101 RPC record_kyc_consent (writes)`
  - record_kyc_consent
- `C40 : S6 Verify identity / KYC -> T102 RPC delete_my_verification (writes)`
  - delete_my_verification
- `C42 : S6 Verify identity / KYC -> T104 RPC request_mock_verification (writes)`
  - request_mock_verification, staging only
- `C43 : S7 Home swipe -> T68 RPC public_listings (reads)`
  - public_listings for guest published cards
- `C44 : S7 Home swipe -> T29 properties (reads)`
  - properties
- `C45 : S7 Home swipe -> T30 property_features (reads)`
  - property_features
- `C46 : S7 Home swipe -> T31 property_photos (reads)`
  - property_photos
- `C47 : S7 Home swipe -> T60 member_profile (view) (reads)`
  - host name, photo, verified badge — Changed (was T20 profiles)
- `C48 : S7 Home swipe -> T4 role_tenant (reads)`
  - ranking uses the tenant answers from sign-up — Changed (was T24 tenant_preferences)
- `C49 : S7 Home swipe -> T62 user_badges (view) (reads)`
  - user_badges view
- `C50 : S7 Home swipe -> T111 Storage avatars (reads)`
  - avatar public URLs
- `C51 : S7 Home swipe -> T112 Storage listing-photos (reads)`
  - listing photo public URLs
- `C52 : S7 Home swipe -> T1 account_identity (reads)`
  - current_city used as the same-city filter
- `C53 : S7 Home swipe -> T34 interests (reads)`
  - saved / liked ids
- `C54 : S7 Home swipe -> T69 RPC create_interest (writes)`
  - swipe interest
- `C55 : S7 Home swipe -> T70 RPC undo_last_interest (writes)`
  - undo last interest
- `C56 : S7 Home swipe -> T35 matches (reads)`
  - existing matches
- `C57 : S7 Home swipe -> T120 DemoCatalog homes (bundled sample listings) (reads)`
  - guest / demo mode only; never mixed into a signed-in live feed — Same, note updated
- `C199 : S7 Home swipe -> T11 match_preferences (reads)`
  - priority order for ranking — New
- `C58 : S8 Search + matches -> T29 properties (reads)`
  - same listing feed as Home
- `C59 : S8 Search + matches -> T72 RPC requirement_listing_match (reads)`
  - server body must read role_tenant (step 3) — Same, note updated
- `C60 : S8 Search + matches -> T4 role_tenant (reads)`
  - requirements = tenant answers (budget, areas, move-in) — Changed (was T33 listing_requirements)
- `C61 : S8 Search + matches -> T10 account_offices (reads)`
  - saved office for commute score
- `C62 : S8 Search + matches -> T1 account_identity (reads)`
  - viewer city from account_identity.current_city
- `C63 : S8 Search + matches -> T4 role_tenant (reads)`
  - viewer city fallback: role_tenant.search_city
- `C64 : S9 Explore -> T29 properties (reads)`
  - same listing feed
- `C65 : S9 Explore -> T45 listing_views (reads)`
  - listing_views counts
- `C66 : S9 Explore -> T48 localities (reads)`
  - localities (0 rows in the live database)
- `C67 : S9 Explore -> T46 saved_searches (reads/writes)`
  - saved_searches
- `C68 : S9 Explore -> T47 recent_searches (reads/writes)`
  - recent_searches
- `C69 : S9 Explore -> T73 RPC record_listing_view (writes)`
  - record_listing_view
- `C70 : S9 Explore -> T74 RPC get_listing_view_counts (reads)`
  - get_listing_view_counts
- `C71 : S9 Explore -> T75 RPC saved_search_new_count (reads)`
  - saved_search_new_count
- `C72 : S9 Explore -> T76 RPC request_listing_photos (writes)`
  - request_listing_photos
- `C73 : S10 Listing detail -> T29 properties (reads)`
  - listing row
- `C74 : S10 Listing detail -> T31 property_photos (reads)`
  - property_photos
- `C75 : S10 Listing detail -> T77 RPC get_precise_address (reads)`
  - get_precise_address
- `C76 : S10 Listing detail -> T78 RPC owner_reply_hours (reads)`
  - owner_reply_hours
- `C77 : S10 Listing detail -> T73 RPC record_listing_view (writes)`
  - record_listing_view
- `C78 : S10 Listing detail -> T49 analytics_events (writes)`
  - analytics_events listing_view
- `C79 : S10 Listing detail -> T69 RPC create_interest (writes)`
  - interest from the detail page
- `C80 : S10 Listing detail -> T105 RPC grant_contact_consent / revoke_contact_consent (writes)`
  - grant or revoke contact consent
- `C200 : S10 Listing detail -> T60 member_profile (view) (reads)`
  - host card: name, photo, verified, response time — New
- `C81 : S11 Commute from office -> T10 account_offices (reads)`
  - OfficeRepository: account_offices first
- `C84 : S11 Commute from office -> T114 Google Maps / Places / Distance Matrix (reads)`
  - Distance Matrix minutes and Maps Static
- `C85 : S12 Nearby places -> T114 Google Maps / Places / Distance Matrix (reads)`
  - Google Places Nearby
- `C86 : S12 Nearby places -> T123 realisticNearbyPlaces (bundled estimates) (reads)`
  - only if the Places call fails
- `C90 : S13 Priorities -> T11 match_preferences (reads/writes)`
  - factor order + must-haves only; values come from T4/T5 — Changed (direction)
- `C91 : S13 Priorities -> T1 account_identity (reads)`
  - city seeded from account_identity.current_city
- `C92 : S13 Priorities -> T4 role_tenant (reads)`
  - city seeded from role_tenant.search_city
- `C201 : S13 Priorities -> T4 role_tenant (reads)`
  - budget, areas, move-in shown as filled; "Edit" opens S23 — New
- `C202 : S13 Priorities -> T5 role_tenant_lifestyle (reads)`
  - lifestyle shown as filled; "Edit" opens S23 — New
- `C93 : S14 Roommate finder -> T79 RPC list_roommate_seekers (reads)`
  - server body must read roommate_card (step 3) — Same, note updated
- `C94 : S14 Roommate finder -> T61 roommate_card (view) (reads)`
  - roommate_card
- `C97 : S14 Roommate finder -> T34 interests (reads)`
  - interests
- `C98 : S14 Roommate finder -> T69 RPC create_interest (writes)`
  - create_interest
- `C99 : S14 Roommate finder -> T71 RPC create_mutual_match (writes)`
  - create_mutual_match
- `C100 : S14 Roommate finder -> T121 finder_catalog (bundled sample roommates) (reads)`
  - guest / demo mode only — Same, note updated
- `C101 : S15 Roommate preview / detail / match -> T79 RPC list_roommate_seekers (reads)`
  - server body must read roommate_card (step 3) — Same, note updated
- `C102 : S15 Roommate preview / detail / match -> T80 RPC roommate_compatibility_breakdown (reads)`
  - server body must read role_tenant_lifestyle (step 3) — Same, note updated
- `C103 : S15 Roommate preview / detail / match -> T69 RPC create_interest (writes)`
  - create_interest
- `C104 : S15 Roommate preview / detail / match -> T71 RPC create_mutual_match (writes)`
  - create_mutual_match
- `C105 : S16 Likes -> T34 interests (reads)`
  - liked home ids; UUIDs only, samples excluded when signed in
- `C106 : S16 Likes -> T35 matches (reads)`
  - mutual matches
- `C107 : S16 Likes -> T79 RPC list_roommate_seekers (reads)`
  - liked roommates; skipped when the finder deck is sample
- `C108 : S16 Likes -> T36 conversations (reads)`
  - chat count
- `C109 : S17 Matches -> T35 matches (reads)`
  - matches table
- `C110 : S17 Matches -> T34 interests (reads)`
  - realtime on interests
- `C111 : S17 Matches -> T120 DemoCatalog homes (bundled sample listings) (reads)`
  - demo mode only — Same, note updated
- `C112 : S18 Chat inbox -> T36 conversations (reads)`
  - conversations, signed-in
- `C113 : S18 Chat inbox -> T37 conversation_members (reads)`
  - conversation_members
- `C114 : S18 Chat inbox -> T38 messages (reads)`
  - messages preview
- `C115 : S18 Chat inbox -> T35 matches (reads)`
  - matches linked to threads
- `C116 : S18 Chat inbox -> T60 member_profile (view) (reads)`
  - other person: name, photo, badge — Changed (was T20 profiles)
- `C117 : S18 Chat inbox -> T29 properties (reads)`
  - listing preview on a thread
- `C118 : S18 Chat inbox -> T122 demo_inbox (bundled sample chats) (reads)`
  - only when signed out, force-demo, or no Supabase
- `C119 : S19 Match chat + direct chat -> T81 RPC open_conversation (reads/writes)`
  - open_conversation
- `C120 : S19 Match chat + direct chat -> T82 RPC send_message (writes)`
  - send_message
- `C121 : S19 Match chat + direct chat -> T83 RPC get_or_create_direct_conversation (reads/writes)`
  - get_or_create_direct_conversation
- `C122 : S19 Match chat + direct chat -> T84 RPC mark_conversation_read (writes)`
  - mark_conversation_read
- `C123 : S19 Match chat + direct chat -> T85 RPC request_visit / propose_visit_time / respond_visit / get_visit_address (reads/writes)`
  - visit request / propose / respond / get_visit_address
- `C124 : S19 Match chat + direct chat -> T38 messages (reads/writes)`
  - messages
- `C125 : S19 Match chat + direct chat -> T39 visit_requests (reads/writes)`
  - visit_requests
- `C126 : S19 Match chat + direct chat -> T36 conversations (reads)`
  - conversations
- `C203 : S19 Match chat + direct chat -> T60 member_profile (view) (reads)`
  - chat header: name, photo, badge — New
- `C132 : S20 My profile -> T60 member_profile (view) (reads)`
  - member_profile
- `C133 : S20 My profile -> T86 RPC profile_activity (reads)`
  - profile_activity
- `C135 : S20 My profile -> T10 account_offices (reads)`
  - account_offices first
- `C139 : S20 My profile -> T35 matches (reads)`
  - matches activity
- `C140 : S20 My profile -> T29 properties (reads)`
  - own / related properties
- `C141 : S20 My profile -> T39 visit_requests (reads)`
  - visit_requests
- `C142 : S20 My profile -> T11 match_preferences (reads)`
  - priorities summary — Changed (was T42 priority_preferences)
- `C143 : S20 My profile -> T111 Storage avatars (reads)`
  - avatar
- `C204 : S20 My profile -> T106 RPC get_my_account (reads)`
  - own account: contacts, roles, KYC — New
- `C144 : S21 Profile hub -> T86 RPC profile_activity (reads)`
  - profile_activity
- `C145 : S21 Profile hub -> T60 member_profile (view) (reads)`
  - how others see you — Changed (was T20 profiles)
- `C146 : S21 Profile hub -> T10 account_offices (reads)`
  - account_offices
- `C147 : S21 Profile hub -> T12 identity_checks (reads)`
  - KYC status — Changed (was T50 identity_verifications)
- `C148 : S21 Profile hub -> T11 match_preferences (reads)`
  - priorities summary — Changed (was T42 priority_preferences)
- `C205 : S21 Profile hub -> T106 RPC get_my_account (reads)`
  - own account summary — New
- `C150 : S22 Edit profile -> T1 account_identity (reads/writes)`
  - name, public name, city, languages, show-age — Changed (direction)
- `C151 : S22 Edit profile -> T2 account_contacts (reads/writes)`
  - email (mobile changes go through OTP) — Changed (direction)
- `C152 : S22 Edit profile -> T111 Storage avatars (writes)`
  - avatar upload
- `C153 : S23 Tenant profile -> T4 role_tenant (reads/writes)`
  - same budget/areas/move-in fields as sign-up — Changed (was T24 tenant_preferences)
- `C206 : S23 Tenant profile -> T5 role_tenant_lifestyle (reads/writes)`
  - same lifestyle fields as sign-up — New
- `C154 : S24 Host profile -> T6 role_owner (reads/writes)`
  - owner answers from sign-up — Changed (was T25 host_profiles)
- `C207 : S24 Host profile -> T7 role_pg_owner (reads/writes)`
  - PG owner answers from sign-up — New
- `C156 : S25 Settings / delete account -> T55 device_tokens (reads/writes)`
  - device_tokens
- `C157 : S25 Settings / delete account -> T87 RPC delete_own_account (writes)`
  - delete_own_account
- `C158 : S25 Settings / delete account -> T110 supabase.auth (OTP, password, OAuth, session) (writes)`
  - signOut
- `C159 : S26 Listing editor / photos -> T29 properties (reads/writes)`
  - properties
- `C160 : S26 Listing editor / photos -> T30 property_features (reads/writes)`
  - property_features
- `C161 : S26 Listing editor / photos -> T31 property_photos (reads/writes)`
  - property_photos
- `C162 : S26 Listing editor / photos -> T32 property_private_details (reads/writes)`
  - property_private_details
- `C163 : S26 Listing editor / photos -> T112 Storage listing-photos (writes)`
  - listing-photos upload
- `C164 : S26 Listing editor / photos -> T88 RPC publish_listing (writes)`
  - publish_listing
- `C165 : S27 Owner dashboard / stats -> T90 RPC list_my_listings (reads)`
  - list_my_listings
- `C166 : S27 Owner dashboard / stats -> T91 RPC get_my_listing_stats (reads)`
  - get_my_listing_stats
- `C167 : S27 Owner dashboard / stats -> T92 RPC list_owner_leads (reads)`
  - list_owner_leads
- `C168 : S27 Owner dashboard / stats -> T93 RPC list_property_interests (reads)`
  - list_property_interests
- `C169 : S27 Owner dashboard / stats -> T78 RPC owner_reply_hours (reads)`
  - owner_reply_hours
- `C170 : S27 Owner dashboard / stats -> T94 RPC set_my_listing_status (writes)`
  - set_my_listing_status
- `C171 : S27 Owner dashboard / stats -> T95 RPC set_owner_lead_status (writes)`
  - set_owner_lead_status
- `C172 : S27 Owner dashboard / stats -> T29 properties (reads)`
  - properties
- `C173 : S27 Owner dashboard / stats -> T31 property_photos (reads)`
  - property_photos
- `C174 : S27 Owner dashboard / stats -> T62 user_badges (view) (reads)`
  - user_badges
- `C209 : S28 Host onboarding -> T63 RPC start_role_registration (writes)`
  - add owner / PG role (only that role's questions) — New
- `C210 : S28 Host onboarding -> T64 RPC get_registration_plan (reads)`
  - role questions not yet answered — New
- `C211 : S28 Host onboarding -> T65 RPC submit_role_registration (writes)`
  - submit owner / PG role — New
- `C176 : S29 Host leads + visits -> T92 RPC list_owner_leads (reads)`
  - list_owner_leads
- `C177 : S29 Host leads + visits -> T95 RPC set_owner_lead_status (writes)`
  - set_owner_lead_status
- `C178 : S30 Seekers for my listings -> T97 RPC host_live_seekers (reads)`
  - server body must read tenant_brief (step 3) — Same, note updated
- `C179 : S30 Seekers for my listings -> T98 RPC seekers_for_my_listings (reads)`
  - server body must read tenant_brief (step 3) — Same, note updated
- `C180 : S30 Seekers for my listings -> T15 tenant_brief (view) (reads)`
  - tenant_brief view (built live from tenant answers) — Changed (was T33 listing_requirements)
- `C181 : S30 Seekers for my listings -> T60 member_profile (view) (reads)`
  - seeker name, photo, badge — Changed (was T20 profiles)
- `C183 : S31 Partner / PG post flow -> T112 Storage listing-photos (writes)`
  - listing-photos
- `C212 : S31 Partner / PG post flow -> T63 RPC start_role_registration (writes)`
  - add PG / owner / broker role — New
- `C213 : S31 Partner / PG post flow -> T64 RPC get_registration_plan (reads)`
  - only the missing questions — New
- `C214 : S31 Partner / PG post flow -> T65 RPC submit_role_registration (writes)`
  - submit role — New
- `C215 : S31 Partner / PG post flow -> T9 role_documents (writes)`
  - ownership / lease / licence documents — New
- `C184 : S32 Shared-room post -> T99 RPC prefill_shared_room_listing (reads)`
  - prefill_shared_room_listing
- `C185 : S32 Shared-room post -> T100 RPC shared_room_publish_check (reads)`
  - shared_room_publish_check
- `C186 : S32 Shared-room post -> T52 shared_home_details (reads/writes)`
  - occupancy_type only; housemates go to T13 — Same, note updated
- `C187 : S32 Shared-room post -> T53 shared_home_join_requests (reads/writes)`
  - shared_home_join_requests
- `C188 : S32 Shared-room post -> T13 shared_home_housemates (reads/writes)`
  - linked members; filled from prefill_shared_room_listing — Changed (direction)
- `C216 : S32 Shared-room post -> T60 member_profile (view) (reads)`
  - housemate cards — New
- `C190 : S33 Broker registration + listings -> T8 role_broker (reads/writes)`
  - role_broker
- `C191 : S33 Broker registration + listings -> T90 RPC list_my_listings (reads)`
  - list_my_listings
- `C192 : S33 Broker registration + listings -> T92 RPC list_owner_leads (reads)`
  - list_owner_leads
- `C193 : S33 Broker registration + listings -> T9 role_documents (writes)`
  - role_documents (proof)
- `C217 : S33 Broker registration + listings -> T63 RPC start_role_registration (writes)`
  - add broker role — New
- `C218 : S33 Broker registration + listings -> T65 RPC submit_role_registration (writes)`
  - submit broker role — New
- `C208 : S34 Notifications -> T54 notification_preferences (reads/writes)`
  - notification settings — New

## Not connected (U#)

| ID | Object | Status |
|---|---|---|
| U1 | tenant_brief (view) | Now connected as T15 (C180) |
| U2 | analytics_funnel views | Keep: staff reports |
| U3 | account_roles | Keep: used only by server code |
| U4 | registration_steps | Keep: used only by server code |
| U5 | registration_fields | Keep: used only by server code |
| U6 | registration_documents | Keep: used only by server code |
| U7 | property_nearby | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U8 | property_listing_details | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U9 | match_priority | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U10 | match_office | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U11 | match_commute_setting | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U12 | match_signal | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U13 | match_decision | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U14 | match_visit | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U15 | match_share | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U16 | host_onboarding | Retire (step 3) with apply_host_onboarding |
| U17 | host_roles | Retire (step 3) with apply_host_onboarding |
| U18 | host_authorizations | Retire (step 3) with apply_host_onboarding |
| U19 | owner_leads | Keep: used only by server code |
| U20 | photo_requests | Keep: used only by server code |
| U21 | subscriptions | Disabled now (moved to archive): 20261203120000_disable_unused_tables.sql |
| U22 | audit_events | Keep: used only by server code |
| U23 | staging_flags | Keep: used only by server code |

## Corrections to the old legend

- **C41** was drawn from S6 Verify; the call is in the sign-up wizard (S3, `profile_create_store.dart`). The RPC is not in `supabase/migrations`.
- **C155** was drawn from S25 Settings; notification settings are on the Notifications screen (now S34, C208).
- **T43 roommate_profiles** and **T44 roommate_lifestyle** were listed but had no connection; S3 and S14 both use them today (table above).
- The **C153** note is right: the `zz_regen_sync` trigger (`20261128170058_central_registration_bridge.sql`) copies 15 old tables into the central ones. It is one-way and the old value wins, which is why step 3 must ship with step 2.
