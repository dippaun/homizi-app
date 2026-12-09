import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/likes/like_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Result of turning a lead's direct chat into a match so visit times can
/// be offered in the match chat.
class VisitMatch {
  const VisitMatch({this.matchId, this.message});

  final String? matchId;

  /// Why no match opened. Null when [matchId] is set.
  final String? message;
}

typedef VisitMatchOpener = Future<VisitMatch> Function(String otherUserId);

/// The owner likes the tenant back. The tenant already liked the listing,
/// so `create_mutual_match` opens the match that visit requests need.
final visitMatchOpenerProvider = Provider<VisitMatchOpener>((ref) {
  return (otherUserId) async {
    if (!isUuid(otherUserId)) {
      return const VisitMatch(
        message: 'This sample chat stays on this device.',
      );
    }
    final likes = LikeRepository(
      call: (name, params) =>
          Supabase.instance.client.rpc<dynamic>(name, params: params),
      onError: debugLikeFailure,
      viewerId: Supabase.instance.client.auth.currentUser?.id,
    );
    final result = await likes.likeUser(otherUserId);
    if (result.matched && result.matchId != null) {
      return VisitMatch(matchId: result.matchId);
    }
    return VisitMatch(
      message: result.ok
          ? 'Visit times open once this tenant has shown interest in your home.'
          : result.message,
    );
  };
});

/// Plain words for a failed visit offer. Never the raw server error.
String visitOfferError(Object error) {
  return 'Visit times could not be sent. Try again.';
}
