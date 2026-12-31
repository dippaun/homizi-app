# Flatmate fit: the scoring model (flatmate to flatmate)

Owner: match-accuracy "flatfit" (23 Dec 2026).
Server code: `private.mate_direction`, `public.flatmate_fit` and
`public.flatmate_habit_compare`. The latest definitions are in
`supabase/migrations/20261223140000_match_accuracy_flatfit.sql`.
Tests: `supabase/tests/S71_flatfit.sql` (pgTAP) and
`supabase/tests/rules-engine/test-matching/flatfit.test.mjs` (node). Both
check the same hand-computed fixtures.

## 1. One score per pair, and it is symmetric

`flatmate_fit(ids)` returns one row per person for the signed-in viewer:
`score`, `band`, `estimated`, `misses_must`, `my_side`, `their_side` and
`factors`.

- **One direction** (`mate_direction(a, b)`) scores A's *wants* against B's
  *own answers*.
- **The shown score** is `round(sqrt(my_side × their_side))`, the geometric
  mean of the two directions. If one direction has no score, the other one
  is used and the result is marked `estimated`.
- If **either** direction misses a must-have, the score is capped at **49**.
- **Symmetric: yes.** A sees exactly the same % for B as B sees for A. Only
  `my_side` and `their_side` swap. `factors` are always the *viewer's*
  direction (my wants against their answers), so the other person's wants
  stay private. Checked in both test files.
- The deck order (`deck_rank`, which uses `private.mutual_fit` =
  `least(a→b, b→a)`) is order only. It never shows a number.

## 2. Factors

Each factor gives a credit from 0 to 1. A credit of `null` means unknown:
the factor is dropped from the denominator, so it neither helps nor hurts.

| Factor key | A's want (`role_tenant_flatmate_wants`, unless noted) | B's answer | Credit |
|---|---|---|---|
| `budget` | A's budget (`role_tenant`) | B's budget | ranges overlap: 1 · gap ≤ 15% of A's max: 0.5 · else 0. Min = max is a valid range; a missing min counts as 0; a missing max is unknown |
| `location` (areas) | A's city + areas | B's city + areas | different city: 0 · same city and an area in common (case-insensitive): 1 · same city, no common area: 0.6 · no areas on either side: unknown |
| `move_in` | A's move-in date | B's move-in date | a date in the past counts as today (India date); ≤ 15 days apart: 1 · ≤ 45: 0.5 · else 0 |
| `flatmate_gender` | women / men / same | B's gender | matches: 1 · else 0. **Always a must-have** when set. "Same as me" with no own gender, or B undisclosed: unknown |
| `age` | age range | B's age from date of birth | inside: 1 · within 3 years: 0.5 · else 0 |
| `food` | veg_only / eggetarian_ok | B's food | veg_only: veg or vegan 1, eggetarian 0.3, else 0 · eggetarian_ok: veg, vegan or eggetarian 1, else 0 |
| `smoking` | never / outside_only | B smokes | never: no 1, occasional 0.3, yes 0 · outside_only: no 1, occasional 0.7, yes 0.4 |
| `drinking` | never / occasional_ok | B drinks | never: no 1, occasional 0.3, yes 0 · occasional_ok: yes 0.5, else 1 |
| `pets` | no_pets / loves_pets | B has a pet (`role_tenant.pets`) | no_pets: none 1, has 0 · loves_pets: 1 |
| `sleep` (sleep / wake) | early_riser / night_owl | B's schedule | same: 1 · B flexible: 0.6 · opposite: 0 |
| `guests` | rarely / occasionally | B's guests | rarely: rarely 1, occasionally 0.5, frequently 0 · occasionally: frequently 0.4, else 1 |
| `cleanliness` | minimum 1–5 | B's tidiness 1–5 | at or above: 1 · one below: 0.5 · else 0 |
| `work_style` (work from home) | office / hybrid / home | B's work from home | exact: 1 · either side hybrid: 0.5 · else 0 |
| `cooking` | cook_together / separate | B's cooking | cook_together: prefer_not 0.5, else 1 · separate: 1 |
| `noise` (new) | quiet / balanced / social | B's home noise (`role_tenant_lifestyle.noise_level`) | quiet: quiet 1, balanced 0.5, social 0 · balanced: social 0.5, else 1 · social: 1 |
| `language` | A's languages (`account_identity`) | B's languages | a language in common: 1 · none: 0.3 · either side empty: unknown |

`'any'` (or no row) means "no preference". That factor is not scored.

**Inferred wants.** If A ranked a factor but left it as `'any'`, A's own
habit is used ("someone like me"). Examples: an early riser wants an early
riser, a non-smoker wants outside_only, a veg eater wants eggetarian_ok, and
a quiet home wants quiet. The factor is marked `inferred: true`, and the app
can say "Based on your own habits".

## 3. Weights

- **By rank** (`match_preferences`, side `flatmate`): 1st 26, 2nd 22,
  3rd 18, 4th 14, 5th 10, 6th 6, then 4. A factor the person did not rank
  weighs 3. With no saved ranking, the default order is: budget, location,
  move_in, flatmate_gender, food, smoking, sleep, cleanliness, guests,
  drinking, pets, work_style.
- **Learned multiplier**: 0.6 to 1.4 per factor, from the person's own likes
  and passes (`learned_weights`). It never changes must-haves.
- Weights are **normalised over the answered factors**:
  `score = round(100 × Σ(weight × credit) / Σ weight)`, counting only
  factors whose credit is known. So the weights never need to add up to
  100. Rounding is numeric `round()`, half away from zero, with no integer
  division.

## 4. Must-have and flexible

- Must-haves are the person's `must_have` list, plus a stated gender
  preference.
- A must-have whose credit is **below 0.5** caps that direction at **49**,
  and therefore the pair's score too. The band is `misses_must`.
- Everything else is flexible and only moves the weighted mean.

## 5. Missing answers, and "not enough answers"

- An unanswered or "undisclosed" answer on either side makes the factor
  unknown. It is never counted as a match or a miss.
- **Minimum-data rule.** A pair needs **at least 3 known factors, counted
  across both directions** (A's wants vs B's answers plus B's wants vs A's
  answers) to show a %. With fewer, it has no score. The exception is a
  clear must-have miss, which still shows, capped at 49. Any pair with 3 or
  more known factors **always** gets a score. For example, two people who
  only gave a budget, areas and a move-in date get one (shown as an
  estimate, "~100%"). See S71 and flatfit.test.mjs.
- Each direction (`mate_direction`) always returns its raw score plus
  `answered`, the number of known factors. The deck order
  (`private.mutual_fit`) uses those raw scores.
- **Older flatmates with only a `roommate_profiles` row.** The flatmate
  list shows these people. `flatmate_fit` scores the same people the list
  shows: a `role_tenant` opt-in, or a `roommate_profiles` opt-in
  (discoverable and open to flatmates). A `roommate_profiles` opt-out still
  hides them. Their `roommate_profiles` answers fill whatever the new tables
  lack, after translating the old answer values to the new ones:
  - smoking never/sometimes/regularly → no/occasional/yes
  - sleep early/night → early_riser/night_owl
  - guests rare/sometimes/often → rarely/occasionally/frequently
  - wfh office/home → never/always
  - social → noise
  - pets has → has a pet
  - city, areas, budget, move-in, gender, gender preference, languages and
    age are copied as they are
- Before this change, a deck card with a roommate_profiles-only person
  had no % badge, because flatmate_fit returned no row for them.
- If neither direction has a score, `score` is **null** and `band` is
  `unknown`. The app shows "Not enough answers", never 0%.
- `estimated` is true when under 70% of the possible weight was answered,
  or when only one direction has a score. The app shows "~86%".

## 6. City gating

- Each person's city is `role_tenant.search_city`, or else
  `account_identity.current_city`. They are compared with
  `private.city_key`, so "Pune, Maharashtra" equals "pune".
- If both cities are known and differ, the score is **0%** and the band is
  `low` (the owner's 13 Dec rule). The flatmate list only shows people in
  your own city (19 Dec rule).
- If either city is unknown, the factors decide.
- Blocked pairs, yourself, and people who did not opt in as a flatmate get
  no row.

## 7. Bands

`great` ≥ 85 · `good` ≥ 70 · `partial` ≥ 50 · `low` < 50 · `misses_must` ·
`unknown` (no score).

## 8. Where the number shows (all from `flatmate_fit`)

| Screen | Source |
|---|---|
| Deck card, flatmate home | `flatmateFitProvider` → `watchFlatmateFit` (lib/features/fit) |
| Compatibility sheet, Mutual interest | `flatmateFitProvider` (mutual_interest_screen.dart) |
| Person profile | `flatmateFitProvider` (designed_profile_page.dart) |
| Chats | `chat_fit.dart` → `flatmate_fit` |
| "It's a match" screen ("Why you match") | the `factors` of `flatmate_fit` |
| Flatmate list order | `list_roommate_seekers.score` = `flatmate_fit.score` |

- There is **no server-side cache**. Every read recomputes from the current
  answers (S71 checks that an edited answer changes the next read). On the
  device, `fitEpochProvider` refetches after a like, pass, undo or reset,
  and after saving priorities or flatmate wants.
- `RoommateBreakdownSheet` (compatibility_sheet.dart) is not used, and
  `scoreRoommate` is only used by demo sessions.

## 9. "Same as you" lines

`flatmate_habit_compare(p_user)` compares both people's *own* answers, for
exactly the habits the score reads:

- food, smoking, drinking, sleep, guests
- cleanliness (shown as Tidiness)
- wfh (shown as Work)
- cooking, pets, noise

Each entry also names the score factor it feeds (`factor`). `social`
(introvert or extrovert) is not scored, so it is no longer compared. The
"Why <name> fits" rows come from the same `flatmate_fit.factors`.

## 10. Open items for the owner

- **Noise want row.** The server scores noise, and the app now saves the
  person's own noise answer (requirements board) to `noise_level`. The
  "I want my roommate to be…" board does not have a noise row yet
  (`RoommateAsk.wantOrder`). Until it does, noise counts only through the
  inferred "quiet home wants quiet", or when a noise want is saved.
- **Unchanged rules.** The 0% for another city and the 15% budget tolerance
  are kept as they were.
