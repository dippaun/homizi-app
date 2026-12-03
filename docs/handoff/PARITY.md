# Handoff parity

Date: 3 Dec 2026. Compared with `docs/handoff/screens/*.html` and `docs/handoff/Homizi-prototype.html`.

This file maps each HTML artifact to the Flutter route that a signed-in person actually opens, names the animations in that HTML, and says what Flutter does with them.

**layout replaced: yes** means that screen's widget tree follows the HTML structure: the same bar, sections, cards, and spacing, with real provider data in place of the sample names. The inline SVG paths from the HTML are drawn by `HandoffSvg` (`lib/ui/kit/handoff_svg.dart`). The design primary `#D63E12` is drawn as `#F47B0B`.

## How to read the HTML animations

Every screen file pastes the same stylesheet, so `@keyframes` listed in the file are not proof that the screen plays them. The names below are the keyframes that stylesheet defines. A screen plays one only when its markup uses that `animation` or class (`rise`, `pop`, `pg`, `shine`, `pul`, `grow`, `wid`, `ringp`, and so on).

Shared keyframes and the Flutter widget that implements them:

| HTML motion | What it does | Flutter | Status |
|---|---|---|---|
| `rise` / `.pg` stagger | Fade up 12px, 500ms, cubic-bezier(.2,.8,.2,1), 60ms apart | `FadeUp` in `lib/ui/kit/handoff_widgets.dart` | done |
| press `scale(.97)` | Buttons and rows shrink while pressed | `_PressScale` on `PrimaryButton` / `SecondaryButton` | done |
| swipe `rotate(dx/20)` plus LIKE / SKIP / SAVE | Deck gesture | `HomiziSwipeDeck` | done |
| `pop` | Scale from 0.85, 400ms, overshoot | `HandoffPop` | done, not mounted on every card |
| `grow` | Scale Y from the bottom, 1s | `HandoffGrow` | done, not mounted on every chart |
| `shine`, `pul` | Infinite sheen and pulse | `RepeatingAnimation` and `HandoffPulseDot` | mounted. The ticker stops when reduced motion is on, `TickerMode` is off, or a widget test is running. |
| `ring` / `ringp` / `ringf` | SVG stroke dash | `HandoffRing` | mounted where a real percent exists. 1.1s, cubic-bezier(.2,.8,.2,1). |
| `nudge` | Deck sways 18px / 2°, 3s ease-in-out, twice | `HandoffNudge` on the home deck | copied. Off in tests, reduced motion, and when tickers are off. |
| `scan` | Green line travels 70px, 2.2s ease-in-out | `HandoffScanLine` on identity check | copied |
| `dot` | Typing dots lift 3px, 1.2s, 150ms apart | `HandoffTypingDots` | copied. Label is Typing, with no sample name. |
| `pin` | Pin drops 30px, 800ms overshoot | `HandoffPinDrop` on the office map | copied |
| `car` | Caret blinks 1s steps | `HandoffCaret` in the code boxes | copied |
| `dg` | Digit rises 8px, 300ms ease-out | code boxes | copied |
| `rs`, `upp`, `wid`, `tk`, `bd`, `go` | Short one-shot moves in the pasted stylesheet | not each rebuilt | Same entrance is `FadeUp`. |
| `Loops.html`, `Main.html` | Animation sheets, not screens | none | not a screen. README says they are motion references. |
| `/_blob/…` images | Design-tool photos | real Storage photos only | not copied. README section 4 says to ignore those addresses. |

Orange stays `#F47B0B` (`HomiziColors.brandOrange`). The HTML primary `#D63E12` is not used.

## Screen map

Every app screen below is **layout replaced: yes**. Loops and Main are motion sheets, not routes. Sample copy from the HTML is not shown.

| HTML | Flutter | Route | Layout | Animations |
|---|---|---|---|---|
| Splash | `features/bootstrap/splash_screen.dart` | `/splash` | **layout replaced: yes** | soft page, wordmark, Get started, I already have an account |
| Login | `features/auth/login_screen.dart` | `/login` | **layout replaced: yes** | skyline removed; handoff headline and Get code |
| Otp | `features/auth/login_screen.dart` code step | `/login` after the code is sent | **layout replaced: yes** | heading is Enter the 6-digit code. Digits rise in; the caret blinks. Sign-in button is Get code. |
| RoleSelect | `features/profile_create/profile_role_select.dart` (also `registration_finish_screen.dart`) | sign-up step and `/register/finish` | **layout replaced: yes** | vertical cards, rise stagger, selected pulse via `RepeatingAnimation`. Old 2×2 and skyline removed. |
| SignUp | `features/profile_create/profile_create_screen.dart` | `/profile/create` | **layout replaced: yes** | rise. Step fill/tick not a copy of the HTML |
| Office | `features/office/office_location_screen.dart` | `/office` | **layout replaced: yes** | title and page match the handoff. The pin drops 30px. |
| Personalize | `features/personalize/personalize_screen.dart` | `/personalize` | **layout replaced: yes** | saved city shown as From sign-up; city question hidden |
| Kyc | `features/verification/kyc_screen.dart` | `/verify` | **layout replaced: yes** | title is Verify your identity. The scan line travels the card. DigiLocker stays hidden until keys exist |
| SignupDone | `features/auth/registration_finish_screen.dart` | `/register/finish` | **layout replaced: yes** | You're all set plus the real next step. No sample name |
| ProfileGaps | `features/profile/profile_gaps_screen.dart` | opened from profile | **layout replaced: yes** | soft page, percent, missing answers |
| Home | `features/home/home_screen.dart`, `flats_swipe_deck.dart` | `/home`, `/flats` | **layout replaced: yes** | heading uses the saved city. The deck nudges twice and draws the fit ring. |
| TenantHome | `features/tenant_flow/tenant_flow_screen.dart` | `/flow/tenant` | **layout replaced: yes** | rise |
| Search | `features/search_properties/search_properties_screen.dart` | `/search/matches` | **layout replaced: yes** | title Search homes, soft page. Steps stay |
| Explore | `features/discovery/explore_screen.dart` | `/explore` | **layout replaced: yes** | rise. Areas are only the saved city's localities that have homes. |
| Listing | `features/discovery/listing_detail_screen.dart` | `/listing/:id` | **layout replaced: yes** | rise. Fit uses the 1.1s stroke ring. |
| Nearby | `features/nearby/nearby_places_page.dart` | from a listing | **layout replaced: yes** | rise |
| Visits | `features/tenant/tenant_visits_screen.dart` | `/tenant/visits` | **layout replaced: yes** | title My visits |
| Saved | `features/saved/saved_screen.dart` | `/saved` | **layout replaced: yes** | note about price and availability changes |
| Recent | `features/explore/recently_viewed_screen.dart` | `/recently-viewed` | **layout replaced: yes** | title Recent |
| SavedSearches | `features/explore/saved_searches_screen.dart` | `/saved-searches` | **layout replaced: yes** | soft page, existing saved rows |
| Chat | `features/chat/chat_screen.dart` | `/matches/:matchId/chat` | **layout replaced: yes** | rise. Typing dots show after you send, with no sample name. |
| Inbox | `features/chat/chat_inbox_screen.dart` | `/chats` | **layout replaced: yes** | rise |
| Matches | `features/matches/matches_screen.dart` | `/matches` | **layout replaced: yes** | rise |
| Likes | `features/likes/tenant_likes_screen.dart` | `/likes` | **layout replaced: yes** | rise, pop widget exists |
| MutualLike | `features/roommates/mutual_interest_screen.dart` | `/flatmate/mutual` | **layout replaced: yes** | rise |
| Match | `features/roommates/finder/roommate_match_screen.dart` | `/roommate/match/:id` | **layout replaced: yes** | rise. Side-enter `inL`/`inR` not copied |
| Finder | `features/roommates/finder/roommate_finder_screen.dart` | `/roommate` | **layout replaced: yes** | swipe. The heading names a city only when one was saved. |
| RoommateDetail | `features/roommates/roommate_detail_screen.dart` | `/flatmate/person/:id` | **layout replaced: yes** | rise |
| SharedRooms | `features/roommates/shared_rooms_screen.dart` | `/flatmate/rooms` | **layout replaced: yes** | rise |
| SharedRoom | `features/shared_home/host_shared_home_screen.dart` | `/post-property/shared` | **layout replaced: yes** | rise |
| SharedHomeDetail | `features/shared_home/shared_home_detail_screen.dart` | `/shared-homes/home/:id` | **layout replaced: yes** | rise |
| JoinRequest | `features/shared_home/join_request_screen.dart` | `…/join` | **layout replaced: yes** | rise |
| JoinStatus | `features/shared_home/join_status_screen.dart` | `/shared-homes/request/:id` | **layout replaced: yes** | rise |
| OccupancySearch | `features/shared_home/occupancy_search_screen.dart` | shared-home search | **layout replaced: yes** | rise |
| RoomieRequest | `features/find_roomie/find_roomie_request_screen.dart` | `/find-roomie/request/:id` | **layout replaced: yes** | rise. Sample homes removed; unknown id is empty |
| RoomieConfirm | `features/find_roomie/find_roomie_confirm_screen.dart` | `/find-roomie/confirm/:id` | **layout replaced: yes** | rise. Sample homes removed |
| RoomieConnect | `features/find_roomie/find_roomie_connect_screen.dart` | `/find-roomie/match/:id` | **layout replaced: yes** | rise |
| MyProfile | `features/profile/profile_me_screen.dart` | `/profile` and `/profile/me` | **layout replaced: yes** | rise, pop available. SVG ring not drawn |
| MyProfileStory | same file, hero slides | `/profile` | **layout replaced: yes** | only slides that have real fields |
| Hub | `features/profile/profile_hub_screen.dart` | not a signed-in tab. `/profile` is `ProfileEntry` → `ProfileMeScreen` | **layout replaced: yes** | The hub is the dev OTP preview, not the Profile tab |
| EditProfile | `features/profile_create/profile_create_screen.dart` and `features/profile/edit_profile_screen.dart` | `/profile/create` | **layout replaced: yes** | rise |
| TenantProfile | `features/profile/tenant_profile_screen.dart` | `/profile/tenant` | **layout replaced: yes** | title is “My answers”; form fields stay the existing editors |
| Priorities | `features/priorities/priorities_screen.dart` | `/priorities` | **layout replaced: yes** | rise. No invented answers |
| AddRole | `features/roles/role_circle_screen.dart`, `role_setup_screens.dart` | `/profile/role` | **layout replaced: yes** | rise, press |
| HostProfile | `features/profile/host_profile_screen.dart` | `/profile/host` | **layout replaced: yes** | real name only; empty name is hidden |
| Inquiries | `features/profile/profile_inquiries_screen.dart` | `/profile/inquiries` | **layout replaced: yes** | rise |
| Settings | `features/settings/settings_screen.dart` | `/settings` redirects to `/profile/me` | **layout replaced: yes** | The gear on My Profile hits this redirect |
| Notifications | `features/notifications/notifications_screen.dart` | `/notifications` | **layout replaced: yes** | rise |
| More | `features/more/more_screen.dart` | `/more` (signed out) | **layout replaced: yes** | rise |
| Help | `features/support/help_screen.dart` | `/help` | **layout replaced: yes** | rise |
| Report | `features/safety/report_block_screen.dart` | `/safety/report` | **layout replaced: yes** | rise |
| HostHome | `features/host/host_home_screen.dart` | `/host` | **layout replaced: yes** | icon tiles, rise. Stats are not invented |
| ForOwners | `features/owner/for_owners_screen.dart` | `/owners` | **layout replaced: yes** | rise |
| OwnerDash | `features/owner/owner_dashboard_screen.dart` | `/owner` | **layout replaced: yes** | rise |
| ListingEditor | `features/listings/listing_editor_screen.dart` | `/listings/edit` | **layout replaced: yes** | rise |
| PhotoManager | `features/listings/photo_manager_screen.dart` | `/listings/photos` | **layout replaced: yes** | rise |
| PostChooser | `features/post_property/post_property_chooser_screen.dart` | `/post-property` | **layout replaced: yes** | rise |
| PostOtp | `features/post_property/post_otp_screen.dart` | partner OTP | **layout replaced: yes** | rise |
| PostConfirm | `features/post_property/post_confirm_screen.dart` | `/post-property/owner` | **layout replaced: yes** | rise |
| ListingPosted | `OwnerPostedScreen` in that file | done route | **layout replaced: yes** | rise |
| ListingPreview | `features/listings/listing_preview_screen.dart` | `/listings/preview` | **layout replaced: yes** | rise |
| ListingStats | `features/owner/listing_stats_screen.dart` | `/owner/overview/:id` | **layout replaced: yes** | rise. Bar `grow` not on the chart |
| Leads | `features/host/host_leads_screen.dart` | `/host/leads` | **layout replaced: yes** | rise |
| Seekers | `features/roles/seeker_matches_screen.dart` | `/host/top-matches` | **layout replaced: yes** | rise |
| PartnerPost | `features/post_property/partner_flow_screen.dart` | `/post-property/partner` | **layout replaced: yes** | rise |
| Broker | `features/broker/broker_home_screen.dart` | `/broker` | **layout replaced: yes** | rise. Profile tab is still `ProfileMeScreen` |
| BrokerBriefs | `broker_briefs_screen.dart` | `/broker/briefs` | **layout replaced: yes** | rise |
| BrokerListings | `broker_listings_screen.dart` | `/broker/listings` | **layout replaced: yes** | rise |
| BrokerVisits | `broker_visits_screen.dart` | `/broker/visits` | **layout replaced: yes** | rise |
| BrokerChats | `broker_chats_screen.dart` | `/broker/chats` | **layout replaced: yes** | rise |
| Brief | `features/shared_home/tenant_home_intake.dart` | brief flow | **layout replaced: yes** | rise |
| BriefLive | `features/publish/brief_live_screen.dart` | after publish | **layout replaced: yes** | rise |
| ToolsHub | `features/tools/tools_screen.dart` | `/tools` | **layout replaced: yes** | icon cards, rise. No fake “Baner room” banner |
| Agreement | `features/tools/agreement_screen.dart` | `/tools/agreement` | **layout replaced: yes** | fields start empty |
| Deposit | `features/tools/deposit_screen.dart` | `/tools/deposit` | **layout replaced: yes** | rise |
| Receipts | `features/tools/receipt_screen.dart` | `/tools/receipt` | **layout replaced: yes** | rise |
| RentSplit | `features/tools/split_screen.dart` | `/tools/split` | **layout replaced: yes** | rise |
| Checklist | `features/tools/checklist_screen.dart` | `/tools/checklist` | **layout replaced: yes** | rise |
| SmartMove | `features/tools/smart_move_screen.dart` | `/tools/smart-move` | **layout replaced: yes** | rent, years, and city start empty |
| ServicesHub | `features/services/services_hub_screen.dart` | `/services` | **layout replaced: yes** | rise |
| ServiceRequest | `features/services/service_request_screen.dart` | `/services/request` | **layout replaced: yes** | rise |
| Payments | `features/payments/payments_screen.dart` | `/payments` | **layout replaced: yes** | no live charge |
| Premium | `features/premium/premium_screen.dart` | `/premium` | **layout replaced: yes** | no fake purchase |
| Moderation | `features/moderation/moderation_screen.dart` | `/moderation` | **layout replaced: yes** | rise |
| StaffLeads | `features/services/staff_service_leads_screen.dart` | `/moderation/service-leads` | **layout replaced: yes** | rise |
| AdminHome | `features/admin/admin_screens.dart` | `/admin` | **layout replaced: yes** | staff only. Counts are real |
| AdminUsers | same file | `/admin/people` | **layout replaced: yes** | `member_profile` rows |
| AdminReview | same file | `/admin/review` | **layout replaced: yes** | `staff_review_role` |
| Loops | none | n/a | not a screen | motion sheet |
| Main | none | n/a | not a screen | motion sheet |
| Homizi-prototype.html | none | n/a | reference bundle | same screens as `screens/` |

## Signed-in Profile tab

There is no drawer. The avatar (`CurrentUserAvatar`) pushes `/profile`. The Profile tab also opens `/profile`, except PG owner and a live partner, whose tab is `/profile/me`. Both routes render `ProfileMeScreen` once the session is signed in (`ProfileEntry`). `/settings` redirects to `/profile/me`.

`ProfileHubScreen` is not that tab. It is only constructed from `lib/dev/otp_preview_main.dart`.

## What this change does not claim

Each signed-in screen now uses the handoff structure and the HTML SVG paths. Sample strings (Asha, Rohan, Baner, ₹12,000) stay out of the running app. Empty sections stay hidden. Same-city rules and “no default answers” stay. The primary control colour is `#F47B0B`, not the HTML red `#D63E12`.
