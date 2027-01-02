import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/routing/route_paths.dart';

/// Set when an owner posts and skips accurate matching.
/// The home screen reads it once and shows "Published".
class PublishedNotice extends Notifier<bool> {
  @override
  bool build() => false;

  void mark() => state = true;

  void clear() => state = false;
}

final publishedNoticeProvider = NotifierProvider<PublishedNotice, bool>(
  PublishedNotice.new,
);

/// Where a role flow ends, using screens that already exist.
///
/// [afterPost] is the moment a listing has just been published.
/// [accurateMatching] is the owner's answer on that step.
/// [flatmate] is a tenant who is looking for a person, not a home.
/// [pg] is a PG owner, including an owner goal stored as `host`.
String specEndLocation({
  required String wire,
  bool flatmate = false,
  bool pg = false,
  bool accurateMatching = false,
  bool afterPost = false,
}) {
  if (pg || wire == 'pg_owner') {
    return RoutePaths.postPg;
  }
  switch (wire) {
    case 'host':
    case 'owner':
      if (!afterPost) {
        return RoutePaths.postOwner;
      }
      return accurateMatching ? RoutePaths.ownerDashboard : RoutePaths.home;
    case 'broker':
    case 'partner':
      // flowBroker redirects back to the finish page, so a finished broker
      // goes straight to the partner desk.
      return RoutePaths.partnerHome;
    case 'roommate':
    case 'sharer':
      return RoutePaths.roommate;
    default:
      // A tenant ends on the sign-up confirmation (SignupDone), whose
      // buttons open their homes.
      return flatmate
          ? RoutePaths.roommate
          : '${RoutePaths.registerFinish}?ready=1';
  }
}

/// The four home types a person can search for, as saved in "looking for".
const specHomeTypes = <String>[
  'entire_home',
  'private_room',
  'shared_room',
  'pg',
];

/// True when the saved "looking for" answers are a flatmate search and also
/// at least one home type. Those people see the home search and the Roommate
/// page together.
bool specAlsoSearchFlats(Object? lookingFor) {
  if (lookingFor is! List) {
    return false;
  }
  final values = lookingFor.map((item) => item.toString()).toSet();
  return values.contains('flatmate') &&
      values.any((item) => specHomeTypes.contains(item));
}

/// True when the saved "looking for" answers are a flatmate search.
bool specFlatmateSearch(Object? lookingFor) {
  final values = <String>[];
  if (lookingFor is List) {
    values.addAll(lookingFor.map((item) => item.toString()));
  } else if (lookingFor != null) {
    values.add(lookingFor.toString());
  }
  if (values.isEmpty) {
    return false;
  }
  const homes = {'entire_home', 'private_room', 'shared_room', 'pg'};
  return values.contains('flatmate') &&
      values.every((item) => !homes.contains(item) || item == 'flatmate');
}
