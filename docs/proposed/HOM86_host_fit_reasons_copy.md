# HOM-86: reasons an owner sees for a seeker (before / after copy)

Draft for Deep's approval. Nothing here is live. The score, band and ordering
stay exactly as the rules engine returns them (`seeker_fit_for_host`); only the
words are new, built in Dart from the factors returned by
`seeker_fit_reasons_for_host` (same pattern as `fit_reason.dart`, PR #378).

**Before:** every owner surface shows only "82% Great match" (and, on the
preview screen, a few Dart-side labels that do not come from the engine).
**After:** the lines below, one per factor, strongest first.

Voice: the owner is "you / your"; the seeker is "they". "Must-have" is used
only for the owner's own rules (household, and pets / non-veg when the owner
said no). The seeker's own must-haves are never named.

| Factor | State | Owner sees (after) | Not shown |
|---|---|---|---|
| budget | full | Budget fits your rent | their figures |
| budget | partial | Budget is just under your rent | how far under |
| budget | miss | Budget is well under your rent | their figures |
| location | full | Wants {locality}, where your home is | their other areas |
| location | partial | Same city, but not looking in {locality} | their areas |
| location | miss / other city | Searching in another city | their city |
| commute | full | Your home is within their commute limit | minutes, office |
| commute | partial | A little past their commute limit | minutes, office |
| commute | miss | Too far from their office | office, minutes |
| move_in | full | Moving in {Mon YYYY}, when you're free | exact day, flexibility |
| move_in | partial / miss | Wants to move in {Mon YYYY}, your home frees up later | exact day |
| property_type | full | Looking for a home like yours | |
| property_type | miss | Looking for something other than {a flat} | |
| bhk | full | Wants a {2 BHK}, like yours | |
| bhk | partial | Your home is a room bigger / smaller than they asked | |
| furnishing | full | Wants {semi-furnished}, like yours | |
| furnishing | partial / miss | Wants {unfurnished}, your home is {furnished} | |
| food | full, host said no non-veg | Vegetarian, as you prefer | |
| food | full, otherwise | Vegetarian, no food clash / Eats non-veg, which you allow | |
| food | miss, host said no non-veg | Misses your must-have: no non-veg | |
| food | miss, host never said | Eats non-veg, your listing doesn't say it's allowed | |
| pets | full, no pet | No pets | |
| pets | full, has pet | Has a {dog}, which your home allows | |
| pets | miss, host said no pets | Misses your must-have: no pets | |
| household | full | A {couple}, as you prefer {families} | |
| household | miss | Misses your must-have: {bachelors only} | |
| amenities | full / partial / miss | Your home has all / {2} of the {4} / none of the amenities they want | their list |
| parking | full | Wants {bike} parking, you have it | |
| parking | miss | Wants a {car} spot, your home has {bike} only | |
| any | gap, seeker side | Left out: they haven't answered this | |
| any | gap, home side | Left out: your listing doesn't say | |
| any | gap, both | Left out: neither of you has answered | |
| verified | any | (not shown) | their priorities |

Wording is final only after Deep's yes.
