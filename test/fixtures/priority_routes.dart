import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_routes.dart';

/// Set My Priorities and its saved confirmation, as the app router builds
/// them, for tests with a small router of their own.
List<RouteBase> priorityTestRoutes() {
  return [
    GoRoute(
      path: RoutePaths.priorities,
      builder: (context, state) => PrioritiesScreen(
        side: state.uri.queryParameters['side'],
        focus: state.uri.queryParameters['focus'],
        editing: state.uri.queryParameters['edit'] == '1',
      ),
    ),
    GoRoute(
      path: RoutePaths.prioritiesSaved,
      builder: (context, state) => PrioritiesSavedScreen(
        host: state.uri.queryParameters['side'] == 'host',
      ),
    ),
  ];
}
