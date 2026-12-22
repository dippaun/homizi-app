import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/inventory/demo_inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/requirements/requirement_form_screen.dart';
import 'package:homizi/features/session/sign_in_source.dart';

class _NoPost extends DemoInventoryGateway {
  @override
  Future<RequirementDraft?> loadLatestRequirement() async => null;
}

Future<GoRouter> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    initialLocation: '${RoutePaths.requirement}?setup=search',
    routes: [
      GoRoute(
        path: RoutePaths.requirement,
        builder: (context, state) => RequirementFormScreen(
          seekerKind: 'tenant',
          firstSearch: state.uri.queryParameters['setup'] == 'search',
        ),
      ),
      GoRoute(
        path: RoutePaths.explore,
        builder: (context, state) =>
            const Scaffold(key: Key('explore-stub'), body: Text('Search')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        inventoryGatewayProvider.overrideWith((ref) => _NoPost()),
        signedInProvider.overrideWithValue(true),
      ],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('first Search opens the setup with an intro and Skip', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('requirement-setup-intro')), findsOneWidget);
    // One page: the brief and its actions show together, with no steps.
    expect(find.byKey(const Key('requirement-page')), findsOneWidget);
    expect(find.byKey(const Key('requirement-publish')), findsOneWidget);
    expect(find.byKey(const Key('requirement-continue')), findsNothing);
    // Preferences, how you live, and the contact question: no work or about.
    expect(find.byKey(const Key('requirement-work')), findsNothing);
    expect(find.byKey(const Key('requirement-about')), findsNothing);

    await tester.tap(find.byKey(const Key('requirement-setup-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('explore-stub')), findsOneWidget);
  });
}
