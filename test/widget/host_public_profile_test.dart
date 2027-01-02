import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/host_public_profile.dart';
import 'package:homizi/features/discovery/host_public_profile_page.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  test('demo host keeps listing signals and fills an empty bio', () {
    final listing = DemoCatalog.byId('lst_koramangala')!;
    final homes = [
      for (final home in DemoCatalog.listings)
        if (home.hostUserId == listing.hostUserId) home,
    ];
    final story = buildHostPublicStory(
      anchor: listing,
      homes: homes,
      signedIn: true,
      matchPercent: 100,
    );

    expect(story.name, 'Rohan M.');
    expect(story.roleLabel, 'Owner');
    expect(story.listingCount, 4);
    expect(story.ratingLabel, '4.8');
    expect(story.sampleBio, isTrue);
    expect(story.bio, contains('Koramangala'));
    expect(
      story.qualities.map((quality) => quality.label),
      containsAll(['Non-smoker', 'Pet friendly', 'Working professional']),
    );
    expect(story.matchPercent, 100);
    expect(
      story.qualities.map((quality) => quality.id),
      isNot(contains('vegetarian')),
    );
  });

  test('a real account with no bio does not get demo copy', () {
    const listing = Listing(
      id: 'lst_real',
      hostUserId: '11111111-2222-3333-4444-555555555555',
      title: '1 BHK in Bandra',
      city: 'Mumbai',
      locality: 'Bandra',
      rentInr: 45000,
      depositInr: 150000,
      furnishing: 'furnished',
      propertyType: 'apartment',
      hostDisplayName: 'Neel J.',
      hostOccupation: 'Architect',
      hostKind: 'Owner',
      amenities: ['Lift'],
      summary: 'A furnished home. The street stays off this card.',
    );
    final story = buildHostPublicStory(
      anchor: listing,
      homes: const [listing],
      signedIn: false,
      matchPercent: 80,
      facts: const HostProfileFacts(lifestyle: ['non_smoker', 'early_riser']),
    );

    expect(story.bio, isEmpty);
    expect(story.sampleBio, isFalse);
    expect(story.ratingLabel, isNull);
    expect(story.languages, isEmpty);
    expect(story.reviews, isEmpty);
    expect(story.matchPercent, isNull);
    expect(story.qualities.map((quality) => quality.label), [
      'Non-smoker',
      'Early riser',
    ]);
  });

  test('food and pet answers from the profile override listing flags', () {
    final listing = DemoCatalog.byId('lst_koramangala')!;
    final story = buildHostPublicStory(
      anchor: listing,
      homes: [listing],
      signedIn: true,
      matchPercent: 91,
      facts: const HostProfileFacts(
        bio: 'I design products and keep a quiet house in Koramangala.',
        food: 'Veg',
        pets: 'Not Allowed',
        languages: ['English', 'Hindi'],
      ),
    );

    expect(story.sampleBio, isFalse);
    expect(story.bio, contains('quiet house'));
    expect(story.languages, ['English', 'Hindi']);
    final ids = story.qualities.map((quality) => quality.id);
    expect(ids, contains('vegetarian'));
    expect(ids, isNot(contains('pet_friendly')));
  });

  testWidgets(
    'a same-city host opens the canvas Person page as a visitor',
    (tester) async {
      await _pump(tester, city: 'Bengaluru', signedIn: true);

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('listing-person-profile')), findsOneWidget);
      expect(find.byKey(const Key('profile-visitor')), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('+91'), findsNothing);
      expect(find.textContaining('@'), findsNothing);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets('a host in another city shows the canvas card, not the profile', (
    tester,
  ) async {
    await _pump(tester, city: 'Mumbai');

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const Key('listing-person-outside-city')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('listing-person-profile')), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    expect(
      find.text('HOMIZI shows people from your own city only.'),
      findsOneWidget,
    );
  });

  testWidgets('with no feed city the host profile stays hidden', (
    tester,
  ) async {
    await _pump(tester, city: '');

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('listing-person-unavailable')), findsOneWidget);
    expect(find.byKey(const Key('listing-person-profile')), findsNothing);
  });
}

class _SignedInTenant extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'meera.nair@homizi.in',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
    );
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required String city,
  bool signedIn = false,
  Listing? listing,
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedCityProvider.overrideWithValue(city),
        if (signedIn) sessionProvider.overrideWith(_SignedInTenant.new),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: HomiziTheme.light(),
        home: ListingPersonProfile(
          listing: listing ?? DemoCatalog.byId('lst_koramangala')!,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}
