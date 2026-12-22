import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/owner/owner_home_hero.dart';
import 'package:homizi/features/owner/owner_models.dart';

OwnerListing _listing({required String id, required String chip}) =>
    OwnerListing(
      id: id,
      title: '2 BHK, Kharadi',
      locality: 'Kharadi',
      city: 'Pune',
      rentInr: 26000,
      status: chip == 'live' ? 'published' : chip,
      chip: chip,
      views: 23,
      saves: 4,
      interests: 6,
      visitRequests: 2,
    );

void main() {
  test('greeting follows the clock', () {
    expect(ownerGreeting(DateTime(2026, 12, 22, 9)), 'Good morning');
    expect(ownerGreeting(DateTime(2026, 12, 22, 14)), 'Good afternoon');
    expect(ownerGreeting(DateTime(2026, 12, 22, 20)), 'Good evening');
  });

  test('the hero picks the live listing first', () {
    final rows = [
      _listing(id: 'a', chip: 'draft'),
      _listing(id: 'b', chip: 'live'),
    ];
    expect(ownerHeroListing(rows)?.id, 'b');
    expect(ownerHeroListing(const []), isNull);
  });

  testWidgets('the hero shows the owner listing from their data', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OwnerHomeHero(
            listings: [_listing(id: 'b', chip: 'live')],
            now: DateTime(2026, 12, 22, 20),
          ),
        ),
      ),
    );
    expect(find.text('Good evening'), findsOneWidget);
    final line = tester.widget<Text>(
      find.byKey(const Key('owner-home-hero-line')),
    );
    expect(line.data, contains('2 BHK, Kharadi · ₹26,000'));
    expect(find.text('YOUR LISTING · LIVE'), findsOneWidget);
  });
}
