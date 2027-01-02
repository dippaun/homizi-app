import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

import '../../fixtures/filters_flow.dart';
import '../../fixtures/tenant_session.dart';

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

class _Guest extends SessionController {
  @override
  SessionState build() => const SessionState(phase: SessionPhase.signedOut);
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

Future<void> _showHomes(
  WidgetTester tester,
  DiscoveryGateway gateway, {
  SessionController Function() session = TenantSession.new,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      discoveryGatewayProvider.overrideWithValue(gateway),
      sessionProvider.overrideWith(session),
      propertySearchStoreProvider.overrideWithValue(MemorySearchStore()),
    ],
  );
  addTearDown(container.dispose);
  final router = filtersRouter();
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
  unawaited(router.push(RoutePaths.filters));
  await pumpUntil(
    tester,
    find.byKey(const Key('filters-screen')),
    orElse: find.byKey(const Key('search-tenant-prompt')),
  );
  if (find.byKey(const Key('filters-show')).evaluate().isEmpty) {
    return;
  }
  await tapFilter(tester, const Key('filters-show'));
  await pumpUntil(tester, find.byKey(const Key('results-stub')));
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

  // #116 (f1f8294) removed the "Homes could not be loaded" banner. Since
  // Jan 2027 Show homes on the canvas Filters opens the Search tab results
  // straight away, and a failed load never blocks it with an error.
  testWidgets('a failing gateway still opens the results, not an error', (
    tester,
  ) async {
    await _showHomes(tester, _SignedOutSupabase());
    expect(find.byKey(const Key('search-error')), findsNothing);
    expect(find.textContaining('Homes could not be loaded'), findsNothing);
    expect(find.byKey(const Key('results-stub')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Home search is for tenants. A guest reaching Filters is asked to sign
  // in as one instead of seeing a search they cannot save.
  testWidgets('a guest opening Filters is asked to sign in as a tenant', (
    tester,
  ) async {
    final remote = _PublicSearchOnly();
    await _showHomes(
      tester,
      GuestBrowseDiscovery(
        remote,
        DemoDiscoveryGateway(),
        signedIn: () => false,
      ),
      session: _Guest.new,
    );
    expect(find.byKey(const Key('search-error')), findsNothing);
    expect(find.byKey(const Key('search-tenant-prompt')), findsOneWidget);
    expect(find.byKey(const Key('search-pick-tenant')), findsOneWidget);
    expect(find.text('Sign in as a tenant'), findsOneWidget);
    expect(find.byKey(const Key('results-stub')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
