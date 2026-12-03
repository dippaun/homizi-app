// Pairing rules for a mutual like.
//
// supabase/migrations/20261205120000_sync_match_on_unlike.sql is the
// database copy of syncMatchPair. A like aimed at a person counts when it
// is on that person, on a home they host, or on a requirement they own.
// One ordered pair has one match row. Unliking the last like in either
// direction sets it unmatched. Liking again reactivates that same row.

class LikeFact {
  const LikeFact({
    required this.actorId,
    required this.ownerId,
    this.action = 'like',
  });

  final String actorId;

  /// The user the like is about: the person, the listing host, or the
  /// requirement owner.
  final String ownerId;
  final String action;
}

enum MatchLife { none, active, unmatched, blocked }

class PairState {
  const PairState({required this.id, required this.status});

  final String id;
  final MatchLife status;
}

class MatchStep {
  const MatchStep({
    required this.status,
    required this.created,
    required this.removed,
    required this.reactivated,
    this.id,
  });

  final MatchLife status;
  final String? id;
  final bool created;
  final bool removed;
  final bool reactivated;

  bool get active => status == MatchLife.active;
}

bool hasLikeToward({
  required Iterable<LikeFact> likes,
  required String actor,
  required String owner,
}) {
  if (actor.isEmpty || owner.isEmpty || actor == owner) {
    return false;
  }
  for (final like in likes) {
    if (like.action == 'like' &&
        like.actorId == actor &&
        like.ownerId == owner) {
      return true;
    }
  }
  return false;
}

/// Lower id first, matching `matches.participant_a < participant_b`.
(String, String) orderedPair(String left, String right) {
  if (left.compareTo(right) <= 0) {
    return (left, right);
  }
  return (right, left);
}

MatchStep syncMatchPair({
  required String left,
  required String right,
  required Iterable<LikeFact> likes,
  PairState? existing,
  String Function()? newId,
}) {
  if (left.isEmpty || right.isEmpty || left == right) {
    return MatchStep(
      status: existing?.status ?? MatchLife.none,
      id: existing?.id,
      created: false,
      removed: false,
      reactivated: false,
    );
  }
  if (existing?.status == MatchLife.blocked) {
    return MatchStep(
      status: MatchLife.blocked,
      id: existing!.id,
      created: false,
      removed: false,
      reactivated: false,
    );
  }
  final mutual =
      hasLikeToward(likes: likes, actor: left, owner: right) &&
      hasLikeToward(likes: likes, actor: right, owner: left);
  if (!mutual) {
    if (existing?.status == MatchLife.active) {
      return MatchStep(
        status: MatchLife.unmatched,
        id: existing!.id,
        created: false,
        removed: true,
        reactivated: false,
      );
    }
    return MatchStep(
      status: existing?.status ?? MatchLife.none,
      id: existing?.id,
      created: false,
      removed: false,
      reactivated: false,
    );
  }
  if (existing == null || existing.status == MatchLife.none) {
    return MatchStep(
      status: MatchLife.active,
      id: newId?.call() ?? existing?.id ?? 'match',
      created: true,
      removed: false,
      reactivated: false,
    );
  }
  if (existing.status == MatchLife.active) {
    return MatchStep(
      status: MatchLife.active,
      id: existing.id,
      created: false,
      removed: false,
      reactivated: false,
    );
  }
  return MatchStep(
    status: MatchLife.active,
    id: existing.id,
    created: false,
    removed: false,
    reactivated: true,
  );
}

/// Interest popups go to the person who was liked, never the sender.
bool interestForRecipient({
  required String viewerId,
  required String actorId,
  required String ownerId,
}) {
  return viewerId.isNotEmpty && viewerId == ownerId && viewerId != actorId;
}

/// A match popup goes to both people in the pair.
bool matchForParticipant({
  required String viewerId,
  required String participantA,
  required String participantB,
}) {
  return viewerId.isNotEmpty &&
      (viewerId == participantA || viewerId == participantB);
}

/// Same city check used before a person is shown.
///
/// An empty city does not match. The comparison ignores spaces and
/// punctuation, same as [samePlaceCity].
bool sameMemberCity(String a, String b) {
  final left = a.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final right = b.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  if (left.isEmpty || right.isEmpty) {
    return false;
  }
  return left == right || left.contains(right) || right.contains(left);
}
