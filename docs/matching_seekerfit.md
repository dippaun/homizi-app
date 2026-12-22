# Seeker fit for owners, PG owners and brokers

The % a host (owner, PG owner or broker) sees for a seeker.

## One number, both ways

The host-side score is **the seeker's own `flat_fit` for that home**:
`seeker_fit_for_host`, `seeker_fit_by_home_for_host` and
`seeker_fit_reasons_for_host` all call `private.flat_fit_as(seeker, home)`, the
engine behind `public.flat_fit`. So for a seeker S and a home H:

    flat_fit(H) as S  ==  seeker_fit_by_home_for_host(S) row for H  (as H's owner)

This is intended: HOMIZI shows one "match" number per (seeker, home). The host
reads it as "fits your home", the seeker as "fits you"; it is the same score
with the same factors. The only difference is what each side may *read* in the
reasons (`private.host_safe_factors`: no budget figures, areas, commute,
office, exact move-in day, exact weights, must flags or the seeker's gender).
pgTAP S72 checks the equality on five hand-computed homes.

`public.flat_fit` adds one wrapper rule (another city than the seeker's search
city = 0%). The host side never scores such homes at all (it only scores homes
in the seeker's city, `private.city_key` on both sides), so the wrapper never
makes the two differ.

## Which home

| Function | Rows | Used by |
|---|---|---|
| `seeker_fit_by_home_for_host(ids)` | one per seeker and per published home of the caller in the seeker's city, with owner-safe factors | owner seeker lists with a selected home (`liveFitFor`), chat header for a chat about a specific home (`seekerHomeFitProvider`) |
| `seeker_fit_for_host(ids)` | the best of those rows (score desc, nulls last, home id) | |
| `seeker_fit_reasons_for_host(ids)` | `seeker_fit_for_host` + factors | best-home badges: chat with no home, PG seekers, broker leads, host deck, profile |

The best by-home row is always `seeker_fit_for_host`'s row (same order, same
gate). PG owners and brokers go through the same functions; a PG owner's list
shows the best of their PGs.

Gate (all three): signed in; the seeker has an active tenant role
(`tenant_brief`), is not hidden from hosts, is not blocked either way, has an
active account; the home is the caller's, published, and in the seeker's city
(`private.seeker_city_key`: search city, else profile city).

## The model (`private.flat_fit_as`)

Each factor gives a credit 0..1, or **null = unknown** (left out of the
denominator). Score = round(100 × Σ weight·credit / Σ weight over answered
factors). No answered factor → score null, band `unknown` (the app shows no %).

Weights come from the **seeker's** ranking (`match_preferences.ranked`, default
budget, location, commute, move_in, property_type, furnishing, bhk, food,
pets): rank 1 = 26, then −4 per rank, minimum 4; unranked = 3. Each is
multiplied by the seeker's learned multiplier (0.6–1.4, default 1). Weights
are relative, so they need not add up to 100.

| Factor | Seeker side | Home side | Credit |
|---|---|---|---|
| budget | max budget | rent + maintenance | ≤ max 1; ≤ +10% 0.5; ≤ +20% 0.2; else 0; no max = unknown |
| location | preferred areas | locality, city | area match 1; same city 0.4; else 0 |
| commute | primary office, max minutes | approx. location | ≤ max 1; ≤ max+15 0.5; else 0; no coordinates = unknown |
| move_in | date + flexibility (exact 0, 15, 30, flexible 60, else 7 days) | available_from | within 1; within +15 0.5; else 0; either blank = unknown |
| property_type | looking_for | type, bedroom privacy | match 1; room with privacy unanswered = unknown; else 0 |
| bhk | BHK wanted | bedrooms (whole homes only) | exact 1; one bigger 0.75; one smaller 0.4; else 0 |
| furnishing | wanted | furnishing | exact or more 1 (0.75 if they wanted unfurnished only); one step less 0.5 |
| food | veg / non-veg | non_veg_allowed | only non-veg needs "allowed" |
| pets | pets | pets_allowed | only a pet owner needs "allowed" |
| household (**must**, host rule) | household type, gender | preferred_tenants | family / bachelors / female rules; none or `any` = unknown |
| **gender** (new, **must**, host rule) | gender | "Open for" (`wizard:gender` male/female) or PG gender (`wizard:pg` boys/girls) | match 1; opposite 0; non-binary, undisclosed, blank = unknown; `any` / co-living = no factor |
| **occupation** (new, flexible, host rule) | occupation (self-employed = working) | "Preferred occupation" (`wizard:occupation`) | in the list 1; else 0; homemaker / retired / other / blank = unknown; `any` = no factor |
| amenities | wanted amenities | `amenity:*` features | share present; home answered none = unknown |
| parking | car / bike / both / none | `wizard:parking` | car spot takes a bike; both→car 0.6, both→bike 0.3 |
| verified | only when ranked | listing_verified | 1 / 0 |

**Must-haves**: the seeker's `must_have` keys plus household and gender (host
rules). A must factor with credit < 0.5 caps the score at 49 and sets band
`misses_must`. Bands: ≥85 great, ≥70 good, ≥50 partial, else low.
**Estimated**: answered weight < 70% of all weight, or the office has no
place id.

Scores are computed live on every call (no cache), so an edit to either side's
answers shows on the next read (S72 step 4).

## Accuracy bugs fixed (20261223150000)

1. House gender and occupation rules were ignored: a man scored 100% on a
   women-only flat or a girls PG; a student scored 100% on a
   "working professionals" home. Now two factors (above).
2. "Why N% fit" could contradict the %: `host_view_factors` used a raw city
   compare on `search_city` only, so seekers with a profile city only (or a
   "City, State" value) got a single "other city" line, which the app treats
   as no score, while the % showed a real number. Now the same city gate as
   the score.
3. Hidden-from-hosts rule in the reasons now matches the score functions.
4. Suspended or deleted accounts were scored for hosts (but never listed).
5. The chat header for a chat about one of an owner's homes that is not the
   seeker's best home showed **no %** (it only knew the best home). It now
   reads that home's row from `seeker_fit_by_home_for_host`
   (`lib/features/chat/chat_fit.dart`, `seekerHomeFitProvider`).

## Known engine items (shared with the flat_fit / engine owners)

- `flat_fit_as` reads `coalesce(m.ranked, '{}')`: a saved preference row with an
  empty ranking gives every factor weight 3 instead of the default order.
- No answered factor: the host side returns score null (band `unknown`, no %),
  but the `public.flat_fit` wrapper turns a null score into 0 / `low` for the
  seeker. The only case where the two sides differ; the fix belongs in
  `public.flat_fit` (flat_fit owner).
- Too little data: a score is shown as soon as one factor is answered (marked
  `estimated`); a minimum-answers rule would belong in `private.fit_result`.
- House rules on PGs beyond gender (curfew, visitors, meals) and sharing
  (single / double / triple vs the seeker's room type) are not scored.
- The house-rule factors are added by patching `flat_fit_as` in place, so a
  later `create or replace` of `flat_fit_as` must keep the
  `fx := ... || private.house_rule_factors(me, p.id, rk);` line before
  `r := private.fit_result(...)` (S72 fails if it is lost).
- The rules-engine node tests (`supabase/tests/rules-engine`) run on their own
  older copy of the schema, not these migrations, so they were not extended.
