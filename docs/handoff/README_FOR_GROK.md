# Homizi: build brief for the Flutter app

Paste this whole file to Grok first, then attach files as each step asks.

## 1. What you are building
Homizi is a home, room, PG and flatmate app for Pune (tenants, owners, PG owners, brokers, plus an admin panel).
- **App:** Flutter, Riverpod for state, go_router for navigation.
- **Backend:** Supabase Postgres with row-level security, security-definer RPCs, and edge functions `start-kyc` and `kyc-webhook`.
- **Repo:** the app already exists. Change screens one at a time and never rewrite working logic.

## 2. Rules (do not break these)
1. **Ask once.** A detail asked during registration is never asked again. Every screen reads it from the database (see section 6).
2. **No fake data in the app.** The HTML designs contain sample values (Asha, Rohan, ₹14,500, 15 Jan). Each one must come from Supabase. Use an empty state when there is no data, never a hard-coded value.
3. **Phone numbers stay private.** Show a number only after both people agree.
4. **Show every result.** Each button must do what `screen-flow.md` says:
   - `→ Screen` means `context.push(route)`.
   - `Stays here: "…"` means perform the action, then show that message in a SnackBar.
5. **Accessibility:** every tap target is at least 44×44 and every icon has a label (Semantics).

## 3. Design tokens (Flutter ThemeData)
| Token | Value |
|---|---|
| ink (text) | #171A21 |
| secondary text | #57606A |
| page background | #F6F5F3 |
| card | #FFFFFF, border #EEECE8, radius 16 |
| primary (CTA) | #D63E12, white text, height 52, radius 14 |
| success | bg #E9F6EE / fg #14632F |
| roommates / privacy | bg #F1EDFD / fg #5B3CC4 |
| caution | bg #FFF1E8 / fg #9A3412 |
| danger | bg #FDECEC / fg #B42318 |
| headings | Plus Jakarta Sans 700 |
| body | Inter 400–700 |

**Icon tiles** are 40×40, radius 12, with a gradient and a white icon. Colors by meaning:

| Meaning | Gradient |
|---|---|
| home | #FFA061 → #E8531B |
| chat / docs | #62A8FF → #2F6BEA |
| safety / dates | #4ED688 → #15A04A |
| people | #B39BFF → #7146EC |
| likes / photos | #FF85B0 → #E0336E |
| alerts / time | #FFD25E → #F29A0B |
| money | #45DCC8 → #0D9488 |
| delete / location | #FF8A80 → #E5402F |

**Motion:**
- Sections fade up 12px on open, 60ms apart.
- Buttons scale to 0.97 on press.
- Swipe decks drag with rotation of dx/20, plus LIKE / SKIP / SAVE stamps.

## 4. How to read the files in `screens/`
- Each file is one phone screen, 390px wide.
- **Use:** the inline CSS for layout, spacing and colors, and the visible text and order of elements.
- **Ignore:**
  - the `<x-dc>`, `<helmet>`, `sc-for` and `sc-if` tags (they belong to the design tool)
  - `{{…}}` placeholders, which are dynamic values: map them to data
  - `/_blob/…` image addresses: use the listing's or user's real photos from Supabase Storage
- The `<script>` at the bottom shows the interaction logic (swipe deck, toggles, role picker). Port it to Dart.

## 5. Order of work (one message to Grok per step)
1. Theme and shared widgets: AppBar, BottomNav (5 labeled tabs), IconTile, RowTile, Chip, PrimaryButton, SecondaryButton, StatCard, InfoNote, Toast (SnackBar), SwipeDeck.
2. go_router routes for every screen in `screen-flow.md`.
3. Start of the app: Splash → Login → Otp → RoleSelect → SignUp → Office → Personalize → Kyc → SignupDone.
4. Tenant: Home (swipe), Search, Listing, Nearby, Visits, Saved, Recent, Chat, Inbox, Matches, Likes.
5. Roommates: Finder, MutualLike, RoommateDetail, SharedRooms, SharedHomeDetail, JoinRequest, JoinStatus, Roomie* screens.
6. Profile: MyProfile (Preview and Manage tabs), EditProfile, TenantProfile, Priorities, AddRole, HostProfile.
7. Owner, PG and broker: HostHome, ListingEditor, PhotoManager, PostChooser → PostOtp → PostConfirm → ListingPosted, Leads, Seekers, PartnerPost, Broker*.
8. Tools: ToolsHub, Agreement, Deposit, Receipts, RentSplit, Checklist, SmartMove, ServicesHub, ServiceRequest.
9. Admin: AdminHome, AdminUsers, AdminReview, Moderation, StaffLeads. Show these only when `account_roles` has `admin` or `staff`.

## 6. Where each screen's data comes from
| Screen | Supabase source |
|---|---|
| Registration (all steps) | `get_registration_plan()`, `start_role_registration()`, `submit_role_registration()`; writes to `account_identity`, `account_contacts`, `account_consents`, `role_*` |
| Office | `account_offices` |
| Priorities, matching filters | `match_preferences` |
| My profile, Edit profile, Hub, More | `get_my_account()`, view `member_profile` |
| Roommate cards (Finder, RoommateDetail, Match) | view `roommate_card` |
| Owner/broker tenant briefs (Seekers, BrokerBriefs, Leads) | view `tenant_brief` |
| ID check | edge functions `start-kyc`, `kyc-webhook` → `identity_checks` |
| Add a role / role setup | `account_roles`, `role_owner`, `role_pg_owner`, `role_broker`, `role_documents` |
| Host a room in my flat | `prefill_shared_room_listing()`, `shared_room_publish_check()`, `shared_home_housemates` |
| Admin review of roles | `staff_review_role()` |
| Listings, chats, visits, saved, payments | the existing tables in the app repo; ask me for their names |

Run the SQL in `database/` in this order:
1. `20261129120000_central_registration.sql`
2. `20261203120100_get_my_account.sql`
3. `20261203120000_disable_unused_tables.sql`, last. It aborts by itself if anything still uses those tables.

`flow-legend.md` lists every place each stored detail is shown.

## 7. Message template for each screen
> Build the `<ScreenName>` screen in Flutter, using `screens/<ScreenName>.html` as the design and `screen-flow.md` for where every button goes.
> Data comes from <source in section 6>, via a Riverpod provider. Include loading, empty and error states.
> Reuse the shared widgets from step 1. Do not hard-code the sample values in the HTML.
> Give me the full file paths and the complete code.
