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
  final int matchPercent;
  final String listingTitle;

  /// The seeker's account (`seeker_user_id`). Empty when the server did not
  /// send it: then there is no one to message.
  final String userId;
}

class SeekerMatchPage {
  const SeekerMatchPage({required this.seekers, required this.basis});

  final List<SeekerMatch> seekers;
  final String basis;
}

abstract interface class SeekerMatchGateway {
  Future<SeekerMatchPage> load();
}
