# Home fit (flat_fit) and deck order (deck_rank)

How HOMIZI scores how well a home fits a tenant, and how the home deck is
ordered. The SQL is the only scorer: `private.flat_fit_as(tenant, homes)`
(latest: `supabase/migrations/20261223130000_match_accuracy_engine.sql`),
wrapped by `public.flat_fit(homes)` for the signed-in tenant. The app
(`lib/features/fit`: `watchListingFit`, `FitResult`, `FitFactor`) only shows
what the server returns.

## Factors

Each factor gives a credit from 0 to 1, or `null` when either side has not
answered (a "gap"). A gap is left out of the score: it is neither a match nor
a miss, and its weight leaves the denominator.

| Factor | Tenant answer | Home answer | Credit |
|---|---|---|---|
| budget | `budget_max_inr` (min unused) | rent + maintenance | at or under max 1; up to 10% over 0.5; up to 20% over 0.2; else 0. No max: gap |
| location | `preferred_localities` | locality, city | picked area 1; same city 0.4 (city read with `private.city_key`: search city, else account city); else 0. No areas: gap |
| commute | primary office pin + max minutes + mode | approx pin | straight line x1.3 at the mode's speed + 5 min. Within max 1; up to 15 min over 0.5; else 0. Either pin missing: gap |
| move_in | `move_in_date`, flexibility (exact 0, 15, 30, flexible 60, default 7 days) | `available_from` | a date already past counts as today (India time). Lateness within the window 1; up to 15 days more 0.5; else 0. Earlier is fine. Either date missing: gap |
| property_type | `looking_for` | type, bedroom privacy | whole home: apartment, house, villa, studio. Private room: a room post answered "private". Shared room: `shared_room`, or a room post answered "shared". PG: pg. Flatmate: any room post. A room post that never answered privacy is a gap for a room seeker |
| bhk | `bhk_preference` | bedrooms (whole homes only) | exact 1; one bigger 0.75; one smaller 0.4; else 0 |
| furnishing | `furnishing_preference` | furnishing | exact or more furnished 1 (unfurnished-only seeker offered furniture 0.75); one step less 0.5; else 0 |
| food | lifestyle food | `non_veg_allowed` | non-veg eater needs non-veg allowed (else 0); everyone else 1 |
| pets | pets | `pets_allowed` | a pet owner needs pets allowed (else 0); no pet 1 |
| household (gender, couples, families) | `household_type`, gender | `preferred_tenants` | family homes take couples and families; bachelor homes take singles and friend groups; women-only takes a woman single or group. Women-only and gender not given: gap. "Any" or none: gap. **Always a must-have** |
| amenities | `wanted_amenities` | `amenity:*` features | share of wanted amenities present ("Power backup" = `power_backup`). Home listed none: gap |
| parking | parking pref | wizard parking | exact 1; car spot takes a bike; both-wanted with car 0.6, bike 0.3; "none" wanted: gap |
| verified | only if ranked | listing verified | 1 or 0 |

## Weights

`private.fit_weight(ranked, key)`: the tenant's ranked list
(`match_preferences`, side `tenant`) gives 26, 22, 18, 14, 10, 6, then 4 for
every later rank. An unranked factor weighs 3. With no ranking saved the
default order is budget, location, commute, move_in, property_type,
furnishing, bhk, food, pets. Each weight is multiplied by the learned
multiplier (0.6 to 1.4, from the tenant's own likes and passes).

Weights do not need to add up to 100: the score is a weighted mean over the
factors that were answered.

## Score

```
score = round(100 * sum(weight * credit) / sum(weight))   -- answered factors only
```

`round` is numeric half-up (85.5 -> 86). No integer division anywhere.

- **Must-have**: a factor in `must_have` (and household, always) with credit
  under 0.5 caps the score at 49 and sets band `misses_must`. Exactly half
  credit (for example a home exactly 10% over a must-have budget) is not a miss.
- **Bands**: 85+ great, 70+ good, 50+ partial, else low.
- **Not enough answers**: fewer than three answered factors and no must-have
  clash gives `score = null`, band `unknown`; the app shows "Not enough
  answers", never 0% and never a confident 100% from one factor.
- **Estimated** (`~` in the app): less than 70% of the possible weight was
  answered, or the office pin is approximate.
- **City gate** (`public.flat_fit`): a home in another city than the tenant's
  search city (else account city) is 0%, band low.

## Deck order

`public.deck_rank('listing', ids)` orders homes by the same % the card shows:

```
rank_key = (score + 1) * 10^7 + two_way * 10^4 + round(100 * learned_rank_weight) * 10 + activity
```

1. flat_fit score (the card %), higher first. No % comes after every scored home.
2. Tie-breaker: two-way fit, `least(score, home-side fit)` where the home side
   is the weighted credit of food, pets and household.
3. Tie-breaker: learned rank weight from likes and passes (0.5 to 1.5).
4. Tie-breaker: host active today (2), this week (1).
5. Last: the app keeps its incoming order (`applyDeckOrder`).

The flatmate and seeker branches of deck_rank are unchanged.

## Where the % and reasons show

All read `watchListingFit` (one `flat_fit` call per home, batched):
the card badge, the listing page water score, "Why it fits you"
(`why_it_fits_card.dart`: factors with state full/partial, then misses) and
the house-rule "Fits you / Partly fits / Clashes" lines
(`listingRuleCards`: the pets, food and household factors of the same
result). A rule text about women, girls, families, bachelors or couples maps
to the household factor. `listingScorerProvider` no longer scores on the
device. Saving the tenant profile bumps `fitEpochProvider`, so every % is
asked again after the tenant edits their answers. `daily_picks.score` is
stored but never shown; the Today's pick card reads the live flat_fit.

## Known limits (owner to decide)

- `pets_allowed` and `non_veg_allowed` are `not null default false`, so a
  home that never answered looks like "no". A nullable column would let
  these become gaps.
- `budget_min_inr` is not scored: a cheaper home is never marked down
  (Deep, 13 Dec).
