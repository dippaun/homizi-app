import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';

/// Addresses of pre-canvas screens that were removed. A link or bookmark
/// saved before Jan 2027 opens the canvas screen that replaced it, before
/// any sign-in or role rule looks at the address.
const oldAddressTargets = <String, String>{
  // The sign-in screen has its own phone code step.
  RoutePaths.loginPhone: RoutePaths.login,
  // Email and phone are confirmed on the canvas profile.
  RoutePaths.verifyContact: RoutePaths.profileMe,
  RoutePaths.tenantProfile: RoutePaths.profileMe,
  // The old search wizard, matches deck and tenant walk-through.
  RoutePaths.searchStart: RoutePaths.filters,
  RoutePaths.searchMatches: RoutePaths.explore,
  RoutePaths.tenantSearch: RoutePaths.explore,
  RoutePaths.flowTenant: RoutePaths.home,
  RoutePaths.matchSwipe: RoutePaths.flats,
  // The old agreements list; the rent agreement tool replaced it.
  RoutePaths.agreements: RoutePaths.rentAgreement,
  RoutePaths.hostSeekers: RoutePaths.hostTopMatches,
};

/// Where an old address opens now, or null for a current one. Sign-in keeps
/// its query (the page to return to); the others open fresh.
String? oldAddressRedirect(Uri uri) {
  final target = oldAddressTargets[uri.path];
  if (target == null) {
    return null;
  }
  if (target == RoutePaths.login && uri.hasQuery) {
    return Uri(path: target, queryParameters: uri.queryParameters).toString();
  }
  return target;
}

/// One route per old address, so each still matches in the router. The
/// top-level redirect sends it on first; these catch a match made without it.
List<RouteBase> oldAddressRoutes() {
  return [
    for (final path in oldAddressTargets.keys)
      GoRoute(
        path: path,
        redirect: (context, state) => oldAddressRedirect(state.uri),
      ),
  ];
}
