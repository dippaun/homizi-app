import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/demo_owner_gateway.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

const _tenant = '22222222-2222-4222-8222-222222222222';
const _home = '33333333-3333-4333-8333-333333333333';

void main() {
  testWidgets('Reply marks the lead replied and opens the tenant chat', (
    tester,
  ) async {
    final gateway = _OneLeadGateway();
    await _pump(tester, gateway);

    expect(find.text('Wants: Sunny 2 BHK, Koramangala'), findsOneWidget);
    await tester.tap(find.byKey(const Key('host-lead-lead-1-replied')));
    await tester.pumpAndSettle();

    expect(gateway.statuses, ['replied']);
    expect(find.byKey(const Key('direct-chat-page')), findsOneWidget);
    expect(find.text('user=$_tenant'), findsOneWidget);
    expect(find.text('name=Ananya'), findsOneWidget);
    expect(find.text('listing=$_home'), findsOneWidget);
  });

  testWidgets('a failed status save keeps the owner on Leads', (tester) async {
    final gateway = _OneLeadGateway(fail: true);
    await _pump(tester, gateway);

    await tester.tap(find.byKey(const Key('host-lead-lead-1-replied')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('direct-chat-page')), findsNothing);
    expect(find.text('Could not save.'), findsOneWidget);
    // The lead went to Replied at once; the failure put it back in New.
    expect(find.byKey(const Key('host-lead-lead-1-replied')), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, OwnerGateway gateway) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HostLeadsScreen()),
      GoRoute(
        path: RoutePaths.directChat,
        builder: (context, state) => Scaffold(
          key: const Key('direct-chat-page'),
          body: Column(
            children: [
              for (final e in state.uri.queryParameters.entries)
                Text('${e.key}=${e.value}'),
            ],
          ),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ownerGatewayProvider.overrideWithValue(gateway),
        sessionProvider.overrideWith(_SignedIn.new),
        ownVerificationProvider.overrideWith(VerifiedSession.new),
      ],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _SignedIn extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      userId: '11111111-1111-4111-8111-111111111111',
      contact: 'rohan.desai@homizi.in',
      role: AccountRole.host,
      homiziWire: 'host',
    );
  }
}

class _OneLeadGateway extends DemoOwnerGateway {
  _OneLeadGateway({this.fail = false}) : super(DemoListingMemory());

  final bool fail;
  final statuses = <String>[];
  var _lead = OwnerLead(
    id: 'lead-1',
    propertyId: _home,
    kind: 'interest',
    status: 'new',
    personUserId: _tenant,
    displayName: 'Ananya',
    createdAt: DateTime.utc(2026, 12, 9),
  );

  @override
  Future<List<OwnerListing>> myListings() async {
    return const [
      OwnerListing(
        id: _home,
        title: 'Sunny 2 BHK, Koramangala',
        locality: 'Koramangala',
        city: 'Bengaluru',
        rentInr: 32000,
        status: 'published',
        chip: 'live',
        views: 0,
        saves: 0,
        interests: 1,
        visitRequests: 0,
      ),
    ];
  }

  @override
  Future<List<OwnerLead>> leads(String propertyId) async => [_lead];

  @override
  Future<OwnerLead> setLeadStatus(String leadId, String status) async {
    if (fail) {
      throw const OwnerFailure('Could not save.');
    }
    statuses.add(status);
    _lead = _lead.copyWith(status: status);
    return _lead;
  }
}
