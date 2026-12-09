import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/home/home_role_section.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/demo_owner_gateway.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';

void main() {
  test('only leads still marked new are counted', () {
    expect(newLeadCount(const []), 0);
    expect(
      newLeadCount([
        _lead('a', 'new'),
        _lead('b', 'replied'),
        _lead('c', 'closed'),
        _lead('d', 'new'),
      ]),
      2,
    );
  });

  testWidgets('Home shows new leads and the badge opens Leads', (tester) async {
    final gateway = _LeadsGateway({
      'p1': [_lead('a', 'new'), _lead('b', 'replied')],
      'p2': [_lead('c', 'new'), _lead('d', 'closed'), _lead('e', 'new')],
    });
    await _pump(tester, gateway, showLeads: true);

    final badge = find.byKey(const Key('home-new-leads'));
    expect(badge, findsOneWidget);
    expect(find.text('3 new leads'), findsOneWidget);

    // Brand orange with ink text, never white.
    final fill = tester.widget<Material>(
      find.ancestor(of: badge, matching: find.byType(Material)).first,
    );
    expect(fill.color, HomiziColors.logoOrange);
    final text = tester.widget<Text>(find.text('3 new leads'));
    expect(text.style?.color, HomiziColors.ink);

    // The owner replies to one lead while in Leads; Home shows 2 on return.
    gateway.rows['p1'] = [_lead('a', 'replied'), _lead('b', 'replied')];
    await tester.tap(badge);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('leads-page')), findsOneWidget);

    final router = GoRouter.of(
      tester.element(find.byKey(const Key('leads-page'))),
    );
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('2 new leads'), findsOneWidget);
  });

  testWidgets('one new lead reads singular', (tester) async {
    await _pump(
      tester,
      _LeadsGateway({
        'p1': [_lead('a', 'new')],
      }),
      showLeads: true,
    );
    expect(find.text('1 new lead'), findsOneWidget);
  });

  testWidgets('no badge with no new leads or for a non-lister role', (
    tester,
  ) async {
    await _pump(
      tester,
      _LeadsGateway({
        'p1': [_lead('a', 'replied')],
      }),
      showLeads: true,
    );
    expect(find.byKey(const Key('home-new-leads')), findsNothing);

    await _pump(
      tester,
      _LeadsGateway({
        'p1': [_lead('a', 'new')],
      }),
      showLeads: false,
    );
    expect(find.byKey(const Key('home-new-leads')), findsNothing);
  });
}

Future<void> _pump(
  WidgetTester tester,
  OwnerGateway gateway, {
  required bool showLeads,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: ListView(
            children: [HomeMyListings(broker: false, showLeads: showLeads)],
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.hostLeads,
        builder: (context, state) =>
            const Scaffold(key: Key('leads-page'), body: Text('Leads')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      // A new scope per pump so each case reads its own gateway.
      key: UniqueKey(),
      overrides: [ownerGatewayProvider.overrideWithValue(gateway)],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

OwnerLead _lead(String id, String status) {
  return OwnerLead(
    id: id,
    propertyId: 'p',
    kind: 'interest',
    status: status,
    personUserId: 'tenant-$id',
    displayName: '',
    createdAt: DateTime.utc(2026, 12),
  );
}

/// Two listings whose leads the test sets directly.
class _LeadsGateway extends DemoOwnerGateway {
  _LeadsGateway(this.rows) : super(DemoListingMemory());

  final Map<String, List<OwnerLead>> rows;

  @override
  Future<List<OwnerListing>> myListings() async {
    return [
      for (final id in rows.keys)
        OwnerListing(
          id: id,
          title: 'Home $id',
          locality: 'Baner',
          city: 'Pune',
          rentInr: 20000,
          status: 'published',
          chip: 'live',
          views: 0,
          saves: 0,
          interests: 0,
          visitRequests: 0,
        ),
    ];
  }

  @override
  Future<List<OwnerLead>> leads(String propertyId) async {
    return rows[propertyId] ?? const [];
  }
}
