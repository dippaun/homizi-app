# HOM-86: what an owner reads about a seeker (copy, v2)

Draft for Deep's approval. Nothing here is live. The score, band and order stay
exactly as the rules engine returns them (`seeker_fit_for_host`). Only the
words are new, built in Dart from `seeker_fit_reasons_for_host` (same pattern
as `fit_reason.dart`, PR #378). There is no wording in the SQL.

**Before:** owners see only "82% Great match".
**After:** one short line per factor, strongest first.

## Tone rules
- The owner is "you / your". The seeker is "they". Short, warm, plain.
- No jargon: no "factor", "credit", "must-have flag", "fit".
- "Rule" is used only for the owner's own rules (household, and pets or
  non-veg when the owner said no). The seeker's own must-haves are never named.
- Never a figure the seeker keeps private: no budget amounts, no minutes from
  their office, no exact move-in day.
- A left-out row shows the grey "Not counted" mark; the line beside it says why,
  in plain words, with no "Left out:" prefix.

## Lines

| Factor | When | Owner reads |
|---|---|---|
| budget | fits | Their budget covers your rent |
| budget | partial, up to 10% short | Their budget is a little short of your rent |
| budget | partial, up to 20% short | Their budget falls short of your rent |
| budget | miss | Their budget is well short of your rent |
| location | fits | Looking in Vastrapur, where your home is |
| location | same city, other areas | Looking in this city, but not in Vastrapur |
| location | other city | Searching in another city |
| commute (only if they show their office) | fits | Close enough to their work |
| commute | partial | A little farther from work than they'd like |
| commute | miss | Farther from work than they'd like |
| move_in | fits | Plans to move in Jan 2027, right when your home is free |
| move_in | partial | Plans to move in Jan 2027, a little before your home is free |
| move_in | miss | Plans to move in Jan 2027, well before your home is free |
| property_type | fits | Looking for a home like yours |
| property_type | miss | Looking for something other than a flat |
| bhk | fits | Wants a 2 BHK, just like yours |
| bhk | partial, yours bigger | Your home is a little bigger than they asked for |
| bhk | partial, yours smaller | Your home is a little smaller than they asked for |
| bhk | miss | Wants a different size from your home |
| furnishing | fits | Wants it semi-furnished, just like yours |
| furnishing | partial | Your home is less furnished than they'd like |
| furnishing | miss | Wants it furnished, but yours is unfurnished |
| food | fits, you said no non-veg | Vegetarian, just as you prefer |
| food | fits, otherwise | Vegetarian, so no clash at your home |
| food | fits, eats non-veg | Eats non-veg, which your home allows |
| food | owner-rule miss (you said no non-veg) | Doesn't meet one of your rules: no non-veg |
| food | miss, listing silent | Eats non-veg, and your listing doesn't say it's allowed |
| pets | fits, no pet | No pets to worry about |
| pets | fits, has a pet | Has a dog, and your home welcomes pets |
| pets | owner-rule miss (you said no pets) | Doesn't meet one of your rules: no pets |
| pets | miss, listing silent | Has a dog, and your listing doesn't say pets are welcome |
| household | fits | A couple, just the kind of household you prefer |
| household | owner-rule miss | Doesn't meet one of your rules: you prefer bachelors |
| amenities | fits | Your home has all 4 amenities they're after |
| amenities | fits, one wanted | Your home has 2 of the 4 amenities they're after (a count only, never a name) |
| amenities | partial | Your home has 2 of the 4 amenities they're after |
| amenities | miss | Your home has none of the 4 amenities they're after |
| parking | fits | Your parking suits their bike |
| parking | miss | They'd like car parking, and your home has bike parking only |
| any | not counted, they haven't answered | Not shared yet |
| any | not counted, your listing is silent | Not on your listing yet |
| any | not counted, neither | Not shared by either of you yet |
| household | not counted, home takes anyone | Your home welcomes any household |
| commute | not counted, can't be worked out | We couldn't work this out yet |
| verified | any | (never shown) |

## Summary lines under the percent

| When | Owner reads |
|---|---|
| Owner-rule miss | Doesn't meet one of your rules: no pets |
| Seeker's own must-have missed (score capped at 49) | Misses something they need |
| Estimated score | An early number: some answers are still missing. |
| Otherwise | Great match / Good match / Partial match / Low match |

## Notes for Deep
- "Comfortably within your rent": the engine only says the budget covers the
  rent. It cannot say by how much, and the figures stay private, so v2 says
  "covers" and never "comfortably". Say the word if you still want it.
- "right when your home is free" is used only when the engine scored the
  move-in as fully fitting.
- Rule misses use "rule", not "must-have", because the owner set them. The
  seeker's own must-haves stay with the seeker.
