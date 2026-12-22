import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/location/location_service.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/chat/opened_direct_chats.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/listing_detail_screen.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  test('office commute formats a measured drive and nothing else', () {
    expect(
      formatOfficeCommute(
        CommuteEstimate.measured(
          mode: TransportMode.car,
          distanceMeters: 5800,
          durationSeconds: 18 * 60,
        ),
      ),
      '18 min (5.8 km)',
    );
    expect(
      formatOfficeCommute(CommuteEstimate.unavailable(TransportMode.car)),
      distanceUnavailableLabel,
    );
  });

  test('why this matches uses the scorer, not a fixed sentence', () {
    final listing = DemoCatalog.byId('lst_koramangala')!;
    final match = scoreListingMatch(
      requirement: demoTenantRequirement,
      listing: listing,
    );
    final lines = whyThisMatches(match: match, listing: listing);
    expect(lines, contains('Budget is ideal'));
    expect(lines, contains('Fully furnished'));
    expect(lines, isNot(contains('Close to office')));

    final withOffice = whyThisMatches(
      match: match,
      listing: listing,
      commuteMinutes: 18,
      maxCommuteMinutes: 30,
    );
    expect(withOffice.first, 'Budget is ideal');
    expect(withOffice, isNot(contains('Close to office')));
    expect(withOffice, contains('Fully furnished'));
  });

  testWidgets(
    'listing detail shows the reference sections',
    (tester) async {
      await _pump(
        tester,
        'lst_koramangala',
        const Size(390, 900),
        signedIn: true,
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('listing-back')), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.text('1/6'), findsOneWidget);
      expect(find.text('Living room photo'), findsWidgets);
      expect(find.text('Sunlit 2BHK in Koramangala'), findsOneWidget);
      expect(find.byKey(const Key('listing-why-match')), findsOneWidget);
      expect(find.byKey(const Key('why-match-icons')), findsOneWidget);
      expect(find.byKey(const Key('listing-detail-place')), findsOneWidget);
      expect(find.textContaining('Koramangala, Bengaluru'), findsWidgets);
      expect(find.textContaining('₹ 22,000'), findsOneWidget);
      expect(find.textContaining('/ month'), findsOneWidget);
      expect(find.textContaining('Maintenance'), findsOneWidget);
      expect(find.byKey(const Key('listing-spec-bhk')), findsOneWidget);
      expect(find.byKey(const Key('listing-spec-furnishing')), findsOneWidget);
      expect(find.byKey(const Key('listing-spec-baths')), findsOneWidget);
      expect(find.byKey(const Key('listing-spec-area')), findsOneWidget);
      expect(find.text('Amenities'), findsOneWidget);
      expect(find.text('Lift'), findsOneWidget);
      expect(find.text('Power Backup'), findsOneWidget);
      expect(find.text('Parking'), findsWidgets);
      expect(find.byKey(const Key('listing-office-commute')), findsOneWidget);
      expect(find.text('Add office'), findsOneWidget);
      expect(find.byKey(const Key('listing-nearby-places')), findsOneWidget);
      expect(find.byKey(const Key('listing-area-map')), findsOneWidget);
      expect(find.text('Rohan M.'), findsWidgets);
      expect(find.text('Verified Host'), findsOneWidget);
      expect(find.byKey(const Key('listing-view-profile')), findsOneWidget);
      expect(find.text('HOMIZI AI brief'), findsOneWidget);
      expect(find.byKey(const Key('listing-skip')), findsNothing);
      expect(find.byKey(const Key('listing-save')), findsOneWidget);
      expect(find.byKey(const Key('interested-button')), findsOneWidget);
      expect(find.text('Book a visit'), findsOneWidget);
      expect(find.text('Message'), findsOneWidget);
      expect(find.byIcon(Icons.flag_outlined), findsNothing);
      expect(find.text('Listing'), findsNothing);
      expect(
        find.text('The street address appears after a visit is agreed.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('contact-gate')), findsOneWidget);
      expect(find.textContaining('+91'), findsNothing);
      expect(find.textContaining('@'), findsNothing);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'rooms and flatmate posts use the same detail screen',
    (tester) async {
      for (final id in ['lst_baner', 'lst_kothrud', 'lst_indirapuram']) {
        await _pump(tester, id, const Size(390, 900));
        expect(tester.takeException(), isNull);
        expect(find.byType(ListingDetailScreen), findsOneWidget);
        expect(find.byKey(const Key('listing-hero')), findsOneWidget);
        expect(find.byKey(const Key('listing-specs')), findsOneWidget);
        expect(find.byKey(const Key('listing-amenities')), findsOneWidget);
        expect(find.byKey(const Key('interested-button')), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
      }
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets('the detail stays inside a narrow phone width', (tester) async {
    await _pump(tester, 'lst_koramangala', const Size(360, 800));
    expect(tester.takeException(), isNull);
    expect(find.text('Book a visit'), findsOneWidget);
    expect(find.text('Message'), findsWidgets);
  });

  testWidgets('the menu saves and skips; the heart sends the interest', (
    tester,
  ) async {
    await _pump(
      tester,
      'lst_koramangala',
      const Size(800, 900),
      verified: true,
    );

    await tester.tap(find.byKey(const Key('listing-more')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('listing-save-list')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Saved on this device.'), findsOneWidget);
    ScaffoldMessenger.of(
      tester.element(find.byKey(const Key('listing-save'))),
    ).hideCurrentSnackBar();
    await tester.pump();

    await tester.tap(find.byKey(const Key('listing-more')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('listing-skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Pass kept on this device. An existing match stays in place.'),
      findsOneWidget,
    );
    ScaffoldMessenger.of(
      tester.element(find.byKey(const Key('listing-save'))),
    ).hideCurrentSnackBar();
    await tester.pump();

    // The heart is the old "I'm Interested": the same like.
    await tester.tap(find.byKey(const Key('listing-save')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // The page stays open and confirms the interest on the bar.
    expect(find.byKey(const Key('interest-note')), findsOneWidget);
    expect(find.textContaining('Interest sent'), findsWidgets);
    expect(
      find.descendant(
        of: find.byKey(const Key('listing-save')),
        matching: find.byIcon(Icons.favorite_rounded),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('+91'), findsNothing);
    expect(find.textContaining('@'), findsNothing);
  });

  testWidgets('Book a visit before a match sends the interest first', (
    tester,
  ) async {
    await _pump(
      tester,
      'lst_koramangala',
      const Size(800, 900),
      verified: true,
    );

    await tester.tap(find.byKey(const Key('interested-button')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.text('Interest sent, you can book once the owner accepts.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('listing-save')),
        matching: find.byIcon(Icons.favorite_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'report stays in the overflow menu and office can be added',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/listing/lst_koramangala',
        routes: [
          GoRoute(
            path: '/listing/:id',
            builder: (context, state) => ListingDetailScreen(
              listingId: state.pathParameters['id'] ?? '',
            ),
          ),
          GoRoute(
            path: RoutePaths.report,
            builder: (context, state) =>
                const Scaffold(body: Text('Report listing')),
          ),
          GoRoute(
            path: RoutePaths.office,
            builder: (context, state) =>
                const Scaffold(body: Text('Add your office')),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: HomiziTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('listing-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('listing-report')), findsOneWidget);
      await tester.tap(find.byKey(const Key('listing-report')));
      await tester.pumpAndSettle();
      expect(find.text('Report listing'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('listing-add-office')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listing-add-office')));
      await tester.pumpAndSettle();
      expect(find.text('Add your office'), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'nearby card opens the shared nearby page',
    (tester) async {
      await _pump(tester, 'lst_koramangala', const Size(390, 900));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('listing-nearby-places')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Metro'), findsWidgets);
      expect(find.textContaining('Mall'), findsWidgets);
      expect(find.textContaining('hospital'), findsWidgets);

      await tester.ensureVisible(
        find.byKey(const Key('listing-nearby-places')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('listing-nearby-places')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('nearby-places-page')), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'a saved office shows the measured drive',
    (tester) async {
      final repo = OfficeRepository(
        local: MemoryOfficeStore([
          const OfficeLocation(
            id: 'office-1',
            label: 'Manyata Tech Park',
            transport: TransportMode.car,
            maxCommuteMinutes: 30,
            latitude: 13.048,
            longitude: 77.621,
            primary: true,
          ),
        ]),
        remote: const SkippingOfficeRemote(),
      );
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            officeRepositoryProvider.overrideWithValue(repo),
            locationServiceProvider.overrideWithValue(_MeasuredLocation()),
          ],
          child: MaterialApp(
            theme: HomiziTheme.light(),
            home: const ListingDetailScreen(listingId: 'lst_koramangala'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('listing-office-commute')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Car 18 min'), findsOneWidget);
      expect(find.text('Add office'), findsNothing);
      expect(find.text('Close to office'), findsNothing);
      expect(find.byKey(const Key('why-match-icons')), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets('the office commute shows time, distance and travel mode', (
    tester,
  ) async {
    final repo = OfficeRepository(
      local: MemoryOfficeStore([
        const OfficeLocation(
          id: 'office-1',
          label: 'Manyata Tech Park',
          transport: TransportMode.twoWheeler,
          maxCommuteMinutes: 30,
          latitude: 13.048,
          longitude: 77.621,
          primary: true,
        ),
      ]),
      remote: const SkippingOfficeRemote(),
    );
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          officeRepositoryProvider.overrideWithValue(repo),
          locationServiceProvider.overrideWithValue(_MeasuredLocation()),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: Scaffold(
            body: ListingOfficeCommute(
              point: const GeoPoint(12.935, 77.624),
              place: 'Koramangala, Bengaluru',
              onMeasured: (minutes, max) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('18 min (5.8 km) · Two Wheeler'), findsOneWidget);
  });

  testWidgets(
    'a phone-verified member messages the poster without a sheet',
    (tester) async {
      await _pump(
        tester,
        'lst_koramangala',
        const Size(390, 1400),
        phoneVerified: true,
      );

      await tester.ensureVisible(find.text('Message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Message'));
      await tester.pumpAndSettle();

      expect(find.text('Verify to continue'), findsNothing);
      expect(find.byKey(const Key('direct-chat-screen')), findsOneWidget);
      final opened = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('direct-chat-screen'))),
      ).read(openedDirectChatsProvider);
      expect(opened.single.otherUserId, 'demo-host-rohan');
      expect(opened.single.name, 'Rohan M.');
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}

class _PhoneVerifiedTenant extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: '+919999999999',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
      phoneVerified: true,
      phoneE164: '+919999999999',
    );
  }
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
  WidgetTester tester,
  String id,
  Size size, {
  bool verified = false,
  bool signedIn = false,
  bool phoneVerified = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (phoneVerified)
          sessionProvider.overrideWith(_PhoneVerifiedTenant.new)
        else if (signedIn)
          sessionProvider.overrideWith(_SignedInTenant.new),
        if (verified) ownVerificationProvider.overrideWith(VerifiedSession.new),
      ],
      child: MaterialApp(
        theme: HomiziTheme.light(),
        home: ListingDetailScreen(listingId: id),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

class _MeasuredLocation implements LocationService {
  @override
  bool get mapsEnabled => true;

  @override
  GeoFix? get lastKnownPoint => null;

  @override
  Future<LocationAccess> requestAccess() async => LocationAccess.unavailable;

  @override
  Future<GeoFix?> currentPosition() async => null;

  @override
  Future<List<PlaceSuggestion>> searchPlaces(
    String query, {
    GeoFix? near,
    String? sessionToken,
    List<String> includedPrimaryTypes = const [],
    double? biasRadiusMeters,
  }) async => const [];

  @override
  Future<PlaceSuggestion> resolvePlace(
    PlaceSuggestion suggestion, {
    String? sessionToken,
  }) async => suggestion;

  @override
  Future<PlaceSuggestion?> reverseGeocode(GeoFix point) async => null;

  @override
  Future<NearbyResult> nearbyPlaces(
    GeoFix? origin, {
    double radiusMeters = 1500,
  }) async => NearbyResult.manual;

  @override
  Future<CommuteEstimate> commute({
    required PlaceEndpoint origin,
    required PlaceEndpoint destination,
    required TransportMode mode,
  }) async {
    return CommuteEstimate.measured(
      mode: TransportMode.car,
      distanceMeters: 5800,
      durationSeconds: 18 * 60,
    );
  }
}
