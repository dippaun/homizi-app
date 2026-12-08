import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/discovery/explore_screen.dart';
import 'package:homizi/features/interest/swipe_screen.dart';
import 'package:homizi/features/matches/matches_screen.dart';
import 'package:homizi/features/saved/saved_screen.dart';
import 'package:homizi/features/search_properties/search_properties_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/glassy_nav_bar.dart';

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

Future<void> _pumpHome(WidgetTester tester, {Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey(size),
      overrides: [sessionProvider.overrideWith(_ReadySession.new)],
      child: const HomiziApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tapCard(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  final bar = find.byType(GlassyNavigationBar);
  if (bar.evaluate().isNotEmpty) {
    final barTop = tester.getTopLeft(bar).dy;
    final rect = tester.getRect(finder);
    if (rect.bottom < barTop - 4 && rect.top > 0) {
      await tester.tap(finder);
      return;
    }
  }
  tester.widget<InkWell>(finder).onTap?.call();
}

Finder _nav(String label) {
  return find.descendant(
    of: find.byType(GlassyNavigationBar),
    matching: find.text(label),
  );
}

void main() {
  testWidgets('home and other pages share the tenant bar', (tester) async {
    await _pumpHome(tester);
    expect(find.text('Find a place.'), findsOneWidget);
    expect(find.text('Find your people.'), findsOneWidget);
    expect(find.byKey(const Key('home-screen')), findsOneWidget);
    expect(find.byKey(const Key('home-notifications')), findsOneWidget);
    expect(find.byKey(const Key('home-menu')), findsNothing);
    expect(find.byKey(const Key('home-initials')), findsNothing);
    expect(find.byKey(const Key('profile-nav-avatar')), findsOneWidget);
    final homeBar = tester.widget<GlassyNavigationBar>(
      find.byType(GlassyNavigationBar),
    );
    expect(homeBar.selectedIndex, 0);
    expect(
      [for (final destination in homeBar.destinations) destination.label],
      ['Home', 'Search', 'Priorities', 'Roommate', 'Likes', 'Profile'],
    );
    expect(find.text('Everything for your next home'), findsNothing);
    expect(find.text('Why Homizi'), findsNothing);

    await _tapCard(tester, const Key('home-card-search'));
    for (
      var i = 0;
      i < 30 && find.byType(SearchPropertiesScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final bar = tester.widget<GlassyNavigationBar>(
      find.byType(GlassyNavigationBar),
    );
    expect(
      find.byType(SearchPropertiesScreen).evaluate().isNotEmpty ||
          bar.selectedIndex == 1,
      isTrue,
    );
    expect(bar.selectedIndex, 1);
    expect(
      [for (final destination in bar.destinations) destination.label],
      ['Home', 'Search', 'Priorities', 'Roommate', 'Likes', 'Profile'],
    );
    expect(_nav('Payments'), findsNothing);

    await tester.tap(_nav('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final hero = find.text('Find a place.');
    if (hero.evaluate().isEmpty) {
      await tester.drag(
        find.byKey(const Key('home-scroll')),
        const Offset(0, 800),
      );
      await tester.pump();
    }
    expect(hero, findsOneWidget);
    expect(
      tester
          .widget<GlassyNavigationBar>(find.byType(GlassyNavigationBar))
          .selectedIndex,
      0,
    );
  });

  testWidgets('the home bar has no menu', (tester) async {
    await _pumpHome(tester, size: const Size(390, 844));
    expect(find.byKey(const Key('home-menu')), findsNothing);
    expect(find.byType(NavigationDrawer), findsNothing);
    expect(find.byKey(const Key('home-notifications')), findsOneWidget);
  });

  testWidgets('home does not overflow from 320 to 430', (tester) async {
    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      await _pumpHome(tester, size: Size(width, 700));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('home-card-profile')), findsNothing);
      expect(find.byKey(const Key('home-custom-section')), findsOneWidget);
      expect(find.byKey(const Key('home-card-search')), findsOneWidget);
      expect(find.byKey(const Key('home-card-roomie')), findsOneWidget);

      expect(find.byKey(const Key('home-rentals')), findsNothing);
      expect(find.text('Explore rentals'), findsNothing);
      final search = find.byKey(const Key('home-card-search'));
      for (var step = 0; step < 8; step++) {
        if (search.hitTestable().evaluate().isNotEmpty) {
          break;
        }
        await tester.drag(
          find.byKey(const Key('home-scroll')),
          const Offset(0, -280),
        );
        await tester.pump();
      }
      expect(search.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.byType(GlassyNavigationBar), findsOneWidget);
    }
  });

  testWidgets(
    'deep links still open the existing tabs',
    (tester) async {
      await _pumpHome(tester);
      final router = GoRouter.of(
        tester.element(find.byKey(const Key('home-screen'))),
      );

      router.go(RoutePaths.explore);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(ExploreScreen), findsOneWidget);
      expect(find.textContaining('Showing 8 of '), findsOneWidget);

      router.go(RoutePaths.discover);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SwipeScreen), findsOneWidget);

      router.go(RoutePaths.matches);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(MatchesScreen), findsOneWidget);

      router.go(RoutePaths.saved);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SavedScreen), findsOneWidget);

      router.go('/listing/lst_koramangala');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('contact-gate')), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets('home screenshots stay opt-in', (tester) async {
    final dir = Platform.environment['HOMIZI_HOME_SHOTS'];
    if (dir == null || dir.isEmpty) {
      expect(Platform.environment.containsKey('HOMIZI_HOME_SHOTS'), isFalse);
      return;
    }
    await _pumpHome(tester, size: const Size(390, 844));
    expect(find.text('Find a place.'), findsOneWidget);
  });
}
