import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/likes/liked_you.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/owner/owner_rules.dart';

void main() {
  test('a row from list_liked_me reads safely', () {
    final person = LikedYou.fromRow({
      'user_id': 'a1',
      'name': ' Priya ',
      'avatar_path': 'assets/avatars/avatar_01.webp',
      'city': 'Pune',
      'kind': 'host',
      'liked_at': '2026-12-14T10:00:00Z',
    });
    expect(person.name, 'Priya');
    expect(person.avatarUrl, isEmpty, reason: 'only a web address is a photo');
    expect(person.host, isTrue);
    expect(likedAgo(person.likedAt, DateTime.utc(2026, 12, 14, 13)), '3h ago');
  });

  testWidgets('with no likes the tab says what will appear', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [likedYouProvider.overrideWith((ref) async => const [])],
        child: const MaterialApp(home: Scaffold(body: LikedYouPane())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No new likes yet'), findsOneWidget);
  });

  SocialSnapshot graph({
    List<SocialLike> likes = const [],
    Map<String, String> matches = const {},
  }) => SocialSnapshot(
    selfId: 'owner',
    live: true,
    likes: likes,
    people: const {
      'tenant': SocialPerson(id: 'tenant', name: 'Asha', city: 'Pune'),
    },
    homes: const {
      'home': SocialHome(
        id: 'home',
        title: 'Flat in Kothrud, Pune',
        city: 'Pune',
        hostUserId: 'owner',
      ),
    },
    activeMatchIds: matches,
  );

  final homeLike = SocialLike(
    id: 'l1',
    actorId: 'tenant',
    targetType: 'property',
    targetId: 'home',
    createdAt: DateTime.utc(2026, 12, 14, 12),
  );

  test('someone who liked your home shows in Liked you', () {
    final rows = mergeLikedYou(const [], graph(likes: [homeLike]), 'Pune');
    expect(rows, hasLength(1));
    expect(rows.single.userId, 'tenant');
    expect(rows.single.name, 'Asha');
    expect(rows.single.homeTitle, 'Flat in Kothrud, Pune');
  });

  test('a match or someone you liked back leaves Liked you', () {
    expect(
      mergeLikedYou(
        const [],
        graph(likes: [homeLike], matches: {'tenant': 'm1'}),
        'Pune',
      ),
      isEmpty,
    );
    final likedBack = SocialLike(
      id: 'l2',
      actorId: 'owner',
      targetType: 'user',
      targetId: 'tenant',
      createdAt: DateTime.utc(2026, 12, 14, 13),
    );
    expect(
      mergeLikedYou(const [], graph(likes: [homeLike, likedBack]), 'Pune'),
      isEmpty,
    );
  });

  test('a person the server already listed is not shown twice', () {
    final server = LikedYou.fromRow({
      'user_id': 'tenant',
      'name': 'Asha',
      'kind': 'flatmate',
      'liked_at': '2026-12-14T10:00:00Z',
    });
    final rows = mergeLikedYou([server], graph(likes: [homeLike]), 'Pune');
    expect(rows, hasLength(1));
  });

  test('leads move through real stages', () {
    expect(ownerLeadStages, [
      'new',
      'replied',
      'visit_booked',
      'agreed',
      'rented',
      'closed',
    ]);
    expect(ownerLeadStatusLabel('visit_booked'), 'Visit booked');
    expect(isOwnerLeadStatus('agreed'), isTrue);
    expect(ownerLeadIsBooked('visit_booked'), isTrue);
    expect(ownerLeadIsBooked('agreed'), isTrue);
    expect(ownerLeadIsBooked('rented'), isTrue);
    expect(ownerLeadIsBooked('new'), isFalse);
    expect(ownerLeadIsBooked('replied'), isFalse);
  });
}
