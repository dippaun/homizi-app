import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/broker/broker_listings_screen.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/demo_owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';

void main() {
  testWidgets('a broker deletes a draft and lands back on My listings', (
    tester,
  ) async {
    final gateway = _BrokerGateway([
      _listing('draft-1', 'draft'),
      _listing('live-1', 'published'),
    ]);
    await _pump(tester, gateway, RoutePaths.brokerListing('draft-1'));

    final delete = find.byKey(const Key('broker-listing-delete-draft'));
    await tester.scrollUntilVisible(delete, 200);
    expect(delete, findsOneWidget);
    await tester.tap(delete);
    await _settle(tester);

    expect(find.byKey(const Key('delete-listing-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete-listing-confirm')));
    await _settle(tester);

    expect(gateway.actions, ['draft-1:delete_draft']);
    expect(find.byKey(const Key('broker-listings-screen')), findsOneWidget);
    expect(find.text('Draft deleted'), findsOneWidget);
    // The list was read again and the draft is gone.
    expect(find.text('Home live-1'), findsOneWidget);
    expect(find.text('Home draft-1'), findsNothing);
  });

  testWidgets('Keep it leaves the draft alone', (tester) async {
    final gateway = _BrokerGateway([_listing('draft-1', 'draft')]);
    await _pump(tester, gateway, RoutePaths.brokerListing('draft-1'));

    final delete = find.byKey(const Key('broker-listing-delete-draft'));
    await tester.scrollUntilVisible(delete, 200);
    await tester.tap(delete);
    await _settle(tester);
    await tester.tap(find.text('Keep it'));
    await _settle(tester);

    expect(gateway.actions, isEmpty);
    expect(find.byKey(const Key('broker-listing-screen')), findsOneWidget);
  });

  testWidgets('a live listing has no Delete draft button', (tester) async {
    final gateway = _BrokerGateway([_listing('live-1', 'published')]);
    await _pump(tester, gateway, RoutePaths.brokerListing('live-1'));

    expect(find.byKey(const Key('broker-listing-edit')), findsOneWidget);
    expect(find.byKey(const Key('broker-listing-delete-draft')), findsNothing);
  });
}

Future<void> _pump(
  WidgetTester tester,
  _BrokerGateway gateway,
  String start,
) async {
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(
        path: RoutePaths.brokerListings,
        builder: (context, state) => const BrokerListingsScreen(),
      ),
      GoRoute(
        path: '${RoutePaths.brokerListings}/:id',
        builder: (context, state) =>
            BrokerListingScreen(listingId: state.pathParameters['id']!),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [ownerGatewayProvider.overrideWithValue(gateway)],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await _settle(tester);
}

/// The listing card's photo keeps animating, so pumpAndSettle never ends.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

OwnerListing _listing(String id, String status) {
  return OwnerListing(
    id: id,
    title: 'Home $id',
    locality: 'Baner',
    city: 'Pune',
    rentInr: 22000,
    status: status,
    chip: status == 'published' ? 'live' : status,
    views: 0,
    saves: 0,
    interests: 0,
    visitRequests: 0,
  );
}

class _BrokerGateway extends DemoOwnerGateway {
  _BrokerGateway(this.rows) : super(DemoListingMemory());

  final List<OwnerListing> rows;
  final actions = <String>[];

  @override
  Future<List<OwnerListing>> myListings() async => List.of(rows);

  @override
  Future<String> act(String propertyId, String action) async {
    actions.add('$propertyId:$action');
    if (action == 'delete_draft') {
      rows.removeWhere((row) => row.id == propertyId);
    }
    return 'Draft deleted';
  }
}
