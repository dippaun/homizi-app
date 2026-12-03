# HOMIZI motion guide

For the developer adding animations to the Flutter app. It is based on `main` at `f6def77`. Work through it as small PRs, one section each. Every PR needs tests and a short screen recording at 390×844. Screenshots cannot show motion.

---

## 0. Where we are

The app already has motion building blocks in `lib/ui/kit/handoff_widgets.dart`, but screens barely use them:

| Building block | What it does | Used in screens |
|---|---|---|
| `FadeUp` | fade in and rise 12px | 14 places |
| `HandoffPop` | scale from 0.85 with a small overshoot | **0** |
| `HandoffGrow` | grows a bar or ring to its value | **0** |
| `_PressScale` | shrinks on press | private; buttons don't use it |
| `HomiziSwipeDeck` | generic swipe deck | **0** |
| `AnimatedMatchRing` (`core/widgets/match_score.dart`) | Fit ring sweeps in | some cards |
| `HomiziPageTransitionsBuilder` (`core/theme/homizi_theme.dart`) | page transition | every route (zoom fallback) |

So the job is mostly to **apply** these consistently, fix two weak spots (timers and page transitions), and add four signature moments. Don't add Lottie, Rive or `flutter_animate`. Everything below is plain Flutter.

---

## 1. Motion tokens (PR 1, about 30 lines)

Create `lib/ui/motion/motion.dart`. Every animation in the app uses these values and nothing else, so the motion feels like one product.

```dart
import 'package:flutter/animation.dart';

abstract final class Motion {
  // Durations
  static const tap = Duration(milliseconds: 120);     // press feedback
  static const quick = Duration(milliseconds: 200);   // chips, toggles, ticks
  static const base = Duration(milliseconds: 320);    // cards, sheets, page enter
  static const slow = Duration(milliseconds: 520);    // hero numbers, rings
  static const stagger = Duration(milliseconds: 60);  // gap between list items

  // Curves
  static const enter = Cubic(0.2, 0.8, 0.2, 1);       // things arriving
  static const exit = Curves.easeInCubic;             // things leaving
  static const pop = Curves.easeOutBack;              // likes, ticks, badges
  static const move = Curves.easeInOutCubic;          // things moving on screen

  // Distances
  static const rise = 12.0;                           // FadeUp travel in px
}
```

**Rule:** if a PR contains `Duration(milliseconds:` outside `motion.dart`, the reviewer asks why.

---

## 2. Screens should never appear all at once (PR 2)

**Problem:** `FadeUp` uses `Future.delayed` for its delay. In widget tests this leaves pending timers, so tests fail or hang. It also schedules one timer per item.

**Fix:** use one controller per screen, and give each child its own `Interval`.

```dart
/// Children fade up one after another with a single controller.
class StaggeredColumn extends StatefulWidget {
  const StaggeredColumn({required this.children, this.gap = 12, super.key});
  final List<Widget> children;
  final double gap;
  @override
  State<StaggeredColumn> createState() => _StaggeredColumnState();
}

class _StaggeredColumnState extends State<StaggeredColumn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.base + Motion.stagger * (widget.children.length.clamp(1, 8) - 1),
  )..forward();

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final total = _c.duration!.inMilliseconds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < widget.children.length; i++) ...[
          if (i > 0) SizedBox(height: widget.gap),
          if (still) widget.children[i] else _item(i, total),
        ],
      ],
    );
  }

  Widget _item(int i, int total) {
    final start = (Motion.stagger.inMilliseconds * i.clamp(0, 7)) / total;
    final end = (start + Motion.base.inMilliseconds / total).clamp(0.0, 1.0);
    final a = CurvedAnimation(parent: _c, curve: Interval(start, end, curve: Motion.enter));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
        child: widget.children[i],
      ),
    );
  }
}
```

**Apply it to:** Home (header, then quick actions, then deck), My profile, Settings, Tools, Owner home, Broker home, Admin home, and every registration step body.

`FadeTransition` and `SlideTransition` don't rebuild the child each frame. `Opacity` inside `AnimatedBuilder`, which the current `FadeUp` uses, does. Switch `FadeUp` to `FadeTransition` too.

---

## 3. Everything you tap reacts (PR 3)

Make `_PressScale` public as `PressScale(scale: 0.97, duration: Motion.tap)`, then wrap with it:

- `PrimaryButton`, `SecondaryButton`, `ProfileCreateButton`, the login `_GradientButton`
- `RowTile`, `IconTile`, `HomiziChip`, the Home `_ActionPill`, and the role rows `_RoleRow`
- the bottom nav items in `features/shell/glassy_nav_bar.dart`

Selection changes are animated, not instant:

- **Chips and role rows:** use `AnimatedContainer(duration: Motion.quick)` for the border and background. The registration rows already do this; copy that.
- **Tick appearing:** `AnimatedScale(scale: selected ? 1 : 0, curve: Motion.pop)`.
- **Bottom nav:** the selected icon does a one-time `HandoffPop`, and the indicator bar slides between tabs (`AnimatedAlign`, `Motion.base`, `Motion.move`).

---

## 4. Page transitions that feel native (PR 4)

`HomiziPageTransitionsBuilder` falls back to the zoom transition, which looks like Android 10, not a modern app. Replace it with fade + slide on the shared axis:

```dart
@override
Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
    Animation<double> animation, Animation<double> secondary, Widget child) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  final inA = CurvedAnimation(parent: animation, curve: Motion.enter, reverseCurve: Motion.exit);
  final outA = CurvedAnimation(parent: secondary, curve: Motion.move);
  return SlideTransition(
    position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(inA),
    child: FadeTransition(
      opacity: inA,
      child: SlideTransition( // the page underneath drifts left a little
        position: Tween(begin: Offset.zero, end: const Offset(-0.04, 0)).animate(outA),
        child: child,
      ),
    ),
  );
}
```

Keep the route duration at `Motion.base`. The builder comment says tests depend on the current timing, so run the routing tests before and after the change, and update any that hard-code a duration.

---

## 5. Four signature moments (PRs 5–8, one each)

These are what people will remember. Build them in this order.

### 5a. Swipe deck (`features/discovery/flats_swipe_deck.dart`)
- **Spring back:** if the user lets go before the swipe threshold, the card returns with a spring, not a straight tween. Use `SpringSimulation(SpringDescription(mass: 1, stiffness: 420, damping: 26), …)` and `_motion.animateWith(sim)` for `_dx` and `_dy`.
- **Fly out:** past the threshold, the card continues in the drag direction (velocity from `onPointerUp`) and rotates up to 0.25 rad, over `Motion.base` with `Motion.exit`.
- **Next card rises:** the card underneath scales from 0.95 to 1.0 and moves from 12px to 0 as the top card's `|dx|` grows. Tie it to drag progress, not a timer.
- **Stamps:** the LIKE / SKIP / LATER stamps already exist. Add `AnimatedScale` from 0.8 to 1.0 driven by the same opacity value.
- **After a like:** a small heart pops (`HandoffPop`) over the card while it flies out, and `showHomiziToast` slides up from the bottom.

### 5b. Listing photo opens into the detail page (Hero)
- In the property card (`shared/widgets/homizi_property_card.dart`), wrap the main photo in `Hero(tag: 'listing-photo-${listing.id}')`.
- Use the same tag on the photo header of the listing detail page (`RoutePaths.listing(id)`).
- If a listing can appear twice on one screen (deck plus a list), the tag needs a prefix, e.g. `'home-$id'`. Two identical Hero tags on one screen crash the app.

### 5c. Numbers count up
- **Homizi Fit %:** `AnimatedMatchRing` already sweeps. Make the number inside count up with `TweenAnimationBuilder<int>(tween: IntTween(begin: 0, end: percent), duration: Motion.slow)`.
- **Stats** (views, matches, listing stats, admin counters): same count-up, once on first build only.
- **Rent breakdown bars** (`listings/rent_cost_breakdown.dart`): use `HandoffGrow`.

### 5d. Every flow ends with a moment
The project rule is "a confirmation screen at the end of every flow". Each one gets the same three-beat animation, built as one reusable `SuccessMark` widget:

1. A circle pops in (`Motion.pop`).
2. The tick draws (`CustomPainter` with `PathMetric.extractPath`, `Motion.base`).
3. The text fades up (`StaggeredColumn`).

`features/auth/auth_celebration.dart` already does something similar; extract it from there. Use it on: sign-up done, listing posted, visit booked, agreement signed, deposit paid, report sent.

---

## 6. Loading that looks alive (PR 9)

Swap the grey blocks (`PrefsSkeleton` and others) for a shimmer: a single `LinearGradient` moving across with `ShaderMask`, 1.2s, repeating. Two rules:

- Stop it with `TickerMode`, or remove it, as soon as data arrives.
- In tests, never call `pumpAndSettle()` on a screen with a repeating animation, because it never settles. Use `pump(const Duration(milliseconds: 500))` instead.

---

## 7. Rules for every motion PR

1. **Reduced motion:** check `MediaQuery.disableAnimationsOf(context)` and show the final state straight away. Every new widget needs one test with `MediaQuery(data: MediaQueryData(disableAnimations: true))`.
2. **No timers:** no `Future.delayed` or `Timer` to start an animation. Use controllers and `Interval`.
3. **Performance:** animate with the `*Transition` widgets or `Transform`, never rebuild a whole page per frame. Wrap the swipe card and big photos in `RepaintBoundary`. Keep Chrome DevTools' performance overlay green at 390×844 on a mid-range Android phone.
4. **Purpose:** motion shows where something came from or that something happened. Never loop decoration forever; the only looping animations allowed are the shimmer and the live dot.
5. **Size:** one PR is one section above. Never mix motion with logic changes.
6. **Proof:** a 5–10 second recording per PR, plus the usual live link, md5 and test login.

---

## 8. Review checklist for each motion PR

- [ ] Uses `Motion.*` values only
- [ ] Has a reduced-motion path and a test for it
- [ ] No `Future.delayed` or `Timer` for animation, and no `pumpAndSettle` on looping widgets
- [ ] `flutter analyze` is clean; the tests for touched files pass
- [ ] Recording attached; nothing jumps, flickers or blocks taps while animating
- [ ] Back button and tap targets still work mid-animation

## Suggested order

| PR | Section | Effect people will notice |
|---|---|---|
| 1 | §1 tokens | none (foundation) |
| 2 | §2 staggered entrance | every screen feels alive at once |
| 3 | §3 press feedback | the app feels responsive |
| 4 | §4 page transitions | navigation feels native |
| 5 | §5a swipe deck | the core interaction feels great |
| 6 | §5b hero photo | card to detail feels connected |
| 7 | §5c count-ups | scores feel earned |
| 8 | §5d success mark | every flow ends well |
| 9 | §6 shimmer | waiting feels shorter |
