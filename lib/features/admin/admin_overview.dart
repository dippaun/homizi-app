import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Every count on the admin hub. A null count could not be read.
class AdminOverview {
  const AdminOverview(this.counts, {this.complete = true});

  final Map<String, int?> counts;

  /// False when the staff-only overview is not on the server yet and the
  /// numbers came from tables this account can read directly.
  final bool complete;

  int? operator [](String key) => counts[key];

  static const keys = [
    'people',
    'listings',
    'roommates',
    'requirements',
    'likes',
    'matches',
    'reports',
    'kyc_pending',
    'premium',
    'roles_to_review',
    'official_posts',
  ];

  static AdminOverview fromJson(Map<String, dynamic> json) {
    return AdminOverview({
      for (final key in keys) key: (json[key] as num?)?.toInt(),
    });
  }
}

typedef _Filter =
    PostgrestFilterBuilder<List<Map<String, dynamic>>> Function(
      PostgrestFilterBuilder<List<Map<String, dynamic>>> query,
    );

Future<AdminOverview> loadAdminOverview(SupabaseClient client) async {
  try {
    final data = await client.rpc<dynamic>('admin_overview');
    if (data is Map) {
      return AdminOverview.fromJson(Map<String, dynamic>.from(data));
    }
  } on Object catch (error) {
    debugPrint('admin_overview unavailable: ${error.runtimeType}');
  }

  Future<int?> count(String table, String column, [_Filter? filter]) async {
    try {
      var query = client.from(table).select(column);
      if (filter != null) {
        query = filter(query);
      }
      final response = await query.count(CountOption.exact);
      return response.count;
    } on Object {
      return null;
    }
  }

  final values = await Future.wait([
    count('users', 'id'),
    count('properties', 'id', (q) => q.eq('status', 'published')),
    count('roommate_profiles', 'user_id', (q) => q.eq('discoverable', true)),
    count('listing_requirements', 'id', (q) => q.eq('status', 'published')),
    count('interests', 'id', (q) => q.eq('action', 'like')),
    count('matches', 'id', (q) => q.eq('status', 'active')),
    count('reports', 'id', (q) => q.inFilter('status', ['open', 'reviewing'])),
    count('identity_checks', 'user_id', (q) => q.eq('status', 'pending')),
    count('premium_status', 'user_id', (q) => q.eq('status', 'active')),
    count('account_roles', 'user_id', (q) => q.eq('status', 'submitted')),
    count('homizi_posts', 'id', (q) => q.eq('active', true)),
  ]);
  return AdminOverview({
    for (var i = 0; i < AdminOverview.keys.length; i++)
      AdminOverview.keys[i]: values[i],
  }, complete: false);
}

final adminOverviewProvider = FutureProvider<AdminOverview>((ref) async {
  final config = ref.watch(appConfigProvider);
  if (!config.connectsToSupabase || ref.watch(forceDemoModeProvider)) {
    return const AdminOverview({}, complete: false);
  }
  return loadAdminOverview(Supabase.instance.client);
});
