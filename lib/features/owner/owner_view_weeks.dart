import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Views on one home in the last 7 days and the 7 before.
class ViewWeeks {
  const ViewWeeks({required this.thisWeek, required this.lastWeek});

  final int thisWeek;
  final int lastWeek;
}

/// Adds up [weeks] for every home in [ids].
ViewWeeks totalViewWeeks(Map<String, ViewWeeks> weeks, Iterable<String> ids) {
  var now = 0;
  var before = 0;
  for (final id in ids) {
    now += weeks[id]?.thisWeek ?? 0;
    before += weeks[id]?.lastWeek ?? 0;
  }
  return ViewWeeks(thisWeek: now, lastWeek: before);
}

/// "Up from 12 last week" and friends. Empty when there were no views in
/// either week.
String viewWeeksNote(ViewWeeks weeks) {
  if (weeks.thisWeek == 0 && weeks.lastWeek == 0) {
    return '';
  }
  if (weeks.thisWeek == weeks.lastWeek) {
    return 'Same as last week';
  }
  return weeks.thisWeek > weeks.lastWeek
      ? 'Up from ${weeks.lastWeek} last week'
      : 'Down from ${weeks.lastWeek} last week';
}

/// `my_listing_view_weeks` keyed by home id. Null in demo mode, signed out,
/// or before the function is on the database: then the total views show.
final ownerViewWeeksProvider =
    FutureProvider.autoDispose<Map<String, ViewWeeks>?>((ref) async {
      final config = ref.watch(appConfigProvider);
      final self = ref.watch(sessionProvider).userId;
      if (!config.connectsToSupabase ||
          ref.watch(forceDemoModeProvider) ||
          self == null ||
          !isUuid(self)) {
        return null;
      }
      try {
        final raw = await Supabase.instance.client.rpc<dynamic>(
          'my_listing_view_weeks',
        );
        int count(Object? value) => value is num ? value.round() : 0;
        return {
          for (final row in raw is List ? raw : const <dynamic>[])
            if (row is Map && '${row['property_id'] ?? ''}'.isNotEmpty)
              '${row['property_id']}': ViewWeeks(
                thisWeek: count(row['views_this_week']),
                lastWeek: count(row['views_last_week']),
              ),
        };
      } on Object {
        return null;
      }
    });
