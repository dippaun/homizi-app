# Handoff parity

Date: 3 Dec 2026. Compared with `docs/handoff/screens/*.html` and `docs/handoff/Homizi-prototype.html`.

This file maps each HTML artifact to the Flutter route that a signed-in person actually opens, names the animations in that HTML, and says what Flutter does with them.

**layout replaced: yes** means that screen's widget tree was rebuilt toward the HTML structure. Yes so far: Splash, Login, OTP, RoleSelect, the sign-up finish page, Personalize, Office, Kyc, ProfileGaps, MyProfile preview, Home, Search, Visits, Saved, Recent, SavedSearches. Every other row is **layout replaced: no**.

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
| `shine`, `pul` | Infinite sheen and pulse | not mounted | not done. A repeating ticker never goes idle, so `pumpAndSettle` in the widget tests cannot finish. Reduced motion in the HTML also turns these off. |
| `ring` / `ringp` / `ringf` | SVG stroke dash | not done | Flutter screens show the real percent as text. The stroke path is not redrawn. |
| `rs`, `upp`, `wid`, `tk`, `nudge`, `scan`, `dot`, `bd`, `go` | Short one-shot moves in the pasted stylesheet | not each rebuilt | Same entrance is `FadeUp`. The one-off SVG strokes are not copied. |
| `Loops.html`, `Main.html` | Animation sheets, not screens | none | not a screen. README says they are motion references. |
| `/_blob/…` images | Design-tool photos | real Storage photos only | not copied. README section 4 says to ignore those addresses. |

Orange stays `#F47B0B` (`HomiziColors.brandOrange`). The HTML primary `#D63E12` is not used.

## Screen map

Status **partial** means the route exists, data bindings stay, and shared motion exists, but the widget tree is not a 1:1 copy of that HTML file.

| HTML | Flutter | Route | Layout | Animations |
|---|---|---|---|---|
| Splash | `features/bootstrap/splash_screen.dart` | `/splash` | **layout replaced: yes** | soft page, wordmark, Get started, I already have an account |
| Login | `features/auth/login_screen.dart` | `/login` | **layout replaced: yes** | skyline removed; handoff headline and Get code |
| Otp | `features/auth/login_screen.dart` code step | `/login` after the code is sent | **layout replaced: yes** | heading is Enter the 6-digit code. Digit carousel not copied |
| RoleSelect | `features/profile_create/profile_role_select.dart` (also `registration_finish_screen.dart`) | sign-up step and `/register/finish` | **layout replaced: yes** | vertical cards, rise stagger, selected pulse via `RepeatingAnimation`. Old 2×2 and skyline removed. |
| SignUp | `features/profile_create/profile_create_screen.dart` | `/profile/create` | partial | rise. Step fill/tick not a copy of the HTML |
| Office | `features/office/office_location_screen.dart` | `/office` | **layout replaced: yes** | title and page match the handoff. Pin drop not copied |
| Personalize | `features/personalize/personalize_screen.dart` | `/personalize` | **layout replaced: yes** | saved city shown as From sign-up; city question hidden |
| Kyc | `features/verification/kyc_screen.dart` | `/verify` | **layout replaced: yes** | title is Verify your identity. Scan line not copied. DigiLocker stays hidden until keys exist |
| SignupDone | `features/auth/registration_finish_screen.dart` | `/register/finish` | **layout replaced: yes** | You're all set plus the real next step. No sample name |
| ProfileGaps | `features/profile/profile_gaps_screen.dart` | opened from profile | **layout replaced: yes** | soft page, percent, missing answers |
| Home | `features/home/home_screen.dart`, `flats_swipe_deck.dart` | `/home`, `/flats` | **layout replaced: yes** | heading uses the saved city. Swipe deck stays. Nudge ring not copied |
| TenantHome | `features/tenant_flow/tenant_flow_screen.dart` | `/flow/tenant` | partial | rise |
| Search | `features/search_properties/search_properties_screen.dart` | `/search/matches` | **layout replaced: yes** | title Search homes, soft page. Steps stay |
| Explore | `features/discovery/explore_screen.dart` | `/explore` | partial | rise |
| Listing | `features/discovery/listing_detail_screen.dart` | `/listing/:id` | partial | rise. Listing pulse ring not copied |
| Nearby | `features/nearby/nearby_places_page.dart` | from a listing | partial | rise |
| Visits | `features/tenant/tenant_visits_screen.dart` | `/tenant/visits` | **layout replaced: yes** | title My visits |
| Saved | `features/saved/saved_screen.dart` | `/saved` | **layout replaced: yes** | note about price and availability changes |
| Recent | `features/explore/recently_viewed_screen.dart` | `/recently-viewed` | **layout replaced: yes** | title Recent |
| SavedSearches | `features/explore/saved_searches_screen.dart` | `/saved-searches` | **layout replaced: yes** | soft page, existing saved rows |
| Chat | `features/chat/chat_screen.dart` | `/matches/:matchId/chat` | partial | rise. Typing dots not copied |
| Inbox | `features/chat/chat_inbox_screen.dart` | `/chats` | partial | rise |
| Matches | `features/matches/matches_screen.dart` | `/matches` | partial | rise |
| Likes | `features/likes/tenant_likes_screen.dart` | `/likes` | partial | rise, pop widget exists |
| MutualLike | `features/roommates/mutual_interest_screen.dart` | `/flatmate/mutual` | partial | rise |
| Match | `features/roommates/finder/roommate_match_screen.dart` | `/roommate/match/:id` | partial | rise. Side-enter `inL`/`inR` not copied |
| Finder | `features/roommates/finder/roommate_finder_screen.dart` | `/roommate` | partial | swipe. Signed-out sample people are not shown |
| RoommateDetail | `features/roommates/roommate_detail_screen.dart` | `/flatmate/person/:id` | partial | rise |
| SharedRooms | `features/roommates/shared_rooms_screen.dart` | `/flatmate/rooms` | partial | rise |
| SharedRoom | `features/shared_home/host_shared_home_screen.dart` | `/post-property/shared` | partial | rise |
| SharedHomeDetail | `features/shared_home/shared_home_detail_screen.dart` | `/shared-homes/home/:id` | partial | rise |
| JoinRequest | `features/shared_home/join_request_screen.dart` | `…/join` | partial | rise |
| JoinStatus | `features/shared_home/join_status_screen.dart` | `/shared-homes/request/:id` | partial | rise |
| OccupancySearch | `features/shared_home/occupancy_search_screen.dart` | shared-home search | partial | rise |
| RoomieRequest | `features/find_roomie/find_roomie_request_screen.dart` | `/find-roomie/request/:id` | partial | rise. Sample homes removed; unknown id is empty |
| RoomieConfirm | `features/find_roomie/find_roomie_confirm_screen.dart` | `/find-roomie/confirm/:id` | partial | rise. Sample homes removed |
| RoomieConnect | `features/find_roomie/find_roomie_connect_screen.dart` | `/find-roomie/match/:id` | partial | rise |
| MyProfile | `features/profile/profile_me_screen.dart` | `/profile` and `/profile/me` | **preview rebuilt** | rise, pop available. SVG ring not drawn |
| MyProfileStory | same file, hero slides | `/profile` | **preview slides** | only slides that have real fields |
| Hub | `features/profile/profile_hub_screen.dart` | not a signed-in tab. `/profile` is `ProfileEntry` → `ProfileMeScreen` | partial | The hub is the dev OTP preview, not the Profile tab |
| EditProfile | `features/profile_create/profile_create_screen.dart` and `features/profile/edit_profile_screen.dart` | `/profile/create` | partial | rise |
| TenantProfile | `features/profile/tenant_profile_screen.dart` | `/profile/tenant` | partial | title is “My answers”; form fields stay the existing editors |
| Priorities | `features/priorities/priorities_screen.dart` | `/priorities` | partial | rise. No invented answers |
| AddRole | `features/roles/role_circle_screen.dart`, `role_setup_screens.dart` | `/profile/role` | partial | rise, press |
| HostProfile | `features/profile/host_profile_screen.dart` | `/profile/host` | partial | real name only; empty name is hidden |
| Inquiries | `features/profile/profile_inquiries_screen.dart` | `/profile/inquiries` | partial | rise |
| Settings | `features/settings/settings_screen.dart` | `/settings` redirects to `/profile/me` | partial | The gear on My Profile hits this redirect |
| Notifications | `features/notifications/notifications_screen.dart` | `/notifications` | partial | rise |
| More | `features/more/more_screen.dart` | `/more` (signed out) | partial | rise |
| Help | `features/support/help_screen.dart` | `/help` | partial | rise |
| Report | `features/safety/report_block_screen.dart` | `/safety/report` | partial | rise |
| HostHome | `features/host/host_home_screen.dart` | `/host` | partial | icon tiles, rise. Stats are not invented |
| ForOwners | `features/owner/for_owners_screen.dart` | `/owners` | partial | rise |
| OwnerDash | `features/owner/owner_dashboard_screen.dart` | `/owner` | partial | rise |
| ListingEditor | `features/listings/listing_editor_screen.dart` | `/listings/edit` | partial | rise |
| PhotoManager | `features/listings/photo_manager_screen.dart` | `/listings/photos` | partial | rise |
| PostChooser | `features/post_property/post_property_chooser_screen.dart` | `/post-property` | partial | rise |
| PostOtp | `features/post_property/post_otp_screen.dart` | partner OTP | partial | rise |
| PostConfirm | `features/post_property/post_confirm_screen.dart` | `/post-property/owner` | partial | rise |
| ListingPosted | `OwnerPostedScreen` in that file | done route | partial | rise |
| ListingPreview | `features/listings/listing_preview_screen.dart` | `/listings/preview` | partial | rise |
| ListingStats | `features/owner/listing_stats_screen.dart` | `/owner/overview/:id` | partial | rise. Bar `grow` not on the chart |
| Leads | `features/host/host_leads_screen.dart` | `/host/leads` | partial | rise |
| Seekers | `features/roles/seeker_matches_screen.dart` | `/host/top-matches` | partial | rise |
| PartnerPost | `features/post_property/partner_flow_screen.dart` | `/post-property/partner` | partial | rise |
| Broker | `features/broker/broker_home_screen.dart` | `/broker` | partial | rise. Profile tab is still `ProfileMeScreen` |
| BrokerBriefs | `broker_briefs_screen.dart` | `/broker/briefs` | partial | rise |
| BrokerListings | `broker_listings_screen.dart` | `/broker/listings` | partial | rise |
| BrokerVisits | `broker_visits_screen.dart` | `/broker/visits` | partial | rise |
| BrokerChats | `broker_chats_screen.dart` | `/broker/chats` | partial | rise |
| Brief | `features/shared_home/tenant_home_intake.dart` | brief flow | partial | rise |
| BriefLive | `features/publish/brief_live_screen.dart` | after publish | partial | rise |
| ToolsHub | `features/tools/tools_screen.dart` | `/tools` | partial | icon cards, rise. No fake “Baner room” banner |
| Agreement | `features/tools/agreement_screen.dart` | `/tools/agreement` | partial | fields start empty |
| Deposit | `features/tools/deposit_screen.dart` | `/tools/deposit` | partial | rise |
| Receipts | `features/tools/receipt_screen.dart` | `/tools/receipt` | partial | rise |
| RentSplit | `features/tools/split_screen.dart` | `/tools/split` | partial | rise |
| Checklist | `features/tools/checklist_screen.dart` | `/tools/checklist` | partial | rise |
| SmartMove | `features/tools/smart_move_screen.dart` | `/tools/smart-move` | partial | rent, years, and city start empty |
| ServicesHub | `features/services/services_hub_screen.dart` | `/services` | partial | rise |
| ServiceRequest | `features/services/service_request_screen.dart` | `/services/request` | partial | rise |
| Payments | `features/payments/payments_screen.dart` | `/payments` | partial | no live charge |
| Premium | `features/premium/premium_screen.dart` | `/premium` | partial | no fake purchase |
| Moderation | `features/moderation/moderation_screen.dart` | `/moderation` | partial | rise |
| StaffLeads | `features/services/staff_service_leads_screen.dart` | `/moderation/service-leads` | partial | rise |
| AdminHome | `features/admin/admin_screens.dart` | `/admin` | partial | staff only. Counts are real |
| AdminUsers | same file | `/admin/people` | partial | `member_profile` rows |
| AdminReview | same file | `/admin/review` | partial | `staff_review_role` |
| Loops | none | n/a | not a screen | motion sheet |
| Main | none | n/a | not a screen | motion sheet |
| Homizi-prototype.html | none | n/a | reference bundle | same screens as `screens/` |

## Signed-in Profile tab

There is no drawer. The avatar (`CurrentUserAvatar`) pushes `/profile`. The Profile tab also opens `/profile`, except PG owner and a live partner, whose tab is `/profile/me`. Both routes render `ProfileMeScreen` once the session is signed in (`ProfileEntry`). `/settings` redirects to `/profile/me`.

`ProfileHubScreen` is not that tab. It is only constructed from `lib/dev/otp_preview_main.dart`.

## What this change does not claim

The live app is not a pixel copy of all 90 HTML files. Rebuilding every unique 390px composition, while keeping the database bindings, would replace working forms with the sample copy in the HTML (Asha, Rohan, Baner, ₹12,000). Those sample strings stay out. Empty sections stay hidden. Same-city rules and “no default answers” stay.
