# HOMIZI: build the app to match the design 100%

**Give this whole file to the developer as one task.** Everything needed is in this folder:

| Path | What it is |
|---|---|
| `GO.md` | This message: what to change, exact values, order, and how to prove it matches |
| `reference/NN-Screen.png` | **The target.** Every screen at 390×844 (tall screens full length). The app must look like these. |
| `screens/Screen.html` | The design source for each screen. Exact colours, sizes, text and animations are in its `<style>` and `<script>`. |
| `Homizi-prototype.html` | All screens clickable in one file. Open it in Chrome to see every animation and where each button goes. |
| `screen-flow.md` | Every button on every screen and what it opens or shows |
| `ANIMATIONS.md` | The motion guide (background for section 3) |
| `patches/04-fix-login-button-shine.patch` | Fix for the live sign-in blocker. Apply first. |

Base: `main` at `2f8730b`, live md5 `bc68d84370074734c3e65ff001a774c0`.

---

## 0. Rules for this job

1. **The reference PNGs are the spec.** Where the app and a PNG differ, the PNG wins: layout, order, colours, sizes, icons and text. Only the sample data changes. Names, prices and dates come from Supabase, with an empty state when there is none.
2. **Nothing hard-coded.** The design shows Asha, Rohan, ₹14,500 and 15 Jan as examples only.
3. **Every screen in section 5 must exist and be reachable**, including the **Getting started** screens (Splash, RoleSelect, SignupDone, ProfileGaps). These are missing or old in the live app today.
4. **One PR per section in section 6.** Each PR must include:
   - `flutter analyze` clean, and **all** tests passing. #189 merged with `login_contact_focus_test` failing; make tests a required check.
   - Screenshots at 390×844 placed next to the matching `reference/` PNG.
   - A 5–10 s screen recording for anything that moves.
5. **Don't tick a box in `docs/handoff/PARITY.md` until it plays on the live app.** "The widget exists in the kit" is not done.

---

## 1. Blocker first: sign-in is broken on live

On live, the Login screen shows nothing below the email field: no Get code, no Google button, no Create account. `HandoffButtonShine` has no height limit inside `_GradientButton`, the layout fails, and the release build drops the rest of the screen. Fix (`patches/04-fix-login-button-shine.patch`):

```dart
// lib/features/auth/login_screen.dart, _GradientButton
children: [
  child,
  const Positioned.fill(
    child: IgnorePointer(child: HandoffButtonShine()),
  ),
],
```

Then update `login_contact_focus_test` and `login_staging_test` for the new "+91" prefix and the "Get code" label.

---

## 2. Colours, type and shapes: copy exactly

These are the exact values from the design (`screens/*.html`). Put them in `HomiziColors` and use nothing else.

> **Colour change on purpose.** The design's main button is **#D63E12 with white text** (contrast 4.61:1, passes WCAG AA). The live app uses #F47B0B with dark text, which is why it doesn't look like the design. Switch every primary button to #D63E12 / white. The logo stays #F75620. White text never goes on yellow.

```dart
// lib/core/theme/homizi_colors.dart: design palette (add or replace)
static const Color primary      = Color(0xFFD63E12); // every primary button, active tab, links
static const Color onPrimary    = Color(0xFFFFFFFF);
static const Color logo         = Color(0xFFF75620); // logo mark only
static const Color ink          = Color(0xFF171A21); // all main text
static const Color inkSoft      = Color(0xFF3D444D); // grey chip text, icons in neutral tiles
static const Color muted        = Color(0xFF57606A); // secondary text, labels (13px)
static const Color page         = Color(0xFFF6F5F3); // every page background
static const Color card         = Color(0xFFFFFFFF);
static const Color line         = Color(0xFFEEECE8); // card border, top-bar bottom border
static const Color lineStrong   = Color(0xFFE4E2DE); // field and selectable-tile border
static const Color divider      = Color(0xFFF1EFEB); // between rows inside a card
static const Color secondaryBorder = Color(0xFFD9D6D0); // secondary button border (1.5px)
static const Color dashed       = Color(0xFFC9C5BE); // "Add photo" dashed border (2px)
// meaning pairs: background / text
static const Color okBg = Color(0xFFE9F6EE),  okFg = Color(0xFF14632F);  // verified, yes, done
static const Color puBg = Color(0xFFF1EDFD),  puFg = Color(0xFF5B3CC4);  // roommates, privacy
static const Color orBg = Color(0xFFFFF1E8),  orFg = Color(0xFF9A3412);  // caution, Fit chip, selected tile
static const Color reBg = Color(0xFFFDECEC),  reFg = Color(0xFFB42318);  // not allowed, report, delete
static const Color grBg = Color(0xFFF6F5F3),  grFg = Color(0xFF3D444D);  // neutral chip
static const Color toastBg = Color(0xFF171A21);
static const Color scrim   = Color(0xCC171A21); // photo-header bottom gradient
```

**Coloured icon tiles.** Every row icon, stat icon and note icon uses one of these. Draw the icon in white on a 145° gradient, pick the colour by icon meaning, and keep the same colour for the same meaning everywhere.

| Meaning (icon names) | Gradient from → to |
|---|---|
| Home, room, bed, building, PG, key, plus, gate | `#FFA061 → #E8531B` |
| Chat, mail, phone, doc, globe, wifi, brief, eye | `#62A8FF → #2F6BEA` |
| Verified, shield, leaf (veg), calendar, egg | `#4ED688 → #15A04A` |
| People, couple, family, guests, user, lock, moon, graduation | `#B39BFF → #7146EC` |
| Heart, camera, photo, cake | `#FF85B0 → #E0336E` |
| Star, bell, sun, clock, meal | `#FFD25E → #F29A0B` |
| Wallet, rupee, chart, bike, bath, city | `#45DCC8 → #0D9488` |
| Pin, trash, sign-out, smoking, no smoking, meat | `#FF8A80 → #E5402F` |
| Anything else | `#9AA5B5 → #4B5565` |

```dart
/// 40×40, radius 12, gradient, white highlight on the top half, soft shadow.
/// Rows use a 34×34 / radius 10 version; notes and stats use a 28 round badge.
Container(
  width: 40, height: 40,
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(12),
    gradient: LinearGradient(begin: Alignment(-0.6, -1), end: Alignment(0.6, 1), colors: [from, to]),
    boxShadow: const [BoxShadow(color: Color(0x47171A21), blurRadius: 10, offset: Offset(0, 4), spreadRadius: -3)],
  ),
  foregroundDecoration: BoxDecoration(
    borderRadius: BorderRadius.circular(12),
    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.center,
      colors: [Color(0x47FFFFFF), Color(0x00FFFFFF)]),
  ),
  child: Icon(icon, size: 20, color: HomiziColors.white),
)
```

**Type**
- Headings: **Plus Jakarta Sans 700**, letter-spacing −0.3. Page title 22–26, section title 17–18, top-bar title 17.
- Body: **Inter** 400/600/700. Body 14.5–15, row title 15 bold, row subtitle 13 in `muted`, chip 13 (600).
- Price: Plus Jakarta 800, 30 on listing, 20–22 on cards.

**Shapes and parts**

| Part | Exact spec |
|---|---|
| Primary button | Height 52, radius 14, `primary`, white Inter 700 16; shadow `0 6px 16px −6px rgba(214,62,18,.55)` |
| Secondary button | Height 52, radius 14, white, 1.5px `secondaryBorder`, ink Inter 700 16 |
| Icon button (round) | 44×44 white circle, shadow `0 1px 4px rgba(23,26,33,.16)` |
| Top bar | Height 56, white, 1px bottom border `line`, back arrow left, title 17 |
| Card | White, radius 16, 1px `line`, shadow `0 1px 2px rgba(23,26,33,.04)`; hover/press shadow `0 8px 22px −10px rgba(23,26,33,.25)` |
| Row inside a card | Padding 12 × 14, gap 12, 1px `divider` between rows, chevron 16 in `muted` |
| Chip | Radius 999, padding 6 × 10, 13 / 600, icon 13–14 + gap 5, meaning-pair colours |
| Note banner | Radius 12, padding 12 × 14, meaning-pair background, 28 round icon badge, text 13.5 / 600 |
| Field | Height 50, radius 12, white, 1.5px `lineStrong`; focus 2px `primary` |
| Selectable tile, selected | `orBg` background + 2px `primary` border; unselected white + 1.5px `lineStrong` |
| Bottom tab bar | 5 tabs, each icon + label always shown (Home, Search, Roommates, Chats, Profile); active = `primary` with 3px bar on top |
| Toast | `toastBg`, radius 14, padding 13 × 14, 16 from the sides, 100 from the bottom, 28 green round tick badge, 14 / 600 white |
| Swipe card | Radius 22, shadow `0 12px 30px rgba(23,26,33,.18)` |
| Page padding | 16 sides, 12 between sections |

Remove everywhere: the city line drawing ("skyline"), the yellow `accentWash` logo tile, and red, purple or gradient buttons other than the primary.

---

## 3. Motion: copy these exact values

All values come from the `@keyframes` in `screens/*.html`. Put the durations and curves in `lib/ui/motion/motion.dart`, and give every widget a reduce-motion path that shows the end state straight away.

| Name | Where | Exact spec |
|---|---|---|
| **rise** (sections fade up) | Every screen's sections, in order | translateY 12→0 + opacity 0→1, **500 ms**, `Cubic(0.2,0.8,0.2,1)`, each child **60 ms** after the one before, last delay capped at 300 ms. Use **one controller with `Interval`s**, not timers. |
| **page** (screen change) | Every pushed route | New page slides from x +8% and fades in, 320 ms, same curve. The old page drifts −4%. **The old page stays visible underneath.** |
| **press** | Every button, row, chip, tile, tab | Scale 0.97, 120 ms ease-out; back to 1 on release |
| **shine** | Every primary button | 40%-wide white band (alpha 0 → 0.28 → 0), 3.6 s loop starting after 1 s: still for the first 60%, then sweeps from −60% to 130% of the **button** width, clipped to the radius |
| **pop** | Badges, ticks, "Liked", match heart | Scale 0.85→1 + fade in, 400 ms, `Cubic(0.3,1.4,0.5,1)` |
| **pulse** (`pul`) | Live dots, new-lead dots, selected role | Ring `0 0 0 0 rgba(214,62,18,.45)` → `0 0 0 7px rgba(214,62,18,0)`, 1.8 s ease-in-out, loops |
| **ring** (Fit ring) | Fit % on cards, listing, matches, profile | Stroke draws 0 → value, 1.3 s `Cubic(0.2,0.8,0.2,1)`, 200 ms delay; the number counts 0 → value at the same time |
| **grow** | Bar charts (admin sign-ups, listing stats, rent split) | ScaleY 0→1 from the bottom, 1 s, same curve, 70 ms apart |
| **wid** | Progress bars (sign-up steps, Fit reasons, profile %) | Width 0 → value, 1.1 s, same curve |
| **tk** (tick) | Every confirmation screen, every "done" step | Circle pops (pop), then the tick path draws in 450 ms ease-out, then the text rises |
| **nudge** | First card of every swipe deck, on open | x +18 px / rotate 2° at 20%, x −18 px / rotate −2° at 40%, rest at 60%; 3 s ease-in-out, **twice**, then stops |
| **dot** (typing) | Chat, only when the other person really types | 3 dots, lift 3 px at 30%, 1.2 s ease-in-out loop, 150 ms apart |
| **pin** | Office map, listing "Where it is" map, Nearby | Pin falls from −30 px with opacity 0, 800 ms `Cubic(0.3,1.5,0.5,1)`; a ring spreads under it (scale 0.3→1, opacity 0.6→0, 2.4 s loop) |
| **scan** | ID check card | Green line moves down 70 px and back, 2.2 s ease-in-out loop |
| **car** / **dg** (code boxes) | OTP boxes | Caret blinks every 1 s (`steps(1)`); each typed digit drops in from −8 px with a fade, 300 ms ease-out |
| **in** (chat bubble) | New chat message | translateY 8→0 + fade, 350 ms ease-out |
| **toast** | All confirmations | Slides up 16 px + fade with `Cubic(0.3,1.4,0.5,1)`, stays **2.8 s**, then fades; a new toast replaces the old one; changing screen clears it |
| **shimmer** | Every photo and card while loading | Moving light band, 1.2 s loop; stops once loaded, then the photo fades in over 200 ms. Never a blank white box. |

### 3a. Swipe decks (Home, Search, Roommate finder, owner's tenant deck): copy this logic

From `screens/Home.html` `<script>`, as Dart terms:

```text
while dragging : translate (dx, min(0,dy)), rotate = dx/20 degrees, no animation
pull           = clamp(max(|dx|,|dy|) / 110, 0, 1)
stamps         : LIKE (left 18, rotate −14°, #14632F) when dx>0
                 SKIP (right 18, rotate 14°, #B42318) when dx<0
                 SAVE (centred, #5B3CC4) when dy<−30 and |dy|>|dx|
                 each: top 84, 4px border, radius 12, Plus Jakarta 800 32, letter-spacing 2,
                 white 92% background, opacity = pull
next card      : scale 0.94 + 0.06·pull, translateY 12 − 12·pull   (rises as you drag)
release        : up if dy<−120 and |dy|>|dx|; like if dx>110; skip if dx<−110;
                 otherwise spring back to 0
decide         : fly to x ±520 (or y −950 for save), rotate = x/20 degrees,
                 320 ms Cubic(0.2,0.8,0.2,1); next card already fully shown underneath
after like     : "Liked! <owner> can see you're interested" card pops up at the bottom
                 (heart badge #FF85B0→#E0336E + primary button "Book a visit"),
                 for 4.2 s, then fades
keys           : ← skip, → like, ↑ save
```

**Spring back** must be visible: use `SpringSimulation(SpringDescription(mass: 1, stiffness: 300, damping: 18), …)` so it overshoots slightly. **Load the next two cards' photos in advance** (`precacheImage`) so the next card never shows blank.

### 3b. White flash on screen changes (root cause found)

10 routes in `lib/core/routing/app_router.dart` wrap the **whole page** in `FadeUp`, e.g.:

```dart
GoRoute(path: '/listing/:id', builder: (c, s) => FadeUp(child: ListingDetailScreen(...)))
```

So the whole page starts invisible for 500 ms, and the user sees blank white instead of the slide. **Remove `FadeUp` from all 10 route builders.** The fade-up belongs to sections inside the screen. Then add the `Hero(tag: 'listing-photo-$id')` on the card photo and the detail photo, so the photo grows into the listing page.

For the bottom tabs (`StatefulShellRoute.indexedStack`): keep the tab pages alive and cross-fade the content in 200 ms. Never show an empty frame.

---

## 4. Copy rules (wording and icons)

- **Use the exact words in the reference PNG** for titles, buttons, helper text, empty states and confirmation messages. The full list of button results is in `screen-flow.md`.
- Every icon has a label next to it or under it. No icon-only rows. The only exceptions are round header buttons, which need a tooltip and a semantic label.
- Remove internal text from screens, such as the "Key Profile Fields" list in sign-up step 2 and "Universal for All Users".

---

## 5. Every screen: checklist (89 screens)

Each must exist, be reachable as described in `screen-flow.md`, and match its `reference/NN-Screen.png`. **Bold** = missing or clearly different on live today. "—" = check it against the PNG.

**Overview boards (reference only, not routes):** 01 Main (icon set and motion rules), 05 Loops (loading, empty and success loops: use them for every loading, empty and success state). 02 SignUp, 03 Match and 04 Home are full screens: build them.

**1 · Sign-in and verify**
- **06 Login**: needs patch 04. Photo header, trust chips, +91 field, Get code, "Continue with email", legal line.
- 07 Otp: 6 boxes, caret, digit drop-in; "Resend in 0:24" as a text link.
- **08 Office**: map with pin drop + 30-minute ring, office address field, travel mode (Bike / Car / Bus-metro / Walk), longest trip (15 / 30 / 45 / 60 min). If address suggestions fail, allow typing the office anyway.
- 09 Personalize: city shown as "From sign-up", language and theme tiles.
- 10 Kyc: card with scan line, 3 numbered steps, consent tick, "Verify with DigiLocker" (green) + "I'll do it later".

**2 · Find a home**
- **04 / 11 Home and Search deck**: full-screen swipe deck, header "Homes for you in **<saved city>**" + Filters, swipe hint row (Swipe left: skip / Up: save / Right: like), Fit ring on the card. "Explore rentals" title needs the 16 px left padding.
- **12 Explore**: title "Explore <city>" + "Change city" pill; "Your saved search" card with a bell tile and an orange "N new" badge; "Areas near your office" as 2×2 **photo tiles** (area name, travel minutes · homes count, dark overlay), sorted "by travel time"; "Browse by type" tiles (Homes, Rooms, PGs, Flatmates). The live app's icon toolbar and search box are not in the design.
- **13 Listing**: Fit card with 4 reasons, "About this room" tiles, photos by room, "Where it is" (map with route + commute + walk-to), "What you pay each month" (rent, maintenance, electricity, total, deposit), what's included, house rules (Allowed / Not allowed chips), "Who you'd live with", owner row, sticky bar (price + Book a visit + I'm interested).
- 14 Nearby, 15 Priorities.

**3 · Roommates, likes and chats**: 16 Finder (deck), 17 Likes, 18 Matches ("4 liked you" chip), 19 Inbox, 20 Chat (report button in the header, visit card, typing dots only when real).

**4 · Profile**: 21 MyProfile (Preview / Manage tabs), 22 Hub, 23 EditProfile, 24 TenantProfile, 25 HostProfile, 26 Settings, 27 Notifications.

**5 · Owners, PG owners and brokers**: 28 ListingEditor, 29 OwnerDash, 30 AddRole (Owner / PG / Broker picker; the questions change per role; "already done from your profile" ticks), 31 Leads, 32 Seekers (deck), 33 PartnerPost, 34 SharedRoom, 35 Broker.

**6 · Getting started (missing on live)**
- **36 Splash**: full-screen photo with dark overlay, orange logo tile, "Homizi", "Find a home. Find your people.", **Get started → Login**, "I already have an account" → Login.
- **37 RoleSelect**: "What brings you here?", 5 photo rows (home, flatmate, own a home, run a PG, broker), one pick, chevrons. This is the **only** role picker: delete `/role` "How will you use HOMIZI?" and the profile-create variant, and point both routes here. Hide the bottom tab bar during sign-up.
- **38 SignupDone**: big green tick (tk animation), "You're all set, <name>", 3 rows (homes that match, possible flatmates, verify for a badge with a "Later" chip), "Show my matches" + "Answer N quick questions first".
- **39 ProfileGaps**: % complete ring, list of missing answers with one tap to answer each.

**7 · Tenant**: 40 TenantHome, 41 Visits, 42 Saved, 43 Recent, 44 SavedSearches, 45 Brief, 46 BriefLive.

**8 · Roommates and shared homes**: 47 MutualLike, 48 RoommateDetail, 49 SharedRooms ("Filter by who lives there" chip → OccupancySearch), 50 RoomieRequest, 51 RoomieConfirm, 52 RoomieConnect, 53 SharedHomeDetail, 54 JoinRequest, 55 JoinStatus, 56 OccupancySearch.

**9 · Owners and PGs**: 57 HostHome, 58 ForOwners, 59 PostChooser, 60 PostOtp, 61 PostConfirm, 62 ListingPreview, 63 ListingPosted (tk animation), 64 PhotoManager, 65 ListingStats (grow bars).

**10 · Brokers**: 66 BrokerBriefs, 67 BrokerListings, 68 BrokerVisits, 69 BrokerChats.

**11 · Tools**: 70 ToolsHub, 71 Agreement, 72 Deposit, 73 Receipts, 74 RentSplit, 75 Checklist, 76 SmartMove.

**12 · Account, support and staff**: 77 More (Saved homes, Recently viewed, Host a room, **Admin panel**, staff only), 78 Help, 79 Report, 80 Payments, 81 Premium, 82 ServicesHub, 83 ServiceRequest, 84 Inquiries, 85 Moderation, 86 StaffLeads.

**13 · Admin panel**: 87 AdminHome (dark header with avatar and live dot, sign-ups bar chart with grow, 4 "Needs you now" tiles with pulsing counts, Run the app rows, Happening now feed), 88 AdminUsers, 89 AdminReview. Only for `account_roles` admin or staff.

The repo's numbering (`docs/handoff/PARITY.md`) maps each screen to a Flutter file. Use it, but update the HTML files in `docs/handoff/screens/` with the ones in this folder: they are the latest version.

---

## 6. Order of PRs

| PR | Contents | Done when |
|---|---|---|
| 1 | Patch 04 (sign-in) + test fixes + tests as a required check | Live sign-in works with the demo login |
| 2 | Colours, type and shapes (section 2) app-wide: new `primary` #D63E12 / white, coloured icon tiles, card / row / chip / note / field / toast specs, skyline removed | Side-by-side screenshots of Login, Home, Listing, Profile, Settings match the PNGs |
| 3 | Motion core: tokens, remove the 10 route `FadeUp`s, page transition with the old page visible, press on everything, button shine, fade-up sections on every screen, shimmer + photo fade-in, tab cross-fade | Recording: no white flash anywhere; every screen fades up in sequence |
| 4 | Swipe decks (3a): nudge, stamps, next-card rise, spring back, fly-out, Liked card, photo preloading, Fit ring + count-up | Recording of all 4 decks |
| 5 | Getting started: Splash (photo), one RoleSelect, SignupDone, ProfileGaps; tab bar hidden in sign-up; shorter onboarding: Office with map + travel mode + trip length; no internal text | Demo login → finish sign-up → Home without dead ends |
| 6 | Home header city + padding, Explore layout (saved search card + area photo tiles), Listing sections + pin drop, Find a flatmate empty state (one picture) | PNG match |
| 7 | Remaining moments: tick on all confirmations, grow / wid charts, typing dots, chat bubble in, scan line, count-ups on stats | Recording per moment |
| 8 | Sweep through screens 07–89 against the PNGs, fixing any gaps (labels, icons, spacing, text) | Every PNG has a matching live screenshot |

## 7. How to prove each screen matches

1. Open `Homizi-prototype.html` at the screen and the live app at the same screen, both at 390×844.
2. Put the live screenshot beside `reference/NN-Screen.png`. Layout, order, colours, icons and text must match. Only real data may differ.
3. Record the screen opening and its main interaction; compare with the prototype frame by frame.
4. List anything you deliberately left different in the PR, with the reason. There should be almost nothing.
