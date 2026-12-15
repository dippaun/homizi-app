import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Rows from `seeker_fit_reasons_for_host`: the same score, band and home as
/// `seeker_fit_for_host`, plus the owner-safe factors behind them. Until that
/// function exists on the database the plain score rows are returned (without
/// factors), so an owner never loses the percent.
Future<List<Map<String, dynamic>>> seekerFitRows(
  SupabaseClient client,
  List<String> userIds,
) async {
  Object? raw;
  try {
    raw = await client.rpc<dynamic>(
      'seeker_fit_reasons_for_host',
      params: {'p_user_ids': userIds},
    );
  } on Object catch (error) {
    if (!isMissingRelation(error)) {
      rethrow;
    }
    raw = await client.rpc<dynamic>(
      'seeker_fit_for_host',
      params: {'p_user_ids': userIds},
    );
  }
  return [
    for (final row in raw is List ? raw : const <dynamic>[])
      if (row is Map) Map<String, dynamic>.from(row),
  ];
}
