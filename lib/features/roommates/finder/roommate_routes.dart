import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/features/priorities/priority_routes.dart';
import 'package:homizi/features/profile/designed_profile_page.dart';
import 'package:homizi/features/roommates/finder/roommate_match_screen.dart';
import 'package:homizi/features/roommates/finder/roommate_priorities_screen.dart';

/// Preview, match, flatmate priorities and the retired /roomie redirects.
///
/// The finder itself is the shell branch at [RoutePaths.roommate].
List<RouteBase> roommateFinderRoutes() {
  return [
    GoRoute(
      path: RoutePaths.roommates,
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: '/roommate/person/:id',
      builder: (context, state) =>
          DesignedProfilePage(userId: state.pathParameters['id'] ?? ''),
    ),
    GoRoute(
      path: '/roommate/match/:id',
      builder: (context, state) =>
          RoommateMatchScreen(personId: state.pathParameters['id'] ?? ''),
    ),
    GoRoute(
      path: '/roommate/maybe/:id',
      builder: (context, state) =>
          RoommateMaybeScreen(personId: state.pathParameters['id'] ?? ''),
    ),
    GoRoute(
      path: '/roommate/sent/:id',
      builder: (context, state) => RoommateMatchScreen(
        personId: state.pathParameters['id'] ?? '',
        mutual: false,
      ),
    ),
    GoRoute(
      path: RoutePaths.roommatePriorities,
      builder: (context, state) => const RoommatePrioritiesScreen(),
    ),
    GoRoute(
      path: RoutePaths.roommateSaved,
      builder: (context, state) =>
          guardPrivateRoute(state, const PrioritiesSavedScreen(roommate: true)),
    ),
    GoRoute(
      path: RoutePaths.roomie,
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: RoutePaths.roomiePreferences,
      redirect: (context, state) => RoutePaths.roommatePriorities,
    ),
    GoRoute(
      path: RoutePaths.roomieSaved,
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: RoutePaths.roomieLifestyle,
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: RoutePaths.roomiePriorities,
      redirect: (context, state) => RoutePaths.roommatePriorities,
    ),
    GoRoute(
      path: '/roomie/person/:id',
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: '/roomie/match/:id',
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: '/roomie/chat/:id',
      redirect: (context, state) => RoutePaths.roommate,
    ),
    GoRoute(
      path: '/roomie/explore/:id',
      redirect: (context, state) => RoutePaths.roommate,
    ),
  ];
}
