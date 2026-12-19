import 'package:web/web.dart' as web;

/// Browser copy of one seen-match key.
///
/// Flutter web does not register the Android or Apple preference channels
/// this app calls directly, and the legacy method channel is not registered
/// either. Those writes throw a missing-plugin error, which the device
/// store swallows, so nothing was stored. [key] is the localStorage name,
/// with no `flutter.` prefix.
Future<String?> readSeenMatchKey(String key) async {
  try {
    final raw = web.window.localStorage.getItem(key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return raw;
  } on Object {
    return null;
  }
}

Future<bool> writeSeenMatchKey(String key, String value) async {
  try {
    web.window.localStorage.setItem(key, value);
    return true;
  } on Object {
    return false;
  }
}
