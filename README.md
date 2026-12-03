# HOMIZI screenshots (latest work)

Updated 4 Dec 2026 · sections 1–5 further down are earlier gallery sets.

Live site: https://dippaun.github.io/homizi-app/ · login test5@homizi.in / 000000

## Same-city Roommate Finder with match % (4 Dec 2026)

[PR 205](https://github.com/dippaun/homizi-app/pull/205). The Roommate Finder lists every same-city post and shows a match percent, including when preferences are blank. `supabase/migrations/20261206120000_roommate_list_same_city.sql` was merged as a file only and was not applied. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible; there is no Google button. Headless Chrome typed `roommate-028@example.test` and 123456 (the seeded demo-account path); Verify and continue did not complete the session, so Ahmedabad posts with % were not confirmed live. Signed-out `/roommate` shows the empty “No roommate posts in your city yet” state. The widget tests cover same-city cards and match percents.

<p>
<img src="41-roommate-finder/01-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
<img src="41-roommate-finder/02-finder-signed-out.png" width="240" alt="Signed-out Roommate Finder, no posts in city">
<img src="41-roommate-finder/03-persona-email.png" width="240" alt="Sign in with roommate-028@example.test entered">
<img src="41-roommate-finder/04-persona-code.png" width="240" alt="Demo account code screen, enter 123456, no email sent">
<img src="41-roommate-finder/05-code-entered.png" width="240" alt="123456 entered in the demo email code boxes">
</p>

## Per-user profile isolation (4 Dec 2026)

[PR 204](https://github.com/dippaun/homizi-app/pull/204). Each signed-in profile stays on its own account: demo login signs the previous user out, and caches are cleared on sign-out or switch. The isolation behaviour is covered by `test/features/account/account_isolation_test.dart`; headless Chrome cannot complete a second demo session, so the live shots are signed-out. `docs/not_applied_seed_profile_cleanup.sql` was merged as a file only and was not applied. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible; there is no Google button.

<p>
<img src="40-separate-sessions/01-welcome.png" width="240" alt="Welcome splash still holds for a tap">
<img src="40-separate-sessions/02-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
<img src="40-separate-sessions/03-profile.png" width="240" alt="Signed-out Profile lock gate">
</p>

## Search swipe completes and the next card stays upright (4 Dec 2026)

[PR 202](https://github.com/dippaun/homizi-app/pull/202). A drag past the threshold flies the Search card off the deck, and the next card starts upright. A signed-out skip swipe went from “Studio in Vastrapur” to an upright “Studio near Navrangpura”. An interested swipe still opens the sign-in gate. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible; there is no Google button.

<p>
<img src="39-swipe-fix/01-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
<img src="39-swipe-fix/02-search-deck.png" width="240" alt="Search deck first card, Studio in Vastrapur, upright">
<img src="39-swipe-fix/03-skip-drag.png" width="240" alt="Search card flying off to the left with a SKIP stamp">
<img src="39-swipe-fix/04-next-card.png" width="240" alt="Next Search card upright, Studio near Navrangpura">
</p>

## Typeable signup dates and Other occupation (4 Dec 2026)

[PR 201](https://github.com/dippaun/homizi-app/pull/201). Date of birth is three typeable day/month/year boxes (the calendar still fills them), Other occupation has a free-text field, and Move-in is picker-only. Those fields live on `/profile/create`, which redirects signed-out visitors to Login, so the new inputs were not captured in headless Chrome; the widget tests cover typing, the Other field, and the Move-in picker. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible; there is no Google button.

<p>
<img src="38-signup-inputs/01-welcome.png" width="240" alt="Welcome splash still holds for a tap">
<img src="38-signup-inputs/02-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
</p>

## Demo persona login with 123456 (4 Dec 2026)

[PR 199](https://github.com/dippaun/homizi-app/pull/199). On DEMO_LOGIN builds, seeded demo accounts can sign in with 123456 (no email or text is sent). `demo@homizi.in` is not a seeded persona; it still uses the fresh demo-login path, which also accepts 123456 and shows “Demo login. Enter 123456. No email was sent, and there is no wait.” The SQL in `docs/staging_apply_DEMO_PERSONA_LOGIN.sql` was merged as a file only and was not applied. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible, with no Google button. Headless Chrome typed `demo@homizi.in` and 123456; Verify and continue was not confirmed to complete in this run.

<p>
<img src="37-demo-personas/01-welcome.png" width="240" alt="Welcome splash still holds for a tap">
<img src="37-demo-personas/02-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
<img src="37-demo-personas/03-demo-email.png" width="240" alt="Sign in with demo@homizi.in entered">
<img src="37-demo-personas/04-demo-code.png" width="240" alt="Demo login code screen for demo@homizi.in, enter 123456, no email sent">
<img src="37-demo-personas/05-code-entered.png" width="240" alt="123456 entered in the demo email code boxes">
<img src="37-demo-personas/06-home.png" width="240" alt="Signed-out Home at the direct /home route">
</p>

## Welcome splash holds for a tap and loops photos (4 Dec 2026)

[PR 198](https://github.com/dippaun/homizi-app/pull/198). Signed-out visitors stay on the welcome splash (`#/splash`) until they choose Get started or I already have an account. The background is a Ken Burns cross-fade of bundled room photos (about 4 seconds per slide). Direct `#/login` and `#/home` still open. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible; there is no Google button.

<p>
<img src="36-welcome-slideshow/01-welcome.png" width="240" alt="Welcome splash, Get started, and the first room photo">
<img src="36-welcome-slideshow/02-welcome-next.png" width="240" alt="Welcome splash after the slideshow advanced to the next photo">
<img src="36-welcome-slideshow/03-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
<img src="36-welcome-slideshow/04-home.png" width="240" alt="Signed-out Home still opens at the direct /home route">
</p>

## Google button removed from Login (4 Dec 2026)

[PR 197](https://github.com/dippaun/homizi-app/pull/197). The OR divider and Continue with Google button are gone from Sign in and Create account. Get code and Create account stay in the first viewport; the 52px clipped shine is unchanged. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code and Create account are visible; there is no Google button.

<p>
<img src="35-no-google/01-sign-in.png" width="240" alt="Live Sign in with Get code and Create account, and no Google button">
<img src="35-no-google/02-home.png" width="240" alt="Signed-out Home without Explore rentals">
</p>

## Likes, matches, and interest (4 Dec 2026)

[PR 196](https://github.com/dippaun/homizi-app/pull/196). Likes, matches, and I'm-interested prompts now use the live tables. Signed-out `/likes` and `/matches` show the lock gate (headless Chrome cannot complete demo login on CanvasKit), so the live lists and interest popups were not captured. PR 194 Search and PR 195 Home (no Explore rentals) are unchanged. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code, Google, and Create account are visible.

<p>
<img src="34-likes-matches/01-sign-in.png" width="240" alt="Live Sign in with Get code, Google, and Create account visible">
<img src="34-likes-matches/02-home.png" width="240" alt="Signed-out Home without Explore rentals">
<img src="34-likes-matches/03-likes.png" width="240" alt="Signed-out Likes lock gate">
<img src="34-likes-matches/04-matches.png" width="240" alt="Signed-out Matches lock gate">
<img src="34-likes-matches/05-search-deck.png" width="240" alt="Search tab with magnifier, Filters, and a full-bleed card">
<img src="34-likes-matches/06-profile.png" width="240" alt="Profile locked preview when signed out">
</p>

## Home trim: Explore rentals removed (4 Dec 2026)

[PR 195](https://github.com/dippaun/homizi-app/pull/195). Signed-out Home ends at the action grid (Create Your Profile, Post Your Property, Find Your Roomie); the Explore rentals strip is gone. The PR 194 Search app bar (“Homes for you”, magnifier, Filters) and Profile locked preview are unchanged. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code, Google, and Create account are visible. Signed-out `/search/deep` stayed on Explore (back + Change city) and did not redirect to Login.

<p>
<img src="33-home-trim/01-sign-in.png" width="240" alt="Live Sign in with Get code, Google, and Create account visible">
<img src="33-home-trim/02-home.png" width="240" alt="Signed-out Home without the Explore rentals section">
<img src="33-home-trim/03-search-deck.png" width="240" alt="Search tab still has magnifier, Filters, and a full-bleed card">
<img src="33-home-trim/04-deep-search.png" width="240" alt="Signed-out Deep search opens Explore, not Login">
<img src="33-home-trim/05-profile.png" width="240" alt="Profile locked preview when signed out">
</p>

## Profile rebuild and Search app bar (4 Dec 2026)

[PR 194](https://github.com/dippaun/homizi-app/pull/194). Search uses “Homes for you” / “Homes in &lt;city&gt;” in the app bar with a magnifier (Deep search) and Filters; the swipe card fills the space under it. `/search/deep` is public. The rebuilt Profile panels need a signed-in session, so the live shot is the locked preview. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code, Google, and Create account are visible. Signed-out `/search/deep` stayed on Explore (back + Change city) and did not redirect to Login.

<p>
<img src="32-profile/01-sign-in.png" width="240" alt="Live Sign in with Get code, Google, and Create account visible">
<img src="32-profile/02-home.png" width="240" alt="Home feed">
<img src="32-profile/03-search-deck.png" width="240" alt="Search tab with magnifier, Filters, and a full-bleed card">
<img src="32-profile/04-deep-search.png" width="240" alt="Signed-out Deep search opens Explore, not Login">
<img src="32-profile/05-profile.png" width="240" alt="Profile locked preview when signed out">
</p>

## Restored Home and footer, swipe deck on Search (4 Dec 2026)

[PR 193](https://github.com/dippaun/homizi-app/pull/193). The pre-redesign Home (“Find a place.” and action cards) and role/guest footer are back. The full-bleed swipe deck, with a Deep search button, now lives on the Search tab (`/explore`). Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code, Google, and Create account are all visible in the first viewport. Opening `/search/deep` while signed out currently redirects to Login (it is not in the public-browse list).

<p>
<img src="31-old-home/01-sign-in.png" width="240" alt="Live Sign in with Get code, Google, and Create account visible">
<img src="31-old-home/02-home.png" width="240" alt="Restored Home feed and guest footer">
<img src="31-old-home/03-search-deck.png" width="240" alt="Search tab swipe deck with Deep search">
<img src="31-old-home/04-deep-search-signed-out.png" width="240" alt="Signed-out Deep search currently opens Login">
<img src="31-old-home/05-roommates.png" width="240" alt="Find a flatmate empty state">
<img src="31-old-home/06-profile.png" width="240" alt="Profile locked preview with restored footer">
</p>

## GO design package (4 Dec 2026)

[PR 191](https://github.com/dippaun/homizi-app/pull/191). Primary fills are #D63E12 with white text, the Home card is full-bleed, and Explore has no Back button. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code, Google, and Create account are all visible in the first viewport; no scroll was needed.

<p>
<img src="30-go-package/01-sign-in.png" width="240" alt="Live Sign in with red Get code, Google, and Create account visible">
<img src="30-go-package/02-home.png" width="240" alt="Home full-bleed swipe card">
<img src="30-go-package/03-explore.png" width="240" alt="Explore with Change city and no Back button">
<img src="30-go-package/04-roommates.png" width="240" alt="Find a flatmate empty state">
<img src="30-go-package/05-profile.png" width="240" alt="Profile locked preview with red Login">
</p>

## Login shine fix (3 Dec 2026)

[PR 190](https://github.com/dippaun/homizi-app/pull/190). The login shine is clipped to the 52px button so Get code, Continue with Google, and Create account stay on screen. Shots are 390×844 at scale 2, taken from the live GitHub Pages build after the md5 matched. Login check: Get code, Google, and Create account are all visible in the first viewport; no scroll was needed.

<p>
<img src="29-login-fix/01-sign-in.png" width="240" alt="Live Sign in with Get code, Google, and Create account visible">
<img src="29-login-fix/02-home.png" width="240" alt="Home swipe deck">
<img src="29-login-fix/03-explore.png" width="240" alt="Explore empty state">
<img src="29-login-fix/04-roommates.png" width="240" alt="Find a flatmate empty state, one photo">
<img src="29-login-fix/05-profile.png" width="240" alt="Profile locked preview">
</p>

## Claude design-review fixes (3 Dec 2026)

[PR 189](https://github.com/dippaun/homizi-app/pull/189). Full-height Home swipe deck, redesigned Login (photo header, trust chips, +91 prefix), one 5-tab bar (Home, Search, Roommates, Chats, Profile), Explore Filters/Sort/Saved and Change city empty state, and locked blurred previews on Chats, Profile, and Likes. Phone shots are 390×844 at scale 2, taken from the local web build. These are signed-out screens; headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs). On the Login shot the Get code CTA, legal line, and Create account link are not in the first viewport under the new photo header.

<p>
<img src="28-claude-fixes/01-sign-in.png" width="240" alt="Redesigned Sign in with photo header, trust chips, and +91">
<img src="28-claude-fixes/02-home.png" width="240" alt="Home full-height swipe deck and 5-tab bar">
<img src="28-claude-fixes/03-search.png" width="240" alt="Explore with Filters, Sort, Saved and Change city empty state">
<img src="28-claude-fixes/04-roommates.png" width="240" alt="Find a flatmate with the new tab bar">
<img src="28-claude-fixes/05-chats.png" width="240" alt="Chats locked preview over a blurred inbox">
<img src="28-claude-fixes/06-profile.png" width="240" alt="Profile locked preview over a blurred screen">
<img src="28-claude-fixes/07-likes.png" width="240" alt="Likes locked preview over a blurred screen">
<img src="28-claude-fixes/08-post-property.png" width="240" alt="List a property chooser">
<img src="28-claude-fixes/09-explore-start.png" width="240" alt="Search Properties signed-out tenant gate">
</p>

## Live roommate feed and listing detail (3 Dec 2026)

[PR 188](https://github.com/dippaun/homizi-app/pull/188). The roommate banner only appears when the saved answer is explicitly no, the Preferences FAB is gone (Priorities opens the saved preference editor), same-city live feeds refetch on foreground, and listing detail loads a property by id when it is not already in the in-memory feed. Phone shots are 390×844 at scale 2, taken from the local web build. These are signed-out screens; headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs). The live cross-account feed, the opt-in banner, and listing-detail-by-id were not captured.

<p>
<img src="27-live-feed/01-sign-in.png" width="240" alt="Sign in with Get code CTA">
<img src="27-live-feed/02-home.png" width="240" alt="Signed-out Home, Homes for you">
<img src="27-live-feed/03-search.png" width="240" alt="Search Properties signed-out tenant gate">
<img src="27-live-feed/04-roommates.png" width="240" alt="Signed-out Find a flatmate, Priorities in the header">
<img src="27-live-feed/05-more.png" width="240" alt="More screen">
<img src="27-live-feed/06-services.png" width="240" alt="Home services">
<img src="27-live-feed/07-profile.png" width="240" alt="Profile sign-in gate">
<img src="27-live-feed/08-post-property.png" width="240" alt="List a property chooser">
<img src="27-live-feed/09-explore.png" width="240" alt="Explore with no other-city area grid">
</p>

## Handoff polish: exact animations and city fixes (3 Dec 2026)

[PR 187](https://github.com/dippaun/homizi-app/pull/187). Sign in says Get code, signed-out Explore hides other-city areas, and the roommate heading no longer falls back to Ahmedabad. Phone shots are 390×844 at scale 2, taken from the local web build. These are signed-out screens; headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs). Animations such as typing dots, shine, pulse, the fit ring, and the pin drop need a signed-in session or a later interaction and are not shown here.

<p>
<img src="26-polish/01-sign-in.png" width="240" alt="Sign in with Get code CTA">
<img src="26-polish/02-home.png" width="240" alt="Signed-out Home, Homes for you">
<img src="26-polish/03-search.png" width="240" alt="Search Properties signed-out tenant gate">
<img src="26-polish/04-roommates.png" width="240" alt="Roommate heading without an Ahmedabad fallback">
<img src="26-polish/05-more.png" width="240" alt="More screen">
<img src="26-polish/06-services.png" width="240" alt="Home services">
<img src="26-polish/07-profile.png" width="240" alt="Profile sign-in gate">
<img src="26-polish/08-post-property.png" width="240" alt="List a property chooser">
<img src="26-polish/09-explore.png" width="240" alt="Explore with no other-city area grid">
</p>

## Handoff HTML rebuild (3 Dec 2026)

[PR 186](https://github.com/dippaun/homizi-app/pull/186). Every mapped app screen is marked layout replaced: yes in PARITY.md. Phone shots are 390×844 at scale 2, taken from the local web build. These are signed-out screens; headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs).

<p>
<img src="25-html-rebuild/01-sign-in.png" width="240" alt="Rebuilt Sign in, skyline removed">
<img src="25-html-rebuild/02-home.png" width="240" alt="Signed-out Home, Homes for you">
<img src="25-html-rebuild/03-search.png" width="240" alt="Search Properties signed-out tenant gate">
<img src="25-html-rebuild/04-roommates.png" width="240" alt="Signed-out Find a flatmate empty state">
<img src="25-html-rebuild/05-more.png" width="240" alt="Rebuilt More screen">
<img src="25-html-rebuild/06-services.png" width="240" alt="Rebuilt Home services">
<img src="25-html-rebuild/07-profile.png" width="240" alt="Profile sign-in gate">
<img src="25-html-rebuild/08-post-property.png" width="240" alt="Rebuilt List a property chooser">
<img src="25-html-rebuild/09-explore.png" width="240" alt="Rebuilt Explore">
</p>

## Handoff parity and signed-in profile preview (3 Dec 2026)

[PR 185](https://github.com/dippaun/homizi-app/pull/185). Profile Preview/Manage, the PARITY.md map, find-roomie sample-home removal, and shared pop/grow motion. Phone shots are 390×844 at scale 2, taken from the local web build. Headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs), so the new signed-in Preview/Manage layout was not captured. Profile is the signed-out gate; the roommate feed stays empty with no sample card.

<p>
<img src="24-parity/01-home.png" width="240" alt="Signed-out Home">
<img src="24-parity/02-profile.png" width="240" alt="Profile asks unsigned visitors to sign in">
<img src="24-parity/03-sign-in.png" width="240" alt="Empty Sign in form">
<img src="24-parity/04-roommates.png" width="240" alt="Signed-out roommate empty state">
</p>

## Full restyle and leftover sample-card removal (3 Dec 2026)

[PR 183](https://github.com/dippaun/homizi-app/pull/183). Profile, owner, PG, broker, tools, and Premium screens share the handoff cards and icon tiles. Guest roommate browse no longer shows the Aditi Mehta sample card, and guest home and search no longer mix the demo catalog into listings. Phone shots are 390×844 at scale 2, taken from the local web build. Headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs), so these are the signed-out screens. Premium, Tools, Settings, Owners, Broker, and Payments all redirect unsigned visitors to the empty Sign in form. The PG owner, More, and Home services screens were reachable without signing in.

<p>
<img src="23-full-restyle/01-home.png" width="240" alt="Signed-out Home, no sample listing cards">
<img src="23-full-restyle/02-roommates.png" width="240" alt="Signed-out roommate empty state, no Aditi Mehta card">
<img src="23-full-restyle/03-search.png" width="240" alt="Search Properties signed-out tenant gate">
<img src="23-full-restyle/04-sign-in.png" width="240" alt="Empty Sign in form">
<img src="23-full-restyle/05-profile.png" width="240" alt="Profile asks unsigned visitors to sign in">
<img src="23-full-restyle/06-pg.png" width="240" alt="Restyled PG owner home">
<img src="23-full-restyle/07-more.png" width="240" alt="Restyled More screen">
<img src="23-full-restyle/08-services.png" width="240" alt="Restyled Home services">
</p>

## Real listings, empty states, and Premium (3 Dec 2026)

[PR 178](https://github.com/dippaun/homizi-app/pull/178), [PR 179](https://github.com/dippaun/homizi-app/pull/179), [PR 181](https://github.com/dippaun/homizi-app/pull/181), and [PR 182](https://github.com/dippaun/homizi-app/pull/182). Shared design widgets and admin routes, signed-in home and search on real listings only, roommate and shared-home feeds without sample rows, leftover sample-data removal, empty states, Premium, and admin counts. Phone shots are 390×844 at scale 2, taken from the local web build. Headless Chrome could not complete demo login (Flutter canvaskit has no HTML inputs), so these are the signed-out screens. Admin redirects unsigned visitors to Sign in. The roommate card is the signed-out catalog, not the signed-in empty feed from #181.

<p>
<img src="22-real-listings-premium/01-sign-in.png" width="240" alt="Empty Sign in form">
<img src="22-real-listings-premium/02-home.png" width="240" alt="Signed-out Home">
<img src="22-real-listings-premium/03-search.png" width="240" alt="Search Properties signed-out tenant gate">
<img src="22-real-listings-premium/04-roommates.png" width="240" alt="Signed-out roommate catalog card">
<img src="22-real-listings-premium/05-admin.png" width="240" alt="Admin redirects unsigned visitors to Sign in">
</p>

## Search once (14 Nov 2026)

[PR 96](https://github.com/dippaun/homizi-app/pull/96). Search Properties runs the first time a tenant has no saved search. Later Search taps open Your best matches, the same swipe deck, with a compact summary (Ahmedabad • 2 BHK • ₹5k–15k) and Edit. Clear stays in the wizard. Hosts, brokers, and home-sharers do not get the Search tab. Signed-out visitors still browse Home and are asked to sign in as a tenant. `flutter analyze` was clean and `flutter test` passed 721 tests. Phone shots are 390×844 at scale 2.

<p>
<img src="14-search-once/01-wizard.png" width="240" alt="Search Properties wizard, first visit">
<img src="14-search-once/02-results.png" width="240" alt="Saved search summary above the swipe deck">
<img src="14-search-once/03-edit.png" width="240" alt="Edit reopens the wizard with Ahmedabad filled in">
<img src="14-search-once/04-host-nav.png" width="240" alt="Host tabs without Search">
<img src="14-search-once/05-tenant-prompt.png" width="240" alt="Signed-out prompt to continue as a tenant">
</p>

## Listing detail (14 Nov 2026)

[PR 95](https://github.com/dippaun/homizi-app/pull/95). Homes, rooms, and flatmate posts share one detail screen: full-bleed hero, thumbnail strip, green match pill, spec tiles, amenity icons, office commute, nearby places, host, and a sticky Skip / Save / I'm Interested bar. Report stays in the overflow menu. `flutter analyze` was clean and `flutter test` passed 710 tests. Phone shots are 390×844 at scale 2. The map uses the no-key fallback.

<p>
<img src="13-listing-detail/01-hero.png" width="240" alt="Listing hero with verified badge and interested bar">
<img src="13-listing-detail/02-specs-amenities.png" width="240" alt="Amenities, commute, and nearby places">
<img src="13-listing-detail/03-commute-nearby.png" width="240" alt="Host row and why this matches">
<img src="13-listing-detail/04-host-match.png" width="240" alt="Match reasons and cost of renting">
<img src="13-listing-detail/05-gallery.png" width="240" alt="Full-screen photo gallery">
<img src="13-listing-detail/06-nearby-page.png" width="240" alt="Full nearby places page">
<img src="13-listing-detail/07-flatmate-room.png" width="240" alt="Flatmate room on the same detail screen">
<img src="13-listing-detail/08-flatmate-specs.png" width="240" alt="Flatmate room specs">
</p>

## Listing identity step (14 Nov 2026)

[PR 89](https://github.com/dippaun/homizi-app/pull/89). Step 4 of 8, Verify Your Identity, no longer blocks listing. A verified Aadhaar shows a green Verified state. Otherwise Verify later and Continue both move on. The selfie is optional: camera or upload, with a preview, kept on the device unless the listing-photos bucket already exists. One back control, Homizi colours, and a 4/8 progress bar. `flutter analyze` was clean and `flutter test` passed 687 tests on this change. Phone shots are 390×844 at scale 2.

<p>
<img src="11-listing-identity/01-verify-identity.png" width="240" alt="Verify identity with progress and Aadhaar fields">
<img src="11-listing-identity/02-verify-later.png" width="240" alt="Optional selfie and Verify later">
<img src="11-listing-identity/03-verified.png" width="240" alt="Green Verified state with Continue">
</p>

## Profile, map, and nearby places (14 Nov 2026)

[PR 87](https://github.com/dippaun/homizi-app/pull/87). A finished profile shows green Profile complete. Basic information edits on a full page. Locality typing shows a Places suggestion plus nearby localities. List-a-home nearby rows are editable. Listing detail uses one approximate-area map and a Nearby places preview. 692 tests passed. Phone shots are 390×844 at scale 2. The map shot uses the no-key fallback (the live site draws Google Maps when `MAPS_API_KEY` is set).

<p>
<img src="10-profile-maps/01-profile-complete.png" width="240" alt="Profile complete at 100 percent">
<img src="10-profile-maps/02-basic-information.png" width="240" alt="Full-screen basic information edit">
<img src="10-profile-maps/03-locality-suggestions.png" width="240" alt="Locality autocomplete">
<img src="10-profile-maps/04-nearby-places.png" width="240" alt="Editable nearby places in list a home">
<img src="10-profile-maps/05-listing-map-nearby.png" width="240" alt="Listing map and nearby preview">
</p>

## Auth entry (14 Nov 2026)

[PR 84](https://github.com/dippaun/homizi-app/pull/84). Stacked Login and Signup panels in Homizi colours. 672 tests passed. Phone shots are 390×844 at scale 2.

<p>
<img src="9-auth-entry/01-initial.png" width="240" alt="Initial Login and Signup titles">
<img src="9-auth-entry/02-login.png" width="240" alt="Login form expanded">
<img src="9-auth-entry/03-signup.png" width="240" alt="Signup form expanded">
<img src="9-auth-entry/04-otp.png" width="240" alt="Email code entry">
<img src="9-auth-entry/05-welcome.png" width="240" alt="Welcome confirmation">
<img src="9-auth-entry/06-signup-success.png" width="240" alt="Signup success">
<img src="9-auth-entry/07-rate-limit.png" width="240" alt="Too many codes requested">
</p>

<!-- MASTER START -->
## Master round (13 Nov 2026), now live

8 modules are being built in parallel from your 14-page checklist. Each one appears here as it finishes. These are real screenshots of the running app (not mockups), at 390×844, scale 2.

### D · Properties Lister ([PR 63](https://github.com/dippaun/homizi-app/pull/63)), 515 tests passed

List Your Property → 1/8 to 8/8 → Review & Publish → Published → Find suitable seekers. Nearby distances show "Distance unavailable" until Google Maps is wired in.

<p>
<img src="6-master/D-lister/01-list-start.png" width="240" alt="01-list-start.png">
<img src="6-master/D-lister/02-list-intro.png" width="240" alt="02-list-intro.png">
<img src="6-master/D-lister/03-start-listing.png" width="240" alt="03-start-listing.png">
<img src="6-master/D-lister/04-location.png" width="240" alt="04-location.png">
<img src="6-master/D-lister/04b-location-permission.png" width="240" alt="04b-location-permission.png">
<img src="6-master/D-lister/05-nearby.png" width="240" alt="05-nearby.png">
<img src="6-master/D-lister/06-living.png" width="240" alt="06-living.png">
<img src="6-master/D-lister/07-house-rules.png" width="240" alt="07-house-rules.png">
<img src="6-master/D-lister/08-services.png" width="240" alt="08-services.png">
<img src="6-master/D-lister/09-rent.png" width="240" alt="09-rent.png">
<img src="6-master/D-lister/10-photos.png" width="240" alt="10-photos.png">
<img src="6-master/D-lister/11-review.png" width="240" alt="11-review.png">
<img src="6-master/D-lister/12-published.png" width="240" alt="12-published.png">
<img src="6-master/D-lister/13-find-seekers.png" width="240" alt="13-find-seekers.png">
</p>
### G · Post Analyzer, full-screen property matching ([PR 64](https://github.com/dippaun/homizi-app/pull/64)), 517 tests passed

Full-screen swipe card with the real match % and top 5 reasons, a full-screen preview, an Interested confirmation, and the one shared property card (compact version shown last).

<p>
<img src="6-master/G-post-analyzer/match-interest-sent.png" width="240" alt="match-interest-sent.png">
<img src="6-master/G-post-analyzer/match-preview.png" width="240" alt="match-preview.png">
<img src="6-master/G-post-analyzer/match-swipe-empty.png" width="240" alt="match-swipe-empty.png">
<img src="6-master/G-post-analyzer/match-swipe-reasons.png" width="240" alt="match-swipe-reasons.png">
<img src="6-master/G-post-analyzer/match-swipe.png" width="240" alt="match-swipe.png">
<img src="6-master/G-post-analyzer/property-card-compact.png" width="240" alt="property-card-compact.png">
</p>

### F · Set My Priorities + matching engine ([PR 65](https://github.com/dippaun/homizi-app/pull/65) on top of [PR 62](https://github.com/dippaun/homizi-app/pull/62)), 523 tests passed

Drag-and-drop P1–P9 for tenants, and P1–P8 for hosts and property partners. Matching now applies must-haves first (a budget, gender or occupancy miss caps the score at 39%), then weights by your order. The SQL that saves priorities to the server is written but NOT applied.

<p>
<img src="6-master/F-priorities/01-tenant-priorities.png" width="240" alt="01-tenant-priorities.png">
<img src="6-master/F-priorities/02-tenant-how-it-works.png" width="240" alt="02-tenant-how-it-works.png">
<img src="6-master/F-priorities/03-host-priorities.png" width="240" alt="03-host-priorities.png">
<img src="6-master/F-priorities/04-host-how-it-works.png" width="240" alt="04-host-how-it-works.png">
<img src="6-master/F-priorities/05-partner-priorities.png" width="240" alt="05-partner-priorities.png">
<img src="6-master/F-priorities/06-loading.png" width="240" alt="06-loading.png">
<img src="6-master/F-priorities/07-empty.png" width="240" alt="07-empty.png">
<img src="6-master/F-priorities/08-error.png" width="240" alt="08-error.png">
<img src="6-master/F-priorities/09-saved.png" width="240" alt="09-saved.png">
</p>

### E · Interested Seekers + full-screen seeker preview ([PR 67](https://github.com/dippaun/homizi-app/pull/67)), 517 tests passed

The host picks a city and a property. Match % is scored against THAT property. Tabs are All / Best Matches / Shortlisted. Not a Fit, Maybe Later and Message & Connect (which opens chat) work. Phone, email and verification docs are never shown.

<p>
<img src="6-master/E-seekers/seeker-preview.png" width="240" alt="seeker-preview.png">
<img src="6-master/E-seekers/seekers-list.png" width="240" alt="seekers-list.png">
<img src="6-master/E-seekers/confirm-maybe-later.png" width="240" alt="confirm-maybe-later.png">
<img src="6-master/E-seekers/confirm-message.png" width="240" alt="confirm-message.png">
<img src="6-master/E-seekers/confirm-not-fit.png" width="240" alt="confirm-not-fit.png">
<img src="6-master/E-seekers/seeker-about.png" width="240" alt="seeker-about.png">
<img src="6-master/E-seekers/seeker-compatibility.png" width="240" alt="seeker-compatibility.png">
<img src="6-master/E-seekers/seeker-requirements.png" width="240" alt="seeker-requirements.png">
<img src="6-master/E-seekers/seekers-best.png" width="240" alt="seekers-best.png">
<img src="6-master/E-seekers/seekers-empty.png" width="240" alt="seekers-empty.png">
<img src="6-master/E-seekers/seekers-error.png" width="240" alt="seekers-error.png">
<img src="6-master/E-seekers/seekers-filter.png" width="240" alt="seekers-filter.png">
<img src="6-master/E-seekers/seekers-loading.png" width="240" alt="seekers-loading.png">
<img src="6-master/E-seekers/seekers-shortlist.png" width="240" alt="seekers-shortlist.png">
</p>

### H · Roommate Finder ([PR 68](https://github.com/dippaun/homizi-app/pull/68)), 516 tests passed

Location selector, Find Roommate / My Roommate Matches / My Requirements, the filter sheet, the full-screen card deck with Skip / Maybe / I'm Interested, the full-screen preview with a compatibility breakdown, and It's a match, which opens chat.

<p>
<img src="6-master/H-roommate/01-finder.png" width="240" alt="01-finder.png">
<img src="6-master/H-roommate/02-filters.png" width="240" alt="02-filters.png">
<img src="6-master/H-roommate/03-requirements.png" width="240" alt="03-requirements.png">
<img src="6-master/H-roommate/04-preview.png" width="240" alt="04-preview.png">
<img src="6-master/H-roommate/05-its-a-match.png" width="240" alt="05-its-a-match.png">
</p>

### B · Profile wizard + dashboard ([PR 69](https://github.com/dippaun/homizi-app/pull/69)), 515 tests passed

The 9-step wizard (role, basic info, languages, contact OTP, Aadhaar via Digio with a coming-soon state, private selfie, profile photo, lifestyle, terms), Profile Completed, then the profile dashboard as tenant and host, the My Priorities entry and verification.

<p>
<img src="6-master/B-profile/01-role.png" width="240" alt="01-role.png">
<img src="6-master/B-profile/02-role-selected.png" width="240" alt="02-role-selected.png">
<img src="6-master/B-profile/03-basic.png" width="240" alt="03-basic.png">
<img src="6-master/B-profile/04-basic-filled.png" width="240" alt="04-basic-filled.png">
<img src="6-master/B-profile/05-languages.png" width="240" alt="05-languages.png">
<img src="6-master/B-profile/06-contact.png" width="240" alt="06-contact.png">
<img src="6-master/B-profile/07-contact-verified.png" width="240" alt="07-contact-verified.png">
<img src="6-master/B-profile/08-aadhaar.png" width="240" alt="08-aadhaar.png">
<img src="6-master/B-profile/09-aadhaar-unavailable.png" width="240" alt="09-aadhaar-unavailable.png">
<img src="6-master/B-profile/10-selfie.png" width="240" alt="10-selfie.png">
<img src="6-master/B-profile/11-selfie-captured.png" width="240" alt="11-selfie-captured.png">
<img src="6-master/B-profile/12-photo.png" width="240" alt="12-photo.png">
<img src="6-master/B-profile/13-photo-from-selfie.png" width="240" alt="13-photo-from-selfie.png">
<img src="6-master/B-profile/14-lifestyle.png" width="240" alt="14-lifestyle.png">
<img src="6-master/B-profile/15-terms.png" width="240" alt="15-terms.png">
<img src="6-master/B-profile/16-completed.png" width="240" alt="16-completed.png">
<img src="6-master/B-profile/17-dashboard-tenant.png" width="240" alt="17-dashboard-tenant.png">
<img src="6-master/B-profile/17b-priorities-entry.png" width="240" alt="17b-priorities-entry.png">
<img src="6-master/B-profile/18-dashboard-host.png" width="240" alt="18-dashboard-host.png">
<img src="6-master/B-profile/19-verification.png" width="240" alt="19-verification.png">
</p>

### C · Search + Office Router ([PR 70](https://github.com/dippaun/homizi-app/pull/70)), 522 tests passed

Office location (empty and filled), Search Properties with the 12 filter sections, and the ranked matches list. Google Maps runs only when the key is compiled in; without it, commute shows Distance unavailable.

<p>
<img src="6-master/C-search-office/office-location-filled.png" width="240" alt="office-location-filled.png">
<img src="6-master/C-search-office/office-location.png" width="240" alt="office-location.png">
<img src="6-master/C-search-office/search-matches.png" width="240" alt="search-matches.png">
<img src="6-master/C-search-office/search-properties.png" width="240" alt="search-properties.png">
<img src="6-master/C-search-office/office-autocomplete.png" width="240" alt="office-autocomplete.png">
<img src="6-master/C-search-office/office-minutes.png" width="240" alt="office-minutes.png">
<img src="6-master/C-search-office/office-multiple.png" width="240" alt="office-multiple.png">
<img src="6-master/C-search-office/office-saved.png" width="240" alt="office-saved.png">
<img src="6-master/C-search-office/office-transport.png" width="240" alt="office-transport.png">
<img src="6-master/C-search-office/search-01-occupancy.png" width="240" alt="search-01-occupancy.png">
<img src="6-master/C-search-office/search-02-property-type.png" width="240" alt="search-02-property-type.png">
<img src="6-master/C-search-office/search-03-budget.png" width="240" alt="search-03-budget.png">
<img src="6-master/C-search-office/search-04-location.png" width="240" alt="search-04-location.png">
<img src="6-master/C-search-office/search-05-possession.png" width="240" alt="search-05-possession.png">
<img src="6-master/C-search-office/search-06-gender.png" width="240" alt="search-06-gender.png">
<img src="6-master/C-search-office/search-07-lifestyle.png" width="240" alt="search-07-lifestyle.png">
<img src="6-master/C-search-office/search-08-furnishing.png" width="240" alt="search-08-furnishing.png">
<img src="6-master/C-search-office/search-09-bathroom.png" width="240" alt="search-09-bathroom.png">
<img src="6-master/C-search-office/search-10-amenities.png" width="240" alt="search-10-amenities.png">
<img src="6-master/C-search-office/search-11-rules.png" width="240" alt="search-11-rules.png">
<img src="6-master/C-search-office/search-12-suitable.png" width="240" alt="search-12-suitable.png">
<img src="6-master/C-search-office/search-error.png" width="240" alt="search-error.png">
<img src="6-master/C-search-office/search-loading.png" width="240" alt="search-loading.png">
<img src="6-master/C-search-office/search-matches-empty.png" width="240" alt="search-matches-empty.png">
<img src="6-master/C-search-office/search-progress-confirm.png" width="240" alt="search-progress-confirm.png">
<img src="6-master/C-search-office/search-progress.png" width="240" alt="search-progress.png">
</p>

### A · KERNAL shell: Home, nav, Personalize, More ([PR 71](https://github.com/dippaun/homizi-app/pull/71)), 504 tests passed

Signed-out Home with the four action cards and Explore rentals, More and its services, the appliance request, the skippable Personalize screen, and the new bottom bars for tenants and hosts (Payments removed).

<p>
<img src="6-master/A-shell/01-home-signed-out.png" width="240" alt="01-home-signed-out.png">
<img src="6-master/A-shell/02-home-explore-rentals.png" width="240" alt="02-home-explore-rentals.png">
<img src="6-master/A-shell/03-more.png" width="240" alt="03-more.png">
<img src="6-master/A-shell/04-more-services.png" width="240" alt="04-more-services.png">
<img src="6-master/A-shell/05-appliance-request.png" width="240" alt="05-appliance-request.png">
<img src="6-master/A-shell/06-personalize.png" width="240" alt="06-personalize.png">
<img src="6-master/A-shell/07-nav-tenant-search.png" width="240" alt="07-nav-tenant-search.png">
<img src="6-master/A-shell/08-nav-host-search.png" width="240" alt="08-nav-host-search.png">
</p>

### Master integration (PR 72) — live

Combined eight-module journey after PR 72 was squash-merged to main 607ae0cc and deployed to GitHub Pages (gh-pages 3f33780, md5 5eba498208164cc6878cd9019b3ff8ea). These shots are from the integration branch web build (Maps key was not compiled into that capture). Live: https://dippaun.github.io/homizi-app/

<p>
<img src="6-master/integration/01-home-signed-out.png" width="240" alt="01-home-signed-out.png">
<img src="6-master/integration/01-home.png" width="240" alt="01-home.png">
<img src="6-master/integration/02-personalize.png" width="240" alt="02-personalize.png">
<img src="6-master/integration/03-more.png" width="240" alt="03-more.png">
<img src="6-master/integration/04-login-filled.png" width="240" alt="04-login-filled.png">
<img src="6-master/integration/04-login.png" width="240" alt="04-login.png">
<img src="6-master/integration/04b-after-consent.png" width="240" alt="04b-after-consent.png">
<img src="6-master/integration/05-after-login.png" width="240" alt="05-after-login.png">
<img src="6-master/integration/05-profile-create.png" width="240" alt="05-profile-create.png">
<img src="6-master/integration/05-role.png" width="240" alt="05-role.png">
<img src="6-master/integration/06-profile-me.png" width="240" alt="06-profile-me.png">
<img src="6-master/integration/06-role.png" width="240" alt="06-role.png">
<img src="6-master/integration/07-office.png" width="240" alt="07-office.png">
<img src="6-master/integration/07-profile-create.png" width="240" alt="07-profile-create.png">
<img src="6-master/integration/07-profile-host.png" width="240" alt="07-profile-host.png">
<img src="6-master/integration/08-profile-me.png" width="240" alt="08-profile-me.png">
<img src="6-master/integration/08-search.png" width="240" alt="08-search.png">
<img src="6-master/integration/09-matches.png" width="240" alt="09-matches.png">
<img src="6-master/integration/09-office.png" width="240" alt="09-office.png">
<img src="6-master/integration/10-search.png" width="240" alt="10-search.png">
<img src="6-master/integration/10-swipe.png" width="240" alt="10-swipe.png">
<img src="6-master/integration/11-matches.png" width="240" alt="11-matches.png">
<img src="6-master/integration/11-priorities.png" width="240" alt="11-priorities.png">
<img src="6-master/integration/11-swipe.png" width="240" alt="11-swipe.png">
<img src="6-master/integration/12-list.png" width="240" alt="12-list.png">
<img src="6-master/integration/12-swipe.png" width="240" alt="12-swipe.png">
<img src="6-master/integration/13-priorities.png" width="240" alt="13-priorities.png">
<img src="6-master/integration/13-seekers.png" width="240" alt="13-seekers.png">
<img src="6-master/integration/14-list.png" width="240" alt="14-list.png">
<img src="6-master/integration/14-roommate.png" width="240" alt="14-roommate.png">
<img src="6-master/integration/14-seekers.png" width="240" alt="14-seekers.png">
<img src="6-master/integration/15-chat.png" width="240" alt="15-chat.png">
<img src="6-master/integration/15-seekers.png" width="240" alt="15-seekers.png">
<img src="6-master/integration/16-roommate-actions.png" width="240" alt="16-roommate-actions.png">
<img src="6-master/integration/16-roommate-match.png" width="240" alt="16-roommate-match.png">
<img src="6-master/integration/16-roommate.png" width="240" alt="16-roommate.png">
<img src="6-master/integration/17-chat-thread.png" width="240" alt="17-chat-thread.png">
<img src="6-master/integration/17-chat.png" width="240" alt="17-chat.png">
</p>

<!-- MASTER END -->

## Page flow chart

Page-by-page map of the live app on main `fb610e7`. Orange is a page, yellow is a processing or loading step, green is a confirmation. Each flow page has a Back button to the previous step.

Scrollable full chart (all sections in order):

<p>
<img src="flowchart/homizi_flow_readable.png" width="900" alt="HOMIZI page-by-page flow chart">
</p>

Side-by-side overview: [homizi_flow.png](flowchart/homizi_flow.png) · [SVG](flowchart/homizi_flow.svg) · source [homizi_flow.mmd](flowchart/homizi_flow.mmd)

### Onboarding

<p>
<img src="flowchart/01_onboarding.png" width="720" alt="Onboarding flow: splash, welcome, sign in, home, role picker">
</p>

### Tenant flow

<p>
<img src="flowchart/02_tenant.png" width="560" alt="Tenant flow pages from Smart Matching to Visit booked">
</p>

### Host flow

<p>
<img src="flowchart/03_host.png" width="480" alt="Host flow and listing wizard pages">
</p>

### Broker flow

<p>
<img src="flowchart/04_broker.png" width="480" alt="Broker flow pages from profile to You're all set">
</p>

### Roommate Finder

<p>
<img src="flowchart/05_roomie.png" width="720" alt="Roommate Finder flow">
</p>

### Main app

<p>
<img src="flowchart/06_main.png" width="900" alt="Main app tabs and screens">
</p>

---

## 0. LIVE now (PRs 57–60 merged)

Live md5 `5065261d7e04f018c96110984c7f0c9d` · main `fb610e7` · gh-pages `669c73b`

<p>
<img src="0-live/01-splash.png" width="240" alt="01-splash" title="01-splash">
<img src="0-live/02-sign-in.png" width="240" alt="02-sign-in" title="02-sign-in">
<img src="0-live/03-home.png" width="240" alt="03-home" title="03-home">
<img src="0-live/04-role-picker.png" width="240" alt="04-role-picker" title="04-role-picker">
<img src="0-live/05-tenant.png" width="240" alt="05-tenant" title="05-tenant">
<img src="0-live/06-host.png" width="240" alt="06-host" title="06-host">
<img src="0-live/07-broker.png" width="240" alt="07-broker" title="07-broker">
</p>

## 1. Splash, Google sign-up, Home, role picker

[PR 59](https://github.com/dippaun/homizi-app/pull/59)

<p>
<img src="1-splash-home/01-splash-start.png" width="240" alt="01-splash-start" title="01-splash-start">
<img src="1-splash-home/02-splash-morph.png" width="240" alt="02-splash-morph" title="02-splash-morph">
<img src="1-splash-home/03-splash-logo.png" width="240" alt="03-splash-logo" title="03-splash-logo">
<img src="1-splash-home/04-registration.png" width="240" alt="04-registration" title="04-registration">
<img src="1-splash-home/05-home.png" width="240" alt="05-home" title="05-home">
<img src="1-splash-home/06-create-profile.png" width="240" alt="06-create-profile" title="06-create-profile">
</p>

## 2. Tenant flow

[PR 58](https://github.com/dippaun/homizi-app/pull/58)

<p>
<img src="2-tenant/01-intro.png" width="240" alt="01-intro" title="01-intro">
<img src="2-tenant/02-priorities.png" width="240" alt="02-priorities" title="02-priorities">
<img src="2-tenant/03-host-preferences.png" width="240" alt="03-host-preferences" title="03-host-preferences">
<img src="2-tenant/04-how-matching-works.png" width="240" alt="04-how-matching-works" title="04-how-matching-works">
<img src="2-tenant/05-match-results.png" width="240" alt="05-match-results" title="05-match-results">
<img src="2-tenant/06-match-results-roomies.png" width="240" alt="06-match-results-roomies" title="06-match-results-roomies">
<img src="2-tenant/07-score-explained.png" width="240" alt="07-score-explained" title="07-score-explained">
<img src="2-tenant/08-colour-codes.png" width="240" alt="08-colour-codes" title="08-colour-codes">
<img src="2-tenant/09-happier.png" width="240" alt="09-happier" title="09-happier">
<img src="2-tenant/10-journey.png" width="240" alt="10-journey" title="10-journey">
<img src="2-tenant/11-rank.png" width="240" alt="11-rank" title="11-rank">
<img src="2-tenant/12-browse.png" width="240" alt="12-browse" title="12-browse">
<img src="2-tenant/13-swipe.png" width="240" alt="13-swipe" title="13-swipe">
<img src="2-tenant/14-detail.png" width="240" alt="14-detail" title="14-detail">
<img src="2-tenant/15-its-a-match.png" width="240" alt="15-its-a-match" title="15-its-a-match">
<img src="2-tenant/16-chat.png" width="240" alt="16-chat" title="16-chat">
<img src="2-tenant/17-contact.png" width="240" alt="17-contact" title="17-contact">
<img src="2-tenant/18-documents.png" width="240" alt="18-documents" title="18-documents">
<img src="2-tenant/19-book-visit.png" width="240" alt="19-book-visit" title="19-book-visit">
<img src="2-tenant/20-visit-booked.png" width="240" alt="20-visit-booked" title="20-visit-booked">
</p>

## 3. Host flow + listing

[PR 57](https://github.com/dippaun/homizi-app/pull/57)

<p>
<img src="3-host/01-become-a-host.png" width="240" alt="01-become-a-host" title="01-become-a-host">
<img src="3-host/02-choose-category.png" width="240" alt="02-choose-category" title="02-choose-category">
<img src="3-host/03-complete-profile.png" width="240" alt="03-complete-profile" title="03-complete-profile">
<img src="3-host/04-verify-identity.png" width="240" alt="04-verify-identity" title="04-verify-identity">
<img src="3-host/04b-verify-done.png" width="240" alt="04b-verify-done" title="04b-verify-done">
<img src="3-host/05-additional-details.png" width="240" alt="05-additional-details" title="05-additional-details">
<img src="3-host/06-trust-indicators.png" width="240" alt="06-trust-indicators" title="06-trust-indicators">
<img src="3-host/07-category-profiles.png" width="240" alt="07-category-profiles" title="07-category-profiles">
<img src="3-host/08-responsibility.png" width="240" alt="08-responsibility" title="08-responsibility">
<img src="3-host/09-host-confirmed.png" width="240" alt="09-host-confirmed" title="09-host-confirmed">
<img src="3-host/10-list-intro.png" width="240" alt="10-list-intro" title="10-list-intro">
<img src="3-host/11-start-listing.png" width="240" alt="11-start-listing" title="11-start-listing">
<img src="3-host/12-location.png" width="240" alt="12-location" title="12-location">
<img src="3-host/13-nearby.png" width="240" alt="13-nearby" title="13-nearby">
<img src="3-host/14-living.png" width="240" alt="14-living" title="14-living">
<img src="3-host/15-house-rules.png" width="240" alt="15-house-rules" title="15-house-rules">
<img src="3-host/16-services.png" width="240" alt="16-services" title="16-services">
<img src="3-host/17-rent.png" width="240" alt="17-rent" title="17-rent">
<img src="3-host/18-photos.png" width="240" alt="18-photos" title="18-photos">
<img src="3-host/19-review.png" width="240" alt="19-review" title="19-review">
<img src="3-host/20-published.png" width="240" alt="20-published" title="20-published">
</p>

## 4. Broker flow

[PR 60](https://github.com/dippaun/homizi-app/pull/60)

<p>
<img src="4-broker/01-profile.png" width="240" alt="01-profile" title="01-profile">
<img src="4-broker/02-verify.png" width="240" alt="02-verify" title="02-verify">
<img src="4-broker/03-verify-checked.png" width="240" alt="03-verify-checked" title="03-verify-checked">
<img src="4-broker/04-trust-badge.png" width="240" alt="04-trust-badge" title="04-trust-badge">
<img src="4-broker/05-onboarding-confirmation.png" width="240" alt="05-onboarding-confirmation" title="05-onboarding-confirmation">
<img src="4-broker/06-listing-intro.png" width="240" alt="06-listing-intro" title="06-listing-intro">
<img src="4-broker/07-start-listing.png" width="240" alt="07-start-listing" title="07-start-listing">
<img src="4-broker/08-location.png" width="240" alt="08-location" title="08-location">
<img src="4-broker/09-nearby.png" width="240" alt="09-nearby" title="09-nearby">
<img src="4-broker/10-living.png" width="240" alt="10-living" title="10-living">
<img src="4-broker/11-rules.png" width="240" alt="11-rules" title="11-rules">
<img src="4-broker/12-services.png" width="240" alt="12-services" title="12-services">
<img src="4-broker/13-rent.png" width="240" alt="13-rent" title="13-rent">
<img src="4-broker/14-rent-authorisation.png" width="240" alt="14-rent-authorisation" title="14-rent-authorisation">
<img src="4-broker/15-photos.png" width="240" alt="15-photos" title="15-photos">
<img src="4-broker/16-review.png" width="240" alt="16-review" title="16-review">
<img src="4-broker/17-published.png" width="240" alt="17-published" title="17-published">
<img src="4-broker/18-desk.png" width="240" alt="18-desk" title="18-desk">
<img src="4-broker/19-confirmation.png" width="240" alt="19-confirmation" title="19-confirmation">
</p>

## 5. Profile pages (tenant, owner, broker, roomie)

[PR 61](https://github.com/dippaun/homizi-app/pull/61) (not merged yet)

<p>
<img src="5-profiles/1-tenant-top.png" width="240" alt="1-tenant-top" title="1-tenant-top">
<img src="5-profiles/2-tenant-full.png" width="240" alt="2-tenant-full" title="2-tenant-full">
<img src="5-profiles/3-owner-top.png" width="240" alt="3-owner-top" title="3-owner-top">
<img src="5-profiles/4-owner-full.png" width="240" alt="4-owner-full" title="4-owner-full">
<img src="5-profiles/5-broker-top.png" width="240" alt="5-broker-top" title="5-broker-top">
<img src="5-profiles/6-broker-full.png" width="240" alt="6-broker-full" title="6-broker-full">
<img src="5-profiles/7-roomie-top.png" width="240" alt="7-roomie-top" title="7-roomie-top">
<img src="5-profiles/8-roomie-full.png" width="240" alt="8-roomie-full" title="8-roomie-full">
</p>

