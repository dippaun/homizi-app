import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/likes/liked_you.dart';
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
  });
}
