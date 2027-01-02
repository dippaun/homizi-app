import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/search_properties/filters_screen.dart';

/// Home, the canvas Filters page, and a stand-in for the Search tab results
/// that "Show homes" opens.
GoRouter filtersRouter({String initialLocation = '/'}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const Scaffold(body: Text('home')),
    ),
    GoRoute(
      path: RoutePaths.searchStart,
      redirect: (context, state) => RoutePaths.filters,
    ),
    GoRoute(
      path: RoutePaths.filters,
      builder: (context, state) => const FiltersScreen(),
    ),
    GoRoute(
      path: RoutePaths.explore,
      builder: (context, state) =>
          const Scaffold(key: Key('results-stub'), body: Text('results')),
    ),
  ],
);

/// Pumps in short steps until [finder] (or [orElse]) shows. The Filters
/// skeleton shimmers, so pumpAndSettle would never return while it shows.
Future<void> pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Finder? orElse,
}) async {
  for (var i = 0; i < 60; i++) {
    if (finder.evaluate().isNotEmpty ||
        (orElse != null && orElse.evaluate().isNotEmpty)) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

/// Scrolls a filter into view and taps it.
Future<void> tapFilter(WidgetTester tester, Key key) async {
  final target = find.byKey(key);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}
