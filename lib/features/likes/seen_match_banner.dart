import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/likes/seen_match_banner_disk.dart'
    if (dart.library.html) 'package:homizi/features/likes/seen_match_banner_web.dart'
    if (dart.library.js_interop) 'package:homizi/features/likes/seen_match_banner_web.dart';
import 'package:homizi/features/session/session_controller.dart';

/// Bumps when the signed-in person's seen mutual matches change.
///
/// The screen reads the ids from [SeenMatchBannerStore], which keeps one
/// set per account on this device. The int only asks the Likes screen to
/// rebuild. It is not the stored list.
final seenMatchBannerProvider = NotifierProvider<SeenMatchBanner, int>(
  SeenMatchBanner.new,
);

class SeenMatchBanner extends Notifier<int> {
  @override
  int build() {
    final userId =
        ref.watch(sessionProvider.select((session) => session.userId)) ?? '';
    if (userId.isNotEmpty && SeenMatchBannerStore.peek(userId) == null) {
      unawaited(_hydrate(userId));
    }
    return 0;
  }

  Future<void> _hydrate(String userId) async {
    await SeenMatchBannerStore.read(userId);
    if (!ref.mounted) {
      return;
    }
    if ((ref.read(sessionProvider).userId ?? '') != userId) {
      return;
    }
    state = state + 1;
  }

  /// Marks [matchIds] seen for the signed-in user and asks Likes to rebuild.
  void mark(Iterable<String> matchIds) {
    final userId = ref.read(sessionProvider).userId ?? '';
    if (userId.isEmpty) {
      return;
    }
    SeenMatchBannerStore.remember(userId, matchIds);
    unawaited(SeenMatchBannerStore.persist(userId));
    state = state + 1;
  }
}

/// Mutual-match ids whose "liked you back" banner this person has seen.
///
/// On Android and iOS the key goes through the shared_preferences channels.
/// On web it is `localStorage['homizi.seen_match_banner.<uid>']`, because
/// those channels are not registered in the browser. A `flutter.homizi.`
/// key would be copied into the account database; this one stays on the
/// device, so a second account does not inherit the first account's
/// dismissals. No database migration is involved.
class SeenMatchBannerStore {
  SeenMatchBannerStore._();

  static final Map<String, Set<String>> _memory = {};
  static final Set<String> _loaded = {};

  /// Test stand-in for the device or browser read. Widget tests never reach
  /// the preferences channel, so the in-memory copy is what a later visit
  /// reads unless a test installs its own copy.
  @visibleForTesting
  static Future<String?> Function(String key) readKey = readSeenMatchKey;

  @visibleForTesting
  static Future<bool> Function(String key, String value) writeKey =
      writeSeenMatchKey;

  static String keyFor(String userId) =>
      'homizi.seen_match_banner.${userId.trim()}';

  /// Null until this user's device copy has been read. An empty set means
  /// it was read and nothing has been seen.
  static Set<String>? peek(String userId) {
    final id = userId.trim();
    if (id.isEmpty || !_loaded.contains(id)) {
      return null;
    }
    return Set<String>.of(_memory[id] ?? const <String>{});
  }

  static Future<Set<String>> read(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) {
      return const {};
    }
    if (_loaded.contains(id)) {
      return Set<String>.of(_memory[id] ?? const <String>{});
    }
    final raw = await readKey(keyFor(id));
    // Anything marked while the read was in flight stays. The lines below
    // run without an await, so they cannot lose a later [remember].
    final ids = Set<String>.of(_memory[id] ?? const <String>{});
    ids.addAll(decodeSeenMatchIds(raw));
    _memory[id] = ids;
    _loaded.add(id);
    return Set<String>.of(ids);
  }

  static Set<String> remember(String userId, Iterable<String> matchIds) {
    final id = userId.trim();
    if (id.isEmpty) {
      return const {};
    }
    final ids = _memory.putIfAbsent(id, () => <String>{});
    for (final matchId in matchIds) {
      final trimmed = matchId.trim();
      if (trimmed.isNotEmpty) {
        ids.add(trimmed);
      }
    }
    return Set<String>.of(ids);
  }

  static Future<void> persist(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) {
      return;
    }
    final ids = await read(id);
    await writeKey(keyFor(id), encodeSeenMatchIds(ids));
  }

  @visibleForTesting
  static void debugReset() {
    _memory.clear();
    _loaded.clear();
    readKey = readSeenMatchKey;
    writeKey = writeSeenMatchKey;
  }
}

String encodeSeenMatchIds(Set<String> ids) {
  final list = ids.toList()..sort();
  return jsonEncode(list);
}

Set<String> decodeSeenMatchIds(String? raw) {
  if (raw == null || raw.isEmpty) {
    return {};
  }
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      return {};
    }
    return {
      for (final item in decoded)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    };
  } on Object {
    return {};
  }
}
