import 'dart:async';

/// Asks for notification permission once, after the member's first like or
/// match, never on first open. main.dart installs the ask; like and connect
/// paths call [PushPrompt.afterFirstLikeOrMatch].
abstract final class PushPrompt {
  static Future<void> Function()? _ask;
  static var _asked = false;

  static void install(Future<void> Function() ask) {
    _ask = ask;
    _asked = false;
  }

  /// Tests only.
  static void reset() {
    _ask = null;
    _asked = false;
  }

  static bool get asked => _asked;

  /// Call after a like was sent or a match was made. Only the first call
  /// in a session asks; the browser keeps the answer after that.
  static void afterFirstLikeOrMatch() {
    final ask = _ask;
    if (_asked || ask == null) {
      return;
    }
    _asked = true;
    unawaited(
      Future<void>.sync(ask).catchError((Object _) {
        // A refused or failed prompt must not break the like.
      }),
    );
  }
}
