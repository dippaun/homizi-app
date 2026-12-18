import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/post_analyzer/property_swipe_page.dart';

/// The property swipe deck. The old /match hub (feed, cards, commute,
/// visit and contact demos) had no entry in the app and was removed.
List<RouteBase> intelligentMatchRoutes() {
  return [
    GoRoute(
      path: RoutePaths.matchSwipe,
      builder: (context, state) => const PropertySwipePage(),
    ),
  ];
}
