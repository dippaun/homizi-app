import 'package:supabase_flutter/supabase_flutter.dart';

/// Server answers for Extend. Copy only; the rule lives in extend_match().
String extendMatchMessage(Object? raw) {
  if (raw is Map && raw['ok'] == true) {
    return 'Extended by 3 days.';
  }
  final error = raw is Map ? raw['error'] : null;
  return switch (error) {
    'already_extended' => 'This match was already extended once.',
    'closed' => 'This match has already closed.',
    _ => 'That match is not available.',
  };
}

bool extendMatchOk(Object? raw) => raw is Map && raw['ok'] == true;

Future<Object?> extendMatch(SupabaseClient client, String matchId) {
  return client.rpc<dynamic>('extend_match', params: {'p_match_id': matchId});
}
