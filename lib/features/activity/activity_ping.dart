import 'dart:async';

/// Calls the server's touch_activity() at most once per 5 minutes: on open,
/// sign-in, a swipe, and a sent message. main.dart installs the call.
abstract final class ActivityPing {
  static const gap = Duration(minutes: 5);
  static Future<void> Function()? _touch;
  static DateTime? _last;
  static DateTime Function() clock = DateTime.now;

  static void install(Future<void> Function() touch) {
    _touch = touch;
    _last = null;
  }

  /// Tests only.
  static void reset() {
    _touch = null;
    _last = null;
    clock = DateTime.now;
  }

  /// A new sign-in stamps right away.
  static void forget() {
    _last = null;
  }

  /// Returns true when a touch was sent.
  static bool ping() {
    final touch = _touch;
    if (touch == null) {
      return false;
    }
    final now = clock();
    final last = _last;
    if (last != null && now.difference(last) < gap) {
      return false;
    }
    _last = now;
    unawaited(
      Future<void>.sync(touch).catchError((Object _) {
        // Activity is a hint for ranking. It never blocks the app.
      }),
    );
    return true;
  }
}
