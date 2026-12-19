class SeekerMatch {
  const SeekerMatch({
    required this.requirementId,
    required this.displayName,
    required this.city,
    required this.localities,
    required this.budgetMinInr,
    required this.budgetMaxInr,
    required this.roomType,
    required this.seekerKind,
    required this.aboutMe,
    required this.profession,
    required this.matchPercent,
    this.listingTitle = '',
    this.userId = '',
  });

  final String requirementId;
  final String displayName;
  final String city;
  final List<String> localities;
  final int budgetMinInr;
  final int budgetMaxInr;
  final String roomType;
  final String seekerKind;
  final String aboutMe;
  final String profession;

  /// The database score for this seeker on the viewer's homes. Null when the
  /// database has no real score yet: then no percent is shown.
  final int? matchPercent;
  final String listingTitle;

  /// The seeker's account (`seeker_user_id`). Empty when the server did not
  /// send it: then there is no one to message.
  final String userId;

  /// The same seeker with [matchPercent] replaced (null for no score).
  SeekerMatch withMatchPercent(int? percent) {
    return SeekerMatch(
      requirementId: requirementId,
      displayName: displayName,
      city: city,
      localities: localities,
      budgetMinInr: budgetMinInr,
      budgetMaxInr: budgetMaxInr,
      roomType: roomType,
      seekerKind: seekerKind,
      aboutMe: aboutMe,
      profession: profession,
      matchPercent: percent,
      listingTitle: listingTitle,
      userId: userId,
    );
  }
}

/// Scored seekers first, highest score first; seekers without a score keep
/// their original order after them.
List<SeekerMatch> sortSeekersByScore(List<SeekerMatch> seekers) {
  final indexed = [for (var i = 0; i < seekers.length; i++) (i, seekers[i])];
  indexed.sort((a, b) {
    final left = a.$2.matchPercent;
    final right = b.$2.matchPercent;
    if (left != null && right != null && left != right) {
      return right.compareTo(left);
    }
    if (left == null && right != null) {
      return 1;
    }
    if (left != null && right == null) {
      return -1;
    }
    return a.$1.compareTo(b.$1);
  });
  return [for (final item in indexed) item.$2];
}

class SeekerMatchPage {
  const SeekerMatchPage({required this.seekers, required this.basis});

  final List<SeekerMatch> seekers;
  final String basis;
}

abstract interface class SeekerMatchGateway {
  Future<SeekerMatchPage> load();
}
