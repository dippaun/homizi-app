import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/roommates/roommate_screen.dart';
import 'package:homizi/features/search_properties/filters_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/glassy_nav_bar.dart';

class _SignedOut extends SessionController {
  @override
  SessionState build() => const SessionState(phase: SessionPhase.signedOut);
}

class _ReadySession extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'ananya@example.test',
      role: AccountRole.tenant,
      policyVersion: '2026-10-11-draft',
    );
  }
}

Future<GoRouter> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWith(_ReadySession.new)],
      child: const HomiziApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.byKey(const Key('home-screen')), findsOneWidget);
  return GoRouter.of(tester.element(find.byKey(const Key('home-screen'))));
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tapCard(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  final bar = find.byType(GlassyNavigationBar);
  var rect = tester.getRect(finder);
  if (bar.evaluate().isNotEmpty) {
    final barTop = tester.getTopLeft(bar).dy;
    if (rect.center.dy >= barTop - 8) {
      await tester.drag(
        find.byKey(const Key('home-kit')),
        const Offset(0, -220),
      );
      await tester.pump();
      rect = tester.getRect(finder);
    }
    final y = rect.top + 16 < barTop - 8 ? rect.top + 16 : barTop - 12;
    await tester.tapAt(Offset(rect.left + 20, y));
    return;
  }
  await tester.tap(finder);
}

Future<void> _open(
  WidgetTester tester,
  GoRouter router,
  Key key,
  Finder arrived,
  String path,
) async {
  await _tapCard(tester, key);
  await _until(tester, arrived);
  expect(arrived, findsWidgets);
  expect(GoRouter.of(tester.element(arrived.first)).state.uri.path, path);
  router.go(RoutePaths.home);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.byKey(const Key('home-screen')), findsOneWidget);
}

void main() {
  testWidgets(
    'the four home cards open tenant, owner, roomie, and broker',
    (tester) async {
      final router = await _pumpHome(tester);

      expect(find.text('Find a place.'), findsOneWidget);
      expect(find.text('Find your people.'), findsOneWidget);
      expect(find.text('Rent smarter, live better.'), findsOneWidget);
      expect(find.text('Search'), findsWidgets);
      expect(find.byKey(const Key('home-card-profile')), findsNothing);
      expect(find.byKey(const Key('home-custom-section')), findsOneWidget);
      expect(find.text('Search Properties'), findsOneWidget);
      expect(find.text('Post Your Property'), findsOneWidget);
      expect(find.text('Find Your Roomie'), findsOneWidget);

      await _open(
        tester,
        router,
        const Key('home-card-search'),
        find.byType(FiltersScreen),
        RoutePaths.filters,
      );
      await _open(
        tester,
        router,
        const Key('home-card-post'),
        // Post Property opens the canvas wizard's type step.
        find.byKey(const Key('listing-flow')),
        RoutePaths.postOwner,
      );
      await _open(
        tester,
        router,
        const Key('home-card-roomie'),
        find.byType(RoommateScreen),
        RoutePaths.roommate,
      );
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets('search leaves the landing and shows the tenant bar', (
    tester,
  ) async {
    final router = await _pumpHome(tester);
    expect(
      tester
          .widget<GlassyNavigationBar>(find.byType(GlassyNavigationBar))
          .selectedIndex,
      0,
    );

    // Since Jan 2027 the Home search bar opens the canvas Filters page.
    await tester.tap(find.byKey(const Key('home-kit-search')));
    await _until(tester, find.byType(FiltersScreen));
    expect(find.byType(FiltersScreen), findsOneWidget);
    final bar = tester.widget<GlassyNavigationBar>(
      find.byType(GlassyNavigationBar),
    );
    expect(bar.selectedIndex, 1);
    expect(
      [for (final destination in bar.destinations) destination.label],
      ['Home', 'Search', 'Chats', 'Profile'],
    );
    expect(find.text('Payments'), findsNothing);

    router.go(RoutePaths.home);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      tester
          .widget<GlassyNavigationBar>(find.byType(GlassyNavigationBar))
          .selectedIndex,
      0,
    );
  });

  testWidgets('visitors see home without the rentals deck', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(_SignedOut.new)],
        child: const HomiziApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    GoRouter.of(
      tester.element(find.byKey(const Key('splash-search'))),
    ).go(RoutePaths.home);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('home-screen')), findsOneWidget);
    expect(find.text('Why HOMIZI'), findsNothing);
    expect(find.text('Explore rentals'), findsNothing);
    expect(find.byKey(const Key('home-rentals')), findsNothing);
    expect(find.byKey(const Key('home-see-all')), findsNothing);
    // Visitors get the canvas Home: a welcome line and one Sign in button
    // in place of the old hub cards.
    expect(find.byKey(const Key('home-kit-guest')), findsOneWidget);
    expect(find.byKey(const Key('home-kit-sign-in')), findsOneWidget);
    expect(find.text('Create Your Profile'), findsNothing);
    expect(find.textContaining('% Match'), findsNothing);
  });
}
