import 'package:supabase_flutter/supabase_flutter.dart';

/// Per-person app values kept in the database (`member_app_state`).
///
/// Every per-person key the app used to keep on the device (priorities,
/// search setup, filters, drafts, roommate answers, …) is read and written
/// here, so a new phone, another browser or a reload shows the same data.
/// Signed-out guests keep their values only in memory for this visit.
class MemberStateStore {
  MemberStateStore._();

  static const table = 'member_app_state';

  /// Last known value per `uid|key`. A null value means "known to be empty".
  static final Map<String, String?> _cache = {};
  static final Map<String, String> _guest = {};

  static SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  static String? get _uid {
    final id = _client?.auth.currentUser?.id ?? '';
    return id.isEmpty ? null : id;
  }

  /// Drops the memory copy, for sign-out and account switches.
  static void clearMemory() {
    _cache.clear();
    _guest.clear();
  }

  static Future<String?> read(String key) async {
    final uid = _uid;
    if (uid == null) {
      return _guest[key];
    }
    final cacheKey = '$uid|$key';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey];
    }
    try {
      final row = await _client!
          .from(table)
          .select('value')
          .eq('user_id', uid)
          .eq('key', key)
          .maybeSingle();
      final value = row?['value'] as String?;
      _cache[cacheKey] = value;
      return value;
    } on Object {
      return null;
    }
  }

  static Future<bool> write(String key, String value) async {
    final uid = _uid;
    if (uid == null) {
      _guest[key] = value;
      return true;
    }
    _cache['$uid|$key'] = value;
    try {
      await _client!.from(table).upsert({
        'user_id': uid,
        'key': key,
        'value': value,
      }, onConflict: 'user_id,key');
      return true;
    } on Object {
      return false;
    }
  }

  static Future<void> remove(String key) async {
    final uid = _uid;
    if (uid == null) {
      _guest.remove(key);
      return;
    }
    _cache['$uid|$key'] = null;
    try {
      await _client!.from(table).delete().eq('user_id', uid).eq('key', key);
    } on Object {
      // The next read asks the server again.
      _cache.remove('$uid|$key');
    }
  }
}
