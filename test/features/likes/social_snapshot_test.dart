import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/likes/social_snapshot.dart';

void main() {
  const me = '11111111-1111-1111-1111-111111111111';
  const pune = '22222222-2222-2222-2222-222222222222';
  const mumbai = '33333333-3333-3333-3333-333333333333';
  final now = DateTime.utc(2026, 12, 3);

  SocialSnapshot graph() {
    return SocialSnapshot(
      selfId: me,
      live: true,
      likes: [
        SocialLike(
          id: 'like-pune',
          actorId: me,
          targetType: 'user',
          targetId: pune,
          createdAt: now,
        ),
        SocialLike(
          id: 'like-mumbai',
          actorId: me,
          targetType: 'user',
          targetId: mumbai,
          createdAt: now,
        ),
        SocialLike(
          id: 'liked-me',
          actorId: pune,
          targetType: 'user',
          targetId: me,
          createdAt: now,
        ),
        SocialLike(
          id: 'other-city',
          actorId: mumbai,
          targetType: 'user',
          targetId: me,
          createdAt: now,
        ),
        SocialLike(
          id: 'home',
          actorId: me,
          targetType: 'property',
          targetId: 'home-1',
          createdAt: now,
        ),
      ],
      people: {
        pune: const SocialPerson(id: pune, name: 'Asha', city: 'Pune'),
        mumbai: const SocialPerson(id: mumbai, name: 'Rohan', city: 'Mumbai'),
      },
      homes: {
        'home-1': const SocialHome(
          id: 'home-1',
          title: 'Room in Baner',
          city: 'Pune',
          hostUserId: '44444444-4444-4444-4444-444444444444',
        ),
      },
      activeMatchIds: {pune: 'match-1'},
      matchedAt: {pune: now},
    );
  }

  test('likes and matches stay in the viewer city', () {
    final snap = graph();
    expect(snap.outgoingPeople('Pune').map((person) => person.name), ['Asha']);
    expect(snap.incomingPeople('Pune').map((person) => person.id), [pune]);
    expect(
      snap.outgoingPeople('Pune').map((person) => person.id),
      isNot(contains(mumbai)),
    );
    expect(snap.incomingInterests('Pune').map((row) => row.person.id), [pune]);
    expect(snap.outgoingHomes('Pune').single.title, 'Room in Baner');
    expect(snap.outgoingHomes('Mumbai'), isEmpty);
    expect(snap.activeMatches('Pune').single.id, 'match-1');
    expect(snap.activeMatches('Mumbai'), isEmpty);
    expect(snap.matchedWith(pune, 'Pune'), isTrue);
    expect(snap.matchedWith(mumbai, 'Pune'), isFalse);
    expect(
      snap.incomingPeople('').map((person) => person.id),
      unorderedEquals([pune, mumbai]),
    );
    expect(
      snap.outgoingPeople('').map((person) => person.id),
      unorderedEquals([pune, mumbai]),
    );
    expect(snap.activeMatches(''), hasLength(1));
  });

  test('a listing interest keeps that listing', () {
    final snap = SocialSnapshot(
      selfId: me,
      live: true,
      likes: [
        SocialLike(
          id: 'in-1',
          actorId: pune,
          targetType: 'property',
          targetId: 'home-1',
          createdAt: now,
        ),
      ],
      people: {pune: const SocialPerson(id: pune, name: 'Asha', city: 'Pune')},
      homes: {
        'home-1': const SocialHome(
          id: 'home-1',
          title: '1BHK Baner',
          city: 'Pune',
          hostUserId: me,
        ),
      },
    );
    final row = snap.incomingInterests('Pune').single;
    expect(row.person.name, 'Asha');
    expect(row.home?.id, 'home-1');
    expect(row.home?.title, '1BHK Baner');
  });

  test(
    'mutual profile likes file a match under Roommates despite a room like',
    () {
      const host = '55555555-5555-5555-5555-555555555555';
      final t = DateTime.utc(2026, 12, 4);
      SocialLike like(String id, String actor, String type, String target) =>
          SocialLike(
            id: id,
            actorId: actor,
            targetType: type,
            targetId: target,
            createdAt: t,
          );
      final graph = SocialSnapshot(
        selfId: me,
        live: true,
        likes: [
          like('room', me, 'property', 'room-1'),
          like('mine', me, 'user', host),
          like('theirs', host, 'user', me),
          like('room-only', me, 'property', 'room-2'),
        ],
        people: {
          host: const SocialPerson(id: host, name: 'Host', city: 'Pune'),
          '66666666-6666-6666-6666-666666666666': const SocialPerson(
            id: '66666666-6666-6666-6666-666666666666',
            name: 'Other host',
            city: 'Pune',
          ),
        },
        homes: {
          'room-1': const SocialHome(
            id: 'room-1',
            title: 'Room in Gurukul',
            city: 'Pune',
            hostUserId: host,
          ),
          'room-2': const SocialHome(
            id: 'room-2',
            title: 'Room two',
            city: 'Pune',
            hostUserId: '66666666-6666-6666-6666-666666666666',
          ),
        },
        activeMatchIds: {
          host: 'match-1',
          '66666666-6666-6666-6666-666666666666': 'match-2',
        },
      );
      final pairs = {
        for (final pair in graph.activeMatches('')) pair.otherUserId: pair,
      };
      expect(pairs[host]!.home, isNotNull);
      expect(pairs[host]!.roommateMatch, isTrue);
      expect(
        pairs['66666666-6666-6666-6666-666666666666']!.roommateMatch,
        isFalse,
      );
    },
  );
}
