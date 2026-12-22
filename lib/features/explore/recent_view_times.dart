import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// When the viewer last opened a home, from public.listing_views.
///
/// [at] is the exact time of the last open; null for views saved before the
/// server kept times, or before my_recently_viewed is applied. [day] is the
/// day of the last open. [views] counts opens and is null when unknown.
class RecentView {
  const RecentView({required this.day, this.at, this.views});

  final DateTime day;
  final DateTime? at;
  final int? views;

  /// The moment to group and label by: the time when known, else the day.
  DateTime get when => at ?? day;
}

Map<String, RecentView> recentViewsFromRpc(Object? raw) {
  if (raw is! List) {
    return const {};
  }
  final out = <String, RecentView>{};
  for (final item in raw) {
    if (item is! Map) {
      continue;
    }
    final id = item['property_id'];
    final day = DateTime.tryParse('${item['last_viewed_on']}');
    if (id is! String || day == null) {
      continue;
    }
    final at = item['last_viewed_at'] is String
        ? DateTime.tryParse(item['last_viewed_at'] as String)?.toLocal()
        : null;
    final views = item['views'];
    out[id] = RecentView(
      day: DateTime(day.year, day.month, day.day),
      at: at,
      views: views is num ? views.toInt() : null,
    );
  }
  return out;
}

Map<String, RecentView> recentViewsFromRows(Object? raw) {
  if (raw is! List) {
    return const {};
  }
  final out = <String, RecentView>{};
  for (final item in raw) {
    if (item is! Map) {
      continue;
    }
    final id = item['property_id'];
    final day = DateTime.tryParse('${item['viewed_on']}');
    if (id is! String || day == null || out.containsKey(id)) {
      continue;
    }
    out[id] = RecentView(day: DateTime(day.year, day.month, day.day));
  }
  return out;
}

/// The signed-in person's views keyed by listing id. Uses
/// my_recently_viewed (time and count); a database without it falls back
/// to the day in listing_views. Demo and signed-out sessions get nothing.
final recentViewTimesProvider = FutureProvider<Map<String, RecentView>>((
  ref,
) async {
  // Refetch whenever the list itself is refreshed or cleared.
  ref.watch(recentlyViewedProvider);
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final signedIn = ref.watch(signedInProvider);
  if (!config.connectsToSupabase || forceDemo || !signedIn) {
    return const {};
  }
  final client = Supabase.instance.client;
  try {
    final raw = await client.rpc<dynamic>(
      'my_recently_viewed',
      params: {'p_limit': 30},
    );
    return recentViewsFromRpc(raw);
  } on Object {
    // Not applied yet (42883): the day alone, still from the database.
  }
  final user = client.auth.currentUser;
  if (user == null || !isUuid(user.id)) {
    return const {};
  }
  try {
    final rows = await client
        .from('listing_views')
        .select('property_id, viewed_on')
        .eq('viewer_id', user.id)
        .order('viewed_on', ascending: false)
        .limit(30);
    return recentViewsFromRows(rows);
  } on Object {
    return const {};
  }
});
