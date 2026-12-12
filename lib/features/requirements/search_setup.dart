import 'package:homizi/core/storage/device_string_store.dart';

/// The one-time setup the first time a tenant taps Search.
///
/// It is the "Looking for a place" form, asked once: done after they
/// publish, save a draft, or tap Skip for now. Kept per account on this
/// device; an account that already has a post never sees it.
String searchSetupKey(String userId) => 'search_setup_done_$userId';

Future<bool> searchSetupDone(String userId) async {
  return (await readDeviceString(searchSetupKey(userId))) == '1';
}

Future<void> markSearchSetupDone(String userId) async {
  await writeDeviceString(searchSetupKey(userId), '1');
}
