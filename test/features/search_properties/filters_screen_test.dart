import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/search_properties/search_draft.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

import '../../fixtures/filters_flow.dart';
import '../../fixtures/tenant_session.dart';

/// Since Jan 2027 the canvas Filters page (Filters.dc.html) is the one
/// place a tenant sets a home search. The old twelve-section wizard at
/// /search/start is gone and that address opens Filters.

class _BlankAccount extends DemoAccountGateway {
  @override
  Future<TenantProfile> loadTenantProfile() async => const TenantProfile();
}

class _HostSession extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'ravi@homizi.in',
      role: AccountRole.host,
      homiziWire: 'host',
      policyVersion: '2026-10-11-draft',
    );
  }
}

Future<MemorySearchStore> _open(
  WidgetTester tester, {
  SessionController Function() session = TenantSession.new,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = MemorySearchStore();
  final router = filtersRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(session),
        propertySearchStoreProvider.overrideWithValue(store),
        accountGatewayProvider.overrideWithValue(_BlankAccount()),
      ],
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
  return store;
}

void main() {
  testWidgets('a first search starts from the defaults', (tester) async {
    await _open(tester);
    expect(find.byKey(const Key('filters-screen')), findsOneWidget);
    expect(find.text('Up to ₹15,000'), findsOneWidget);
    expect(find.byKey(const Key('filters-bhk-bhk2')), findsOneWidget);
    expect(find.byKey(const Key('filters-show')), findsOneWidget);
    expect(find.text('Occupancy Required'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a room or a PG hides the bedrooms row', (tester) async {
    await _open(tester);
    await tapFilter(tester, const Key('filters-type-room'));
    expect(find.byKey(const Key('filters-bhk-bhk2')), findsNothing);
    await tapFilter(tester, const Key('filters-type-pg'));
    expect(find.byKey(const Key('filters-bhk-bhk2')), findsNothing);
    await tapFilter(tester, const Key('filters-type-flat'));
    expect(find.byKey(const Key('filters-bhk-bhk2')), findsOneWidget);
  });

  testWidgets('Show homes saves the search and opens the results', (
    tester,
  ) async {
    final store = await _open(tester);
    await tapFilter(tester, const Key('filters-bhk-bhk2'));
    await tapFilter(tester, const Key('filters-rent-20000'));
    expect(find.text('Up to ₹20,000'), findsOneWidget);
    await tapFilter(tester, const Key('filters-show'));
    await pumpUntil(tester, find.byKey(const Key('results-stub')));

    expect(find.byKey(const Key('results-stub')), findsOneWidget);
    expect(store.saved?.propertyKind, PropertyKindChoice.bhk2);
    expect(store.saved?.budgetMaxInr, 20000);
  });

  testWidgets('Clear all resets every filter before saving', (tester) async {
    final store = await _open(tester);
    await tapFilter(tester, const Key('filters-bhk-bhk3'));
    await tapFilter(tester, const Key('filters-furnishing-furnished'));
    await tapFilter(tester, const Key('filters-clear'));
    expect(find.text('Any rent'), findsOneWidget);
    await tapFilter(tester, const Key('filters-show'));
    await pumpUntil(tester, find.byKey(const Key('results-stub')));

    expect(store.saved?.propertyKind, PropertyKindChoice.anyBudget);
    expect(store.saved?.furnishing, FurnishingChoice.anyBudget);
    expect(store.saved?.budgetMaxInr, searchBudgetCeiling);
  });

  testWidgets('anyone who is not a tenant is asked to continue as one', (
    tester,
  ) async {
    await _open(tester, session: _HostSession.new);
    expect(find.byKey(const Key('search-tenant-prompt')), findsOneWidget);
    expect(find.byKey(const Key('search-pick-tenant')), findsOneWidget);
    expect(find.byKey(const Key('filters-screen')), findsNothing);
  });
}
