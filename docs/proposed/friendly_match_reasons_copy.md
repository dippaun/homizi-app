# HOM-83: friendlier match reasons (before / after)

Branch `hom83-friendly-match-reasons`. Draft copy for Deep to approve. Nothing applied, merged or deployed.

**Where the text lives.** The three SQL functions (`flat_fit`, `flatmate_fit`, `seeker_fit_for_host`) and their helpers (`flat_fit_as`, `mate_direction`, `fit_result`) return **no sentences**. They return score, band, estimated, misses_must and per-factor values (`key`, `mine`, `theirs`, `credit`, `state`, `must`, `inferred`, `weight`). Every reason string is built in Dart. So the change is Dart-only: no SQL migration, scores and weights untouched. The new strings are templates filled with those returned values (the ₹ gap, the locality, the minutes, the habit itself). No AI model, no Dart scoring.

New file: `lib/features/fit/fit_reason.dart`. Wired into `FactorRow` (listing "Why this matches?", "Why this match" sheet, Find-a-roomie match), the must-have summary line, the roommate "both said yes" screen.

## 1. Before / after, by reason type

"Before" is what the row showed: two lines, `You want <mine>` and `They have <theirs>`. "After" is one line.

### Homes (flat_fit)

| Reason type | Before (example) | After (example) | Template |
|---|---|---|---|
| Budget, fits | You want Not answered, ₹25,000 / They have ₹14,500 | Fits your budget with ₹10,500 to spare | `Fits your budget with {₹ spare} to spare` (spare ≥ 10% of max) |
| Budget, tight | You want ₹25,000 / They have ₹24,000 | Just within your budget | spare under 10% |
| Budget, exact | … / They have ₹25,000 | Right on your budget | |
| Budget, slightly over | … / They have ₹26,000 | Just ₹1,000 over your budget | partial |
| Budget, over | … / They have ₹31,000 | ₹6,000 over your budget | miss |
| Area, picked | You want Kothrud / They have Kothrud | Right in Kothrud, one of your picks | |
| Area, same city | You want Kothrud / They have Baner | In Baner, not one of your picks | partial |
| Area, other city | You want Kothrud / They have Hinjewadi | In Hinjewadi, outside your search city | miss |
| Commute, within | You want 30 min / They have 20 min | About 20 min from your office | |
| Commute, just over | You want 30 min / They have 35 min | Just 5 min over your commute limit | partial (limit + 15) |
| Commute, over | You want 30 min / They have 55 min | 25 min over your commute limit | miss |
| Move-in, on time | You want 2027-01-15 / They have 2026-12-22 | Ready in time for your move-in | |
| Move-in, within flexibility | … / They have 2027-01-22 | Ready 7 days after your move-in date | |
| Move-in, a bit late | … / They have 2027-02-05 | A bit late: ready 21 days after your date | partial |
| Move-in, too late | … / They have 2027-03-15 | Too late: ready 59 days after your date | miss |
| Type of home, ok | You want Entire home / They have Apartment | A flat, just what you're after | |
| Type of home, not | You want Entire home / They have Pg | A PG, not what you're after | |
| Size, exact | You want 2bhk / They have 2 | 2 BHK, the size you asked for | |
| Size, off by one | You want 2bhk / They have 3 | 3 BHK, a room bigger than you asked / 1 BHK, a room smaller than you asked | credit 0.75 / 0.4 |
| Size, far off | You want 2bhk / They have 4 | 4 BHK, you asked for 2 BHK | |
| Furnishing, same | You want Semi furnished / They have Semi furnished | Semi-furnished, just as you asked | |
| Furnishing, more | You want Semi furnished / They have Furnished | Comes furnished, more than you asked for | |
| Furnishing, less | … / They have Unfurnished | Only unfurnished, a step below what you asked | partial |
| Food, non-veg ok | You want Non veg / They have Yes | Non-veg is allowed here | |
| Food, no rule hit | You want Veg / They have Yes | No food rules in your way | |
| Food, not allowed | You want Non veg / They have No | No non-veg allowed here | |
| Pets, welcome | You want Dog / They have Yes | Your dog is welcome here | |
| Pets, no rule hit | You want None / They have No | No pet rules in your way | |
| Pets, not allowed | You want Dog / They have No | No pets allowed, and you have a dog | |
| House rule, ok | You want Single / They have Family, Bachelors | Welcomes bachelors, like you | |
| House rule, not | You want Single / They have Family | Prefers families, and you're single | |
| Amenities | You want Wifi / They have Not answered | Has the Wi-Fi you want · Has all 3 amenities you want · Has 1 of the 2 amenities you want · None of the 2 amenities you want | from credit × count |
| Parking | You want Car / They have Both | Parking for your car · Only bike parking, you wanted car and bike · No parking, you wanted car | |
| Verified | You want Not answered / They have Yes | Verified listing · Not verified yet | |

### Flatmates (flatmate_fit)

| Reason type | Before (example) | After (example) |
|---|---|---|
| Budget, overlap | You want Not answered, ₹50,000 / They have ₹9,000 – ₹14,000 | Budgets overlap at ₹9,000–₹14,000 (or "You can both go up to ₹20,000" when only maximums are set) |
| Budget, apart | … | Budgets ₹3,000 apart |
| Area, shared | You want Kothrud / They have Kothrud | You both want Kothrud |
| Area, different | You want Kothrud / They have Hinjewadi, Baner | Same city, different areas |
| Move-in | You want 2026-12-15 / They have 2026-12-20 | Move-ins just 5 days apart · Move-ins 40 days apart · Same move-in date |
| Gender | You want Men / They have Man | A man, as you wanted · They're a woman, you wanted men |
| Age | You want 18, 24 / They have 25 | Age 24, inside your 18–24 range · Age 25, just outside your 18–24 range |
| Food | You want Veg only / They have Non veg | Veg diet, as you wanted · Eats non-veg, you wanted veg only · Food habits won't clash |
| Smoking | You want Never / They have Occasional | Doesn't smoke · Smokes occasionally, you wanted none |
| Drinking | You want Occasional ok / They have No | Doesn't drink · Drinks, you're fine with occasional |
| Pets | You want No pets / They have None | No pets, as you wanted · Has a pet, you wanted none · Has a pet, which you're fine with |
| Sleep | You want Early riser / They have Early riser | An early riser, as you wanted · **You're both early risers** (when the answer is "Based on your own habits") · A flexible sleeper, you wanted an early riser |
| Guests | You want Occasionally / They have Rarely | Rarely has guests, which suits you · You both have guests now and then · Often has guests, you wanted rarely |
| Tidiness | You want 5 / 5 / They have 4 / 5 | Tidiness 4/5, just under your 5/5 bar · Tidiness 5/5, meets your 5/5 bar |
| Works from | You want Office / They have Never | Works from the office, as you wanted · Works hybrid, you wanted the office · You both work from home |
| Cooking | You want Cook together / They have Shared | Cooking styles don't clash · They'd rather not cook together |
| Language | You want English, Hindi / They have Marathi, Hindi, English | You both speak Hindi and English · No shared language listed |

### Host view (seeker_fit_for_host)

| Before | After |
|---|---|
| The function returns only score, band, estimated, misses_must, listing_id, listing_title. No reasons are shown to the host today (the host deck passes `reasons: const []`). | **No change possible without new data.** To show a host "Budget fits your ₹18,000 rent" the function would have to return factors. That is a new SQL return shape and a privacy decision on which seeker facts a host may see. Not included. |

### Notes, labels and states (all views)

| Type | Before | After |
|---|---|---|
| Must-have miss (summary under badge / sheet) | Misses a must-have | **Misses a must-have: no pets allowed** · Misses a must-have: ₹5,000 over budget · Misses a must-have: prefers families · Misses a must-have: you wanted men (badge pill itself stays "Misses a must-have") |
| Must-have pill on a row | Must-have | Must-have (unchanged) |
| Based on your own habits (inferred) | Assumed: like you | Based on your own habits, as you left this open |
| Estimate | ~82% only, no words | ~82% plus, in the sheet: A rough number for now: not everything could be compared yet. |
| Learned, up | Counts more from your likes | Counts extra, going by your likes |
| Learned, down | Counts less | Counts a bit less, going by your likes and passes |
| "What Homizi learned" row | Budget · counts 1.3× · from 8 likes and passes | Budget counts 30% more · from 8 likes and passes |
| Not answered, you | You want Not answered (and "Not answered" on the right) | Left out: you haven't answered this (right side: Not counted) |
| Not answered, them | They have Not answered | Left out: this home doesn't say · Left out: they haven't answered this |
| Both blank | Not answered / Not answered | Left out: no answer on either side |
| You said "any" | You want Any | Left out: you said any works |
| Commute can't be worked out | You want 30 min / They have Not answered | Left out: couldn't work out the commute |
| Verified not ranked | You want Not answered | Left out: not one of your priorities |
| Parking not needed | You want None | Left out: you don't need parking |
| Flatmate sheet privacy line | Showing what you asked for. Their wishes stay private. | Based on what you asked for. Their own wishes stay private. |
| Roommate "both said yes" sub-line | You match because of the answers you each gave once. | Here's what lines up between you two. |
| Roommate "both said yes" rows | Label only, with a "Same" pill (e.g. Budget, Sleep) | The reason line (e.g. You're both early risers) with a "Fits" pill |

## 2. Real data from your database (read-only SELECT, 15 Dec 2026)

Homes: `private.flat_fit_as` for qa+t65ten@homizi.in against published Pune homes (the same function `flat_fit` calls; `flat_fit` itself needs a signed-in session). Flatmates: `private.mate_direction` for qa+t65fm (the function `flatmate_fit` calls). Rows below are the answered factors only. Full dumps: `live_home_fit.json`, `live_flatmate_fit.json`, `dump.txt` in this folder.

#### Home 1 · 1BHK flat in Kothrud, ₹14,500 incl. maintenance (qa+t65ten): ~49%

Band line before: `Misses a must-have` → after: `Misses a must-have: prefers families`

| Factor | Before | After |
|---|---|---|
| location (must) · full | You want Kothrud · They have Kothrud | Right in Kothrud, one of your picks |
| property_type · full | You want Entire home · They have Apartment | A flat, just what you're after |
| move_in · full | You want 2027-01-15 · They have 2026-12-22 | Ready in time for your move-in |
| furnishing · full | You want Semi furnished · They have Semi furnished | Semi-furnished, just as you asked |
| amenities · full | You want Wifi · They have Not answered | Has the Wi-Fi you want |
| budget · full | You want Not answered, ₹25,000 · They have ₹14,500 | Fits your budget with ₹10,500 to spare |
| food · full | You want Veg · They have Yes | No food rules in your way |
| household (must) · miss | You want Single · They have Family | Prefers families, and you're single |
| pets · full | You want None · They have No | No pet rules in your way |

4 more rows were gaps (left out of the score). Before they read "They have Not answered"; now: "Left out: this home doesn't say", "Left out: couldn't work out the commute" or "Left out: not one of your priorities".

#### Home 2 · 2BHK in Baner, ₹26,000 (qa+t65ten): ~49%

Band line before: `Misses a must-have` → after: `Misses a must-have: not in your picked areas`

| Factor | Before | After |
|---|---|---|
| location (must) · partial | You want Kothrud · They have Baner | In Baner, not one of your picks |
| property_type · full | You want Entire home · They have Apartment | A flat, just what you're after |
| move_in · full | You want 2027-01-15 · They have 2026-12-15 | Ready in time for your move-in |
| furnishing · full | You want Semi furnished · They have Semi furnished | Semi-furnished, just as you asked |
| amenities · full | You want Wifi · They have Not answered | Has the Wi-Fi you want |
| budget · partial | You want Not answered, ₹25,000 · They have ₹26,000 | Just ₹1,000 over your budget |
| food · full | You want Veg · They have Yes | No food rules in your way |
| household (must) · full | You want Single · They have Family, Bachelors | Welcomes bachelors, like you |
| pets · full | You want None · They have No | No pet rules in your way |

4 more rows were gaps (left out of the score). Before they read "They have Not answered"; now: "Left out: this home doesn't say", "Left out: couldn't work out the commute" or "Left out: not one of your priorities".

#### Home 3 · Flat in Kothrud, ₹25,000 (qa+t65ten): ~100%

Band line: unchanged, `Great match`

| Factor | Before | After |
|---|---|---|
| location (must) · full | You want Kothrud · They have Kothrud | Right in Kothrud, one of your picks |
| property_type · full | You want Entire home · They have Apartment | A flat, just what you're after |
| furnishing · full | You want Semi furnished · They have Furnished | Comes furnished, more than you asked for |
| budget · full | You want Not answered, ₹25,000 · They have ₹25,000 | Right on your budget |
| food · full | You want Veg · They have Yes | No food rules in your way |
| pets · full | You want None · They have Yes | No pet rules in your way |

7 more rows were gaps (left out of the score). Before they read "They have Not answered"; now: "Left out: this home doesn't say", "Left out: couldn't work out the commute" or "Left out: not one of your priorities".

#### Person 1 · flatmate cb67e804 (qa+t65fm): 79%

Band line: unchanged, `Good match`

| Factor | Before | After |
|---|---|---|
| flatmate_gender (must) · full | You want Men · They have Man | A man, as you wanted |
| age · full | You want 18, 24 · They have 24 | Age 24, inside your 18–24 range |
| food · miss | You want Veg only · They have Non veg | Eats non-veg, you wanted veg only |
| drinking · full | You want Occasional ok · They have No | Doesn't drink |
| sleep · partial | You want Early riser · They have Flexible | A flexible sleeper, you wanted an early riser |
| cleanliness · partial | You want 5; 5 / They have 4 / 5 | Tidiness 4/5, just under your 5/5 bar |
| budget · full | You want Not answered, ₹50,000 · They have ₹9,000 – ₹14,000 | Budgets overlap at ₹9,000–₹14,000 |
| guests · full | You want Occasionally · They have Rarely | Rarely has guests, which suits you |
| location · partial | You want Kothrud · They have Hinjewadi, Baner | Same city, different areas |
| move_in · full | You want 2026-12-15 · They have 2026-12-20 | Move-ins just 5 days apart |
| pets · full | You want No pets · They have None | No pets, as you wanted |
| work_style · full | You want Office · They have Never | Works from the office, as you wanted |
| cooking · full | You want Cook together · They have Shared | Cooking styles don't clash |
| language · full | You want English, Hindi · They have Marathi, Hindi, English | You both speak Hindi and English |

1 more row was a gap (smoking). Before: "You want Any / They have No". Now: "Left out: you said any works".

#### Person 2 · flatmate 804c9e55 (qa+t65fm): 49%

Band line before: `Misses a must-have` → after: `Misses a must-have: you wanted men`

| Factor | Before | After |
|---|---|---|
| flatmate_gender (must) · miss | You want Men · They have Woman | They're a woman, you wanted men |
| age · partial | You want 18, 24 · They have 26 | Age 26, just outside your 18–24 range |
| food · full | You want Veg only · They have Veg | Veg diet, as you wanted |
| drinking · full | You want Occasional ok · They have No | Doesn't drink |
| sleep · full | You want Early riser · They have Early riser | An early riser, as you wanted |
| cleanliness · partial | You want 5; 5 / They have 4 / 5 | Tidiness 4/5, just under your 5/5 bar |
| budget · full | You want Not answered, ₹50,000 · They have Not answered, ₹20,000 | You can both go up to ₹20,000 |
| guests · full | You want Occasionally · They have Occasionally | Has guests now and then, as you wanted |
| location · full | You want Kothrud · They have Kothrud | You both want Kothrud |
| move_in · partial | You want 2026-12-15 · They have 2027-01-20 | Move-ins 36 days apart |
| pets · full | You want No pets · They have None | No pets, as you wanted |
| work_style · partial | You want Office · They have Hybrid | Works hybrid, you wanted the office |
| cooking · full | You want Cook together · They have Cook myself | Cooking styles don't clash |
| language · full | You want English, Hindi · They have English, Hindi | You both speak English and Hindi |

1 more row was a gap (smoking). Before: "You want Any / They have No". Now: "Left out: you said any works".



## 3. What cannot be friendlier without new data

- **Host view**: `seeker_fit_for_host` returns no factors, so the host sees a percent and a band only.
- **Flatmate: their side**: `flatmate_fit` returns only your side's factors, by design (their wishes stay private), so reasons can say what *they* are, never what *they* want.
- **Home details the home never gave** (BHK, move-in date, amenities, household rule): these rows are left out, so the line says "this home doesn't say". The engine does not say whether the host skipped the question or it does not apply.
- **Commute gap**: the engine returns null when the office or the home has no coordinates, with no cause, so the line says "couldn't work out the commute".
- **Estimate note**: `estimated` is true for several different causes (under 70% of weight answered, an office with no map place, one side unscored) and the engine does not say which, so the note is generic.
- **Home commute is straight-line**, not road distance. "About 20 min" keeps the word "about".
- **Cooking**: the engine only separates "prefers not to cook together" from everything else, so the happy case is the neutral "Cooking styles don't clash".
- **Found while checking**: the old row for a budget with only a maximum read "You want Not answered, ₹25,000". The new line avoids it; the old fallback text for unknown factor keys still has that bug.
