import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The small lines under the own-profile tiles, from the server's
/// `profile_tile_lines()`. Every field is a real count or time; a field the
/// server does not know is null or zero and its line stays hidden.
class ProfileTileLines {
  const ProfileTileLines({
    this.likedHomeReplies = 0,
    this.latestWriter,
    this.nextVisitAt,
    this.viewsWeek = 0,
    this.likedYou = 0,
  });

  /// Chats with an unread reply from the owner of a home you liked.
  final int likedHomeReplies;

  /// First name of the newest person with an unread message for you.
  final String? latestWriter;

  /// Earliest proposed visit time still ahead, open or confirmed.
  final DateTime? nextVisitAt;

  /// People who opened your profile in the last 7 days.
  final int viewsWeek;

  /// People who liked you.
  final int likedYou;
}

ProfileTileLines? profileTileLinesFromJson(Object? raw) {
  if (raw is! Map) {
    return null;
  }
  int count(Object? value) => value is num ? value.toInt() : 0;
  final writer = raw['latest_writer'];
  final next = raw['next_visit_at'];
  return ProfileTileLines(
    likedHomeReplies: count(raw['liked_home_replies']),
    latestWriter: writer is String && writer.trim().isNotEmpty
        ? writer.trim()
        : null,
    nextVisitAt: next is String ? DateTime.tryParse(next)?.toLocal() : null,
    viewsWeek: count(raw['views_week']),
    likedYou: count(raw['liked_you']),
  );
}

bool _live(WidgetRef ref) =>
    ref.read(appConfigProvider).connectsToSupabase &&
    !ref.read(forceDemoModeProvider) &&
    Supabase.instance.client.auth.currentUser != null;

/// Null in demo mode, when signed out, or before the staging database has
/// `profile_tile_lines()`: the lines then stay hidden, never guessed.
Future<ProfileTileLines?> loadProfileTileLines(WidgetRef ref) async {
  try {
    if (!_live(ref)) {
      return null;
    }
    final raw = await Supabase.instance.client.rpc<dynamic>(
      'profile_tile_lines',
    );
    return profileTileLinesFromJson(raw);
  } catch (_) {
    return null;
  }
}

/// Counts one view of [userId]'s profile for "Who asked about you". Quiet:
/// a database without `record_profile_view` simply counts nothing.
Future<void> recordProfileView(WidgetRef ref, String userId) async {
  try {
    if (userId.trim().isEmpty || !_live(ref)) {
      return;
    }
    await Supabase.instance.client.rpc<dynamic>(
      'record_profile_view',
      params: {'p_user_id': userId},
    );
  } catch (_) {
    // Nothing to show: a missed view only leaves the count lower.
  }
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Sun 11 AM" or "Sun 4:30 PM", in the phone's time.
String visitTimeLabel(DateTime at) {
  final local = at.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final half = local.hour < 12 ? 'AM' : 'PM';
  final minutes = local.minute == 0
      ? ''
      : ':${local.minute.toString().padLeft(2, '0')}';
  return '${_days[local.weekday - 1]} $hour$minutes $half';
}
