import 'package:homizi/features/likes/match_pair.dart';

/// One saved like the signed-in person can already read.
class SocialLike {
  const SocialLike({
    required this.id,
    required this.actorId,
    required this.targetType,
    required this.targetId,
    required this.createdAt,
  });

  final String id;
  final String actorId;
  final String targetType;
  final String targetId;
  final DateTime createdAt;
}

class SocialPerson {
  const SocialPerson({
    required this.id,
    required this.name,
    required this.city,
    this.photoRef,
  });

  final String id;
  final String name;
  final String city;
  final String? photoRef;
}

class SocialHome {
  const SocialHome({
    required this.id,
    required this.title,
    required this.city,
    required this.hostUserId,
    this.locality = '',
    this.rentInr,
  });

  final String id;
  final String title;
  final String locality;
  final String city;
  final String hostUserId;
  final int? rentInr;

  String get place {
    final where = [
      if (locality.trim().isNotEmpty) locality.trim(),
      if (city.trim().isNotEmpty) city.trim(),
    ].join(', ');
    return where;
  }
}

class SocialPair {
  const SocialPair({
    required this.id,
    required this.otherUserId,
    required this.name,
    required this.city,
    this.photoRef,
    this.home,
    this.matchedAt,
    this.mutualProfileLikes = false,
  });

  final String id;
  final String otherUserId;
  final String name;
  final String city;
  final String? photoRef;
  final SocialHome? home;
  final DateTime? matchedAt;

  /// Both people liked each other's profile (user-to-user likes).
  final bool mutualProfileLikes;

  /// The Matches tab files this pair under Roommates.
  ///
  /// A roommate match needs both sides' profile likes. A like on a room does
  /// not make a roommate match, so a pair with mutual profile likes stays
  /// under Roommates even when one of them also liked the other's room.
  bool get roommateMatch => mutualProfileLikes || home == null;
}

class IncomingInterest {
  const IncomingInterest({required this.like, required this.person, this.home});

  final SocialLike like;
  final SocialPerson person;
  final SocialHome? home;
}

/// Likes, incoming interests, and active matches for one signed-in person.
///
/// [live] is true only after a successful read of the signed-in account.
/// People in another city are left out. A home stays when the viewer has not
/// saved a city yet, which matches the rest of the home feed.
class SocialSnapshot {
  const SocialSnapshot({
    required this.selfId,
    required this.live,
    this.likes = const [],
    this.people = const {},
    this.homes = const {},
    this.activeMatchIds = const {},
    this.matchUpdatedAt = const {},
    this.matchedAt = const {},
  });

  static const empty = SocialSnapshot(selfId: '', live: false);

  final String selfId;
  final bool live;
  final List<SocialLike> likes;
  final Map<String, SocialPerson> people;
  final Map<String, SocialHome> homes;

  /// Active match id keyed by the other user id.
  final Map<String, String> activeMatchIds;
  final Map<String, DateTime> matchUpdatedAt;
  final Map<String, DateTime> matchedAt;

  List<SocialPerson> outgoingPeople(String viewerCity) {
    final seen = <String>{};
    final rows = <SocialPerson>[];
    for (final like in _mine(targetType: 'user')) {
      // Nobody sees themselves, even if an old like of self exists.
      if (like.targetId == selfId) {
        continue;
      }
      final person =
          people[like.targetId] ??
          SocialPerson(id: like.targetId, name: '', city: '');
      if (!seen.add(person.id)) {
        continue;
      }
      if (!_keptInCity(person.city, viewerCity)) {
        continue;
      }
      rows.add(person);
    }
    return rows;
  }

  /// Flats, PG listings, broker listings, and requirement likes.
  List<SocialHome> outgoingHomes(String viewerCity) {
    final seen = <String>{};
    final rows = <SocialHome>[];
    for (final like in likes) {
      if (like.actorId != selfId) {
        continue;
      }
      if (like.targetType != 'property' &&
          like.targetType != 'listing_requirement') {
        continue;
      }
      final home =
          homes[like.targetId] ??
          SocialHome(
            id: like.targetId,
            title: like.targetType == 'listing_requirement'
                ? 'Looking for a place'
                : 'Listing',
            city: '',
            hostUserId: '',
          );
      if (!seen.add(home.id)) {
        continue;
      }
      if (!_keptInCity(home.city, viewerCity)) {
        continue;
      }
      rows.add(home);
    }
    return rows;
  }

  /// People who liked me, one card each, same city only.
  List<SocialPerson> incomingPeople(String viewerCity) {
    final seen = <String>{};
    final rows = <SocialPerson>[];
    for (final like in _incoming()) {
      if (like.actorId == selfId) {
        continue;
      }
      var person = people[like.actorId];
      if (person == null && like.targetType == 'property') {
        final home = homes[like.targetId];
        if (home != null && home.hostUserId == selfId) {
          person = SocialPerson(id: like.actorId, name: '', city: viewerCity);
        }
      }
      person ??= SocialPerson(id: like.actorId, name: '', city: '');
      if (!seen.add(person.id)) {
        continue;
      }
      if (!_keptInCity(person.city, viewerCity)) {
        continue;
      }
      rows.add(person);
    }
    return rows;
  }

  /// Each incoming like, so a listing interest keeps that listing.
  List<IncomingInterest> incomingInterests(String viewerCity) {
    final rows = <IncomingInterest>[];
    for (final like in _incoming()) {
      var person = people[like.actorId];
      final home = like.targetType == 'property' ? homes[like.targetId] : null;
      if (person == null && home != null && home.hostUserId == selfId) {
        person = SocialPerson(id: like.actorId, name: '', city: home.city);
      }
      if (person == null || !_personInCity(person, viewerCity)) {
        continue;
      }
      if (like.targetType == 'property') {
        if (home == null || !_homeInCity(home, viewerCity)) {
          continue;
        }
        if (home.hostUserId != selfId) {
          continue;
        }
      } else if (like.targetType == 'user') {
        if (like.targetId != selfId) {
          continue;
        }
      } else {
        continue;
      }
      rows.add(IncomingInterest(like: like, person: person, home: home));
    }
    return rows;
  }

  List<SocialPair> activeMatches(String viewerCity) {
    final rows = <SocialPair>[];
    final ids = activeMatchIds.entries.toList()
      ..sort((a, b) {
        final left = matchedAt[a.key] ?? DateTime.fromMillisecondsSinceEpoch(0);
        final right =
            matchedAt[b.key] ?? DateTime.fromMillisecondsSinceEpoch(0);
        return right.compareTo(left);
      });
    for (final entry in ids) {
      if (entry.key == selfId) {
        continue;
      }
      final person = people[entry.key];
      if (person == null || !_personInCity(person, viewerCity)) {
        continue;
      }
      rows.add(
        SocialPair(
          id: entry.value,
          otherUserId: person.id,
          name: person.name,
          city: person.city,
          photoRef: person.photoRef,
          home: homeBetween(person.id),
          matchedAt: matchedAt[person.id],
          mutualProfileLikes: mutualProfileLikes(person.id),
        ),
      );
    }
    return rows;
  }

  bool matchedWith(String userId, String viewerCity) {
    if (!activeMatchIds.containsKey(userId)) {
      return false;
    }
    final person = people[userId];
    if (person == null) {
      return false;
    }
    return _personInCity(person, viewerCity);
  }

  /// True when this other user is an active same-city match.
  bool showsUser(String userId, String viewerCity) {
    return matchedWith(userId, viewerCity);
  }

  SocialHome? homeBetween(String otherUserId) {
    SocialHome? newest;
    DateTime? at;
    for (final like in likes) {
      if (like.targetType != 'property') {
        continue;
      }
      final home = homes[like.targetId];
      if (home == null) {
        continue;
      }
      final mine = like.actorId == selfId && home.hostUserId == otherUserId;
      final theirs = like.actorId == otherUserId && home.hostUserId == selfId;
      if (!mine && !theirs) {
        continue;
      }
      if (at == null || like.createdAt.isAfter(at)) {
        newest = home;
        at = like.createdAt;
      }
    }
    return newest;
  }

  /// True when I liked [otherUserId]'s profile and they liked mine.
  bool mutualProfileLikes(String otherUserId) {
    var mine = false;
    var theirs = false;
    for (final like in likes) {
      if (like.targetType != 'user') {
        continue;
      }
      if (like.actorId == selfId && like.targetId == otherUserId) {
        mine = true;
      } else if (like.actorId == otherUserId && like.targetId == selfId) {
        theirs = true;
      }
    }
    return mine && theirs;
  }

  List<SocialLike> _mine({required String targetType}) {
    final rows = [
      for (final like in likes)
        if (like.actorId == selfId && like.targetType == targetType) like,
    ];
    rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return rows;
  }

  List<SocialLike> _incoming() {
    final rows = [
      for (final like in likes)
        if (like.actorId != selfId) like,
    ];
    rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return rows;
  }

  /// A missing city stays. A saved city keeps the same city only.
  bool _keptInCity(String itemCity, String viewerCity) {
    final city = viewerCity.trim();
    final theirs = itemCity.trim();
    if (city.isEmpty || theirs.isEmpty) {
      return true;
    }
    return sameMemberCity(theirs, city);
  }

  bool _personInCity(SocialPerson person, String viewerCity) {
    return _keptInCity(person.city, viewerCity);
  }

  bool _homeInCity(SocialHome home, String viewerCity) {
    return _keptInCity(home.city, viewerCity);
  }
}
