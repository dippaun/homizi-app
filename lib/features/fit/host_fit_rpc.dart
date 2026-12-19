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

/// True for the stand-in row `seeker_fit_for_host` returns when the host has
/// no published home in the seeker's city: score 0, band `low`, not
/// estimated, no must-have miss, and either no factors (the plain function),
/// none at all, or only the single "location: miss, credit 0" line that
/// `private.host_view_factors` writes for that case. It is not a score and is
/// never shown as 0%.
bool isHostFitFiller(Map<dynamic, dynamic> row) {
  final score = row['score'];
  if (score is! num || score != 0) {
    return false;
  }
  if ('${row['band'] ?? ''}' != 'low' ||
      row['estimated'] == true ||
      row['misses_must'] == true) {
    return false;
  }
  final factors = row['factors'];
  if (factors == null) {
    return true;
  }
  if (factors is! List) {
    return false;
  }
  if (factors.isEmpty) {
    return true;
  }
  if (factors.length != 1 || factors.first is! Map) {
    return false;
  }
  final only = factors.first as Map;
  final credit = only['credit'];
  return only['key'] == 'location' &&
      only['state'] == 'miss' &&
      (credit == null || (credit is num && credit == 0));
}

/// The database score for each seeker in [rows] (from [seekerFitRows]),
/// keyed by `user_id`. Filler rows ([isHostFitFiller]) and rows without a
/// numeric score are left out, so a seeker missing here has no score yet.
Map<String, int> hostFitScores(Iterable<Map<dynamic, dynamic>> rows) {
  final out = <String, int>{};
  for (final row in rows) {
    final user = '${row['user_id'] ?? ''}'.trim();
    final score = row['score'];
    if (user.isEmpty || score is! num || isHostFitFiller(row)) {
      continue;
    }
    final value = score.round();
    final had = out[user];
    if (had == null || value > had) {
      out[user] = value;
    }
  }
  return out;
}
