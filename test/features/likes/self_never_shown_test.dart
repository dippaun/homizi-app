import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/likes/like_repository.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shell/role_nav.dart';

void main() {
  const me = '11111111-1111-4111-8111-111111111111';
  const other = '22222222-2222-4222-8222-222222222222';

  test(
    'liking or passing your own profile is refused before any call',
    () async {
      final calls = <String>[];
      final repo = LikeRepository(
        viewerId: me,
        call: (name, params) async {
          calls.add(name);
          return {'ok': true};
        },
      );
      final like = await repo.likeUser(me);
      final pass = await repo.passUser(me);
      expect(like.ok, isFalse);
      expect(pass.ok, isFalse);
      expect(calls, isEmpty);
      final fine = await repo.likeUser(other);
      expect(fine.ok, isTrue);
      expect(calls, isNotEmpty);
    },
  );

  test('a like of yourself already on file is not listed', () {
    final now = DateTime.utc(2026, 12, 9);
    final graph = SocialSnapshot(
      selfId: me,
      live: true,
      likes: [
        SocialLike(
          id: 'self',
          actorId: me,
          targetType: 'user',
          targetId: me,
          createdAt: now,
        ),
        SocialLike(
          id: 'other',
          actorId: me,
          targetType: 'user',
          targetId: other,
          createdAt: now,
        ),
      ],
      people: const {
        me: SocialPerson(id: me, name: 'Me', city: 'Ahmedabad'),
        other: SocialPerson(id: other, name: 'Other', city: 'Ahmedabad'),
      },
    );
    final ids = [for (final p in graph.outgoingPeople('Ahmedabad')) p.id];
    expect(ids, [other]);
  });

  test('flatmate mode shows people only: Home, Roommate, Chats, Profile', () {
    final bar = destinationsFor(
      HomiziRole.tenant,
      signedIn: true,
      flatmate: true,
    );
    expect(
      [for (final d in bar) d.label],
      ['Home', 'Roommate', 'Chats', 'Profile'],
    );
    final flats = destinationsFor(HomiziRole.tenant, signedIn: true);
    expect(flats.any((d) => d.label == 'Search'), isTrue);
  });

  test(
    'a flatmate who also searches flats gets Home, Search and Roommates',
    () {
      final bar = destinationsFor(
        HomiziRole.roommate,
        signedIn: true,
        flatsAlso: true,
      );
      final labels = [for (final d in bar) d.label];
      expect(labels, containsAll(['Home', 'Search', 'Roommates', 'Chats']));
    },
  );
}
