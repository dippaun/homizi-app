import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/demo_discovery_gateway.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/discovery_gateway.dart';
import 'package:homizi/features/discovery/discovery_providers.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/search_properties/search_properties_screen.dart';

import '../../fixtures/search_wizard.dart';

/// What the live Supabase gateway does with no session: every read throws
/// before any query, because `properties` has no anon read.
class _SignedOutSupabase implements DiscoveryGateway {
  var loads = 0;

  Never _signIn() =>
      throw const DiscoveryFailure('Sign in before browsing homes.');

  @override
  DiscoveryState? get cachedOrNull => null;

  @override
  Future<DiscoveryState> load() async {
    loads++;
    _signIn();
  }

  @override
  Future<List<Listing>> searchListings(ListingFilters filters) async =>
      _signIn();

  @override
  Future<Listing?> listingById(String id) async => _signIn();

  @override
  Future<PreciseAddress> preciseAddress(String propertyId) async => _signIn();

  @override
  Future<String> likeListing(Listing listing) async => _signIn();

  @override
  Future<String> passListing(Listing listing) async => _signIn();

  @override
  Future<String> undoListing(Listing listing) async => _signIn();

  @override
  Future<String> saveListing(Listing listing) async => _signIn();

  @override
  Future<String> unsaveListing(String listingId) async => _signIn();

  @override
  Future<String> shareOwnContact(String matchId, String scope) async =>
      _signIn();

  @override
  Future<String> stopSharingOwnContact(String matchId) async => _signIn();
}

/// A remote that refuses the full feed but answers the filtered search, the
/// way published-public homes are readable without a session.
class _PublicSearchOnly extends _SignedOutSupabase {
  final _published = DemoDiscoveryGateway();
  var searches = 0;

  @override
  Future<List<Listing>> searchListings(ListingFilters filters) async {
    searches++;
    return _published.searchListings(filters);
  }
}

GoRouter _router() => GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const Scaffold(body: Text('home')),
    ),
    GoRoute(
      path: RoutePaths.searchStart,
      builder: (context, state) => const SearchPropertiesScreen(),
    ),
    GoRoute(
      path: RoutePaths.searchMatches,
      builder: (context, state) => const SearchMatchesScreen(),
    ),
  ],
);

Future<void> _findHomes(WidgetTester tester, DiscoveryGateway gateway) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      discoveryGatewayProvider.overrideWithValue(gateway),
      locationServiceProvider.overrideWithValue(WizardPlaces()),
    ],
  );
  addTearDown(container.dispose);
  final router = _router();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  unawaited(router.push(RoutePaths.searchStart));
  await tester.pumpAndSettle();
  await completeSearchWizard(tester);
  await tapSearch(tester, find.byKey(const Key('search-find-matches')));
  // The deck's hint animation loops, so pump a bounded time, not settle.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  // #183 (09a512e) stopped mixing bundled sample homes into the guest feed.
  // A guest load still never surfaces the signed-out error; it is empty.
  test(
    'a guest load does not fail and no longer falls back to sample homes',
    () async {
      final remote = _SignedOutSupabase();
      final bare = ProviderContainer(
        overrides: [discoveryGatewayProvider.overrideWithValue(remote)],
      );
      addTearDown(bare.dispose);
      await bare.read(discoveryProvider.notifier).refresh();
      expect(
        bare.read(discoveryProvider).error,
        'Sign in before browsing homes.',
      );
      expect(bare.read(discoveryProvider).listings, isEmpty);

      final guest = GuestBrowseDiscovery(
        remote,
        DemoDiscoveryGateway(),
        signedIn: () => false,
      );
      final fixed = ProviderContainer(
        overrides: [discoveryGatewayProvider.overrideWithValue(guest)],
      );
      addTearDown(fixed.dispose);
      final loadsBefore = remote.loads;
      await fixed.read(discoveryProvider.notifier).refresh();
      expect(fixed.read(discoveryProvider).error, isNull);
      expect(fixed.read(discoveryProvider).listings, isEmpty);
      expect(fixed.read(discoveryProvider).sample, isFalse);
      expect(remote.loads, loadsBefore);
      expect(
        await guest.searchListings(const ListingFilters(city: 'Ahmedabad')),
        isEmpty,
      );
    },
  );

  test('a signed-in person always reads Supabase', () async {
    final remote = _SignedOutSupabase();
    final gateway = GuestBrowseDiscovery(
      remote,
      DemoDiscoveryGateway(),
      signedIn: () => true,
    );
    await expectLater(gateway.load(), throwsA(isA<DiscoveryFailure>()));
    expect(remote.loads, 1);
  });

  // #116 (f1f8294) removed the "Homes could not be loaded" banner: Find opens
  // the matches deck straight away and a failed load ends on the empty state.
  testWidgets(
    'a failing gateway opens matches on the empty state, not an error',
    (tester) async {
      await _findHomes(tester, _SignedOutSupabase());
      // No cards, so nothing loops: let the loading gate finish.
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-error')), findsNothing);
      expect(find.textContaining('Homes could not be loaded'), findsNothing);
      expect(find.byKey(const Key('search-matches-screen')), findsOneWidget);
      expect(find.text('No homes match your search'), findsOneWidget);
      expect(find.byKey(const Key('search-saved-count')), findsNothing);
      expect(find.byKey(const Key('best-match-hint')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a guest finishing the wizard sees matching homes', (
    tester,
  ) async {
    final remote = _PublicSearchOnly();
    await _findHomes(
      tester,
      GuestBrowseDiscovery(
        remote,
        DemoDiscoveryGateway(),
        signedIn: () => false,
      ),
    );
    expect(remote.searches, greaterThan(0));
    expect(find.byKey(const Key('search-error')), findsNothing);
    expect(find.byKey(const Key('search-matches-screen')), findsOneWidget);
    expect(find.byKey(const Key('search-saved-count')), findsOneWidget);
    expect(find.text('No homes match your search'), findsNothing);
    expect(find.byKey(const Key('search-guest-note')), findsNothing);
    expect(find.byKey(const Key('best-match-hint')), findsOneWidget);
    expect(find.byKey(const Key('match-skip')), findsNothing);
    expect(find.byKey(const Key('match-interested')), findsNothing);
    expect(find.text('Open matches'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
