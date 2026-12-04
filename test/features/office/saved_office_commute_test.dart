import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/matching/match_inputs.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/search_properties/search_draft.dart';

void main() {
  test(
    'an empty remote office list keeps this account\'s saved workplace',
    () async {
      final saved = _office();
      final repo = OfficeRepository(
        local: MemoryOfficeStore([saved]),
        remote: const _EmptyRemote(),
      );
      await repo.load();
      expect(repo.primary?.label, 'Navrangpura, Ahmedabad');
      expect(repo.primary?.hasCoordinates, isTrue);
    },
  );

  test('company and office place share one line', () {
    expect(
      workplaceLine(
        officeLabel: 'Navrangpura, Ahmedabad',
        company: 'Homizi Studio',
      ),
      'Homizi Studio · Navrangpura, Ahmedabad',
    );
    expect(
      workplaceLine(officeLabel: 'Homizi Studio', company: 'Homizi Studio'),
      'Homizi Studio',
    );
  });

  test('matching commute uses the saved office pin', () {
    final office = _office();
    final seeker = seekerFromSearch(
      const PropertySearch(
        placeQuery: 'Ahmedabad',
        budgetMinInr: 10000,
        budgetMaxInr: 20000,
        useOffice: true,
      ),
      office: office,
    );
    expect(seeker.officeLatitude, office.latitude);
    expect(seeker.officeLongitude, office.longitude);
    final withOffice = scoreMatch(
      seeker: seeker,
      subject: const MatchSubject(
        rentInr: 15000,
        city: 'Ahmedabad',
        locality: 'Paldi',
        latitude: 23.011,
        longitude: 72.57,
      ),
      computedAt: DateTime.utc(2026, 8, 1),
    );
    final without = scoreMatch(
      seeker: const SeekerMatchInput(
        budgetMinInr: 10000,
        budgetMaxInr: 20000,
        city: 'Ahmedabad',
      ),
      subject: const MatchSubject(
        rentInr: 15000,
        city: 'Ahmedabad',
        locality: 'Paldi',
        latitude: 23.011,
        longitude: 72.57,
      ),
      computedAt: DateTime.utc(2026, 8, 1),
    );
    final commute = withOffice.factor(MatchFactorId.commute)!;
    expect(commute.gap, MatchGap.none);
    expect(commute.detail.toLowerCase(), contains('office'));
    expect(commute.detail.toLowerCase(), contains('km'));
    expect(
      without.factor(MatchFactorId.commute)!.detail.toLowerCase(),
      isNot(contains('office')),
    );
  });

  testWidgets('a saved office shows the commute card instead of Add office', (
    tester,
  ) async {
    final repo = OfficeRepository(
      local: MemoryOfficeStore([_office()]),
      remote: const SkippingOfficeRemote(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [officeRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: ListingOfficeCommute(
              point: const GeoPoint(23.011, 72.57),
              place: 'Paldi, Ahmedabad',
              onMeasured: (minutes, maxMinutes) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('listing-add-office')), findsNothing);
    expect(find.byKey(const Key('listing-saved-office')), findsOneWidget);
    expect(find.text('Navrangpura, Ahmedabad'), findsOneWidget);
    expect(find.byKey(const Key('listing-commute-map')), findsOneWidget);
    expect(find.textContaining('Car'), findsWidgets);
    expect(find.textContaining('Transit'), findsWidgets);
    expect(find.textContaining('km'), findsWidgets);
  });
}

OfficeLocation _office() {
  return const OfficeLocation(
    id: 'office-1',
    label: 'Navrangpura, Ahmedabad',
    transport: TransportMode.car,
    maxCommuteMinutes: 30,
    latitude: 23.037,
    longitude: 72.566,
    primary: true,
  );
}

class _EmptyRemote implements OfficeRemote {
  const _EmptyRemote();

  @override
  Future<List<OfficeLocation>?> load() async => const [];

  @override
  Future<bool> write(List<OfficeLocation> offices) async => true;
}
