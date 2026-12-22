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
    this.photoUrl = '',
    this.age,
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

  /// Public photo URL from `host_seeker_cards`. Empty shows the initial.
  final String photoUrl;

  /// Shown only when the seeker shows their age on their profile.
  final int? age;

  /// The same seeker with the photo, shown age and public name from
  /// `host_seeker_cards`. A name already on the brief is kept.
  SeekerMatch withCard({String photoUrl = '', int? age, String name = ''}) {
    return SeekerMatch(
      requirementId: requirementId,
      displayName:
          (displayName.trim().isEmpty || displayName == 'Seeker') &&
              name.trim().isNotEmpty
          ? name.trim()
          : displayName,
      city: city,
      localities: localities,
      budgetMinInr: budgetMinInr,
      budgetMaxInr: budgetMaxInr,
      roomType: roomType,
      seekerKind: seekerKind,
      aboutMe: aboutMe,
      profession: profession,
      matchPercent: matchPercent,
      listingTitle: listingTitle,
      userId: userId,
      photoUrl: photoUrl,
      age: age,
    );
  }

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
      photoUrl: photoUrl,
      age: age,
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
