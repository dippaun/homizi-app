# HOMIZI animations

Fourteen Lottie files in `assets/animations/`, played by `HomiziAnimation`
(`lib/ui/kit/homizi_animation.dart`). Every call site already passes the view
it showed before as `fallback`, so a missing or broken file never blanks a
screen.

Style for all files:

- Flat vector line art with rounded caps.
- Orange `#F75620`, ink `#172033` and white only.
- Transparent background and no text.
- 60 fps on a 1080×1080 canvas. `pull_refresh` is the one exception at 120×120.
- Easing is the ease-out `cubic-bezier(0.2, 0.8, 0.2, 1)`, with small overshoots only.

Preview: open `docs/animations/preview.html` in a browser. It plays every file; tap a card to replay it.

| File | Length | Plays | Use it for | Wired in today |
|---|---|---|---|---|
| `splash_logo.json` | 1.6 s | once, holds last frame | Splash / welcome logo | `bootstrap/splash_screen.dart` |
| `searching_loader.json` | 2.0 s | loop | Loading homes or matches | `core/widgets/state_views.dart` |
| `like_sent.json` | 0.9 s | once | Like / I'm Interested sent (one-shot overlay) | `discovery/listing_detail_screen.dart`, `interest/swipe_screen.dart`, `seekers/host_match_deck.dart` |
| `its_a_match.json` | 2.2 s | once | Mutual match | `matching/match_detail.dart`, `likes/social_prompt.dart` |
| `success_tick.json` | 1.0 s | once, holds | Posted, saved, request sent | `post_property/post_confirm_screen.dart`, `seekers/seeker_confirm_screen.dart`, `find_roomie/find_roomie_confirm_screen.dart`, `demo/demo_success.dart` |
| `otp_verified.json` | 1.2 s | once, holds | Sign-in code accepted | `auth/otp/otp_confirmation.dart` |
| `location_permission.json` | 0.5 s intro + 2.4 s loop | intro once, then the `loop` marker repeats | Turn on location (sign-up) | `registration/location_gate.dart` |
| `empty_matches.json` | 3.0 s | loop | No matches yet | `matches/matches_screen.dart`, `roommates/mutual_interest_screen.dart` |
| `empty_chats.json` | 3.0 s | loop | No chats yet | `chat/chat_inbox_screen.dart` |
| `empty_listings.json` | 3.0 s | loop | No homes found / nothing saved | `discovery/explore_screen.dart`, `discovery/search_deck_screen.dart`, `discovery/flats_swipe_deck.dart`, `saved/saved_screen.dart`, `search_properties/best_matches_deck.dart` |
| `pull_refresh.json` | 1.0 s | loop | Pull to refresh | `ui/kit/homizi_refresh_indicator.dart` |
| `onboard_flat.json` | 4.0 s | loop | Onboarding: find a flat | `bootstrap/splash_screen.dart` |
| `onboard_flatmate.json` | 4.0 s | loop | Onboarding: find a flatmate | `bootstrap/splash_screen.dart` |
| `onboard_safe.json` | 4.0 s | loop | Onboarding: verified and safe | `bootstrap/splash_screen.dart` |

## Usage

```dart
HomiziAnimation(HomiziAnim.emptyChats, repeat: true, width: 220, height: 220,
    fallback: const Icon(Icons.chat_bubble_outline));

// One-shot over the page, e.g. after a like is saved:
await playHomiziAnimation(context, HomiziAnim.likeSent, size: 200);
```

Behaviour:

- With `repeat: false` the animation plays once and holds its last frame.
- With `repeat: true` it loops. A file with a `loop` marker (`location_permission`) plays its intro once, then repeats only the marked part.
- When the phone has reduced motion turned on, it shows the last frame and never plays.

## Changing a file

The files are generated, not hand-edited:

```sh
python3 tool/animations/build_animations.py   # writes assets/animations/*.json
python3 tool/animations/build_preview.py      # writes docs/animations/preview.html
```

The helpers for paths, ease and colours are in `tool/animations/lottie_kit.py`.

Tests:

- `test/ui/homizi_animation_files_test.dart` checks that every file is valid, runs at 60 fps, has the right size, and loads through `HomiziAnimation`. It also checks the intro-then-loop behaviour.
- Other widget tests don't load the real files: `test/flutter_test_config.dart` sets `HomiziAnimations.readAppBundle = false`, so screens keep their fallback views and looping files don't hold up `pumpAndSettle`.
