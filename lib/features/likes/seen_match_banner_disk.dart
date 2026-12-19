import 'package:homizi/core/storage/device_string_store.dart';

/// Android, iOS, and desktop. Those platforms answer the shared_preferences
/// channels [readDeviceString] already uses.
Future<String?> readSeenMatchKey(String key) => readDeviceString(key);

Future<bool> writeSeenMatchKey(String key, String value) =>
    writeDeviceString(key, value);
