import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/features/session/session_state.dart';

/// Staging web shows the sign-in screen. Demo mode is the fallback on that
/// screen when sign-in fails, including the GitHub Pages build.
bool stagingWebSkipsLogin(AppConfig config, {required bool isWeb}) {
  if (isWeb && config.environment == AppEnvironment.staging) {
    return false;
  }
  return false;
}

/// Client-side route guard. This never replaces Row Level Security.
///
/// [demoSkipLogin] holds other launch routes until the demo session is ready.
/// Guests stay on the splash until they tap through. A signed-in session
/// still opens Home, even when a role is unset. [skipLogin] is an optional
/// bypass that never returns the sign-in route. Signing in from the login
/// page can still open the role page. [holdLogin] keeps
/// `/login` on screen after a successful code so the confirmation can show.
String? sessionRedirect({
  required SessionPhase phase,
  required String location,
  required bool hasConsent,
  String? resume,
  bool demoSkipLogin = false,
  bool skipLogin = false,
  bool holdLogin = false,
}) {
  final path = _pathOnly(location);
  if (holdLogin &&
      (path == RoutePaths.login || path == RoutePaths.loginPhone)) {
    return null;
  }
  if (RoutePaths.publicLegal.contains(path)) {
    return null;
  }
  // Create-profile, personalization, and host onboarding keep a local draft
  // and must not bounce to sign-in. Profile details and inquiries stay
  // behind the gate.
  if (path == RoutePaths.profileCreate ||
      path == RoutePaths.registerPlan ||
      path == RoutePaths.profileRole ||
      path == RoutePaths.personalize ||
      isRoleOnboardingPath(path) ||
      path == RoutePaths.hostOnboard ||
      path == RoutePaths.flowHost ||
      path == RoutePaths.flowListing ||
      path == RoutePaths.listStart ||
      path.startsWith('/post-property')) {
    return null;
  }
  // Cold start is the splash. Guests wait there until they choose. A
  // signed-in session, including one whose role is still unset, still
  // opens Home. Login and onboarding open only when someone asks for them.
  if (path == RoutePaths.splash || path.isEmpty || path == '/') {
    if (phase == SessionPhase.booting) {
      return path == RoutePaths.splash ? null : RoutePaths.splash;
    }
    if (skipLogin) {
      return RoutePaths.home;
    }
    if (phase == SessionPhase.needsRole || phase == SessionPhase.ready) {
      return RoutePaths.home;
    }
    return path == RoutePaths.splash ? null : RoutePaths.splash;
  }
  switch (phase) {
    case SessionPhase.booting:
      return path == RoutePaths.splash ? null : RoutePaths.splash;
    case SessionPhase.signedOut:
      if (demoSkipLogin) {
        return path == RoutePaths.splash ? null : RoutePaths.splash;
      }
      if (skipLogin) {
        return _demoLaunchOrStay(path, resume: resume);
      }
      if (isPublicBrowse(path) || isPrivateScreen(path)) {
        return null;
      }
      if (path == RoutePaths.splash) {
        return null;
      }
      // Terms are recorded on sign-in. Login stays reachable without the
      // welcome checkbox, and every other gated page opens sign-in directly.
      if (path == RoutePaths.welcome ||
          path == RoutePaths.login ||
          path == RoutePaths.loginPhone) {
        return null;
      }
      return RoutePaths.login;
    case SessionPhase.needsConsent:
      if (demoSkipLogin) {
        return path == RoutePaths.splash ? null : RoutePaths.splash;
      }
      if (skipLogin) {
        return _demoLaunchOrStay(path, resume: resume);
      }
      if (path == RoutePaths.splash) {
        return null;
      }
      if (isPublicBrowse(path) || isPrivateScreen(path)) {
        return null;
      }
      if (path == RoutePaths.welcome ||
          path == RoutePaths.login ||
          path == RoutePaths.loginPhone) {
        return null;
      }
      return RoutePaths.login;
    case SessionPhase.needsRole:
      if (demoSkipLogin) {
        return path == RoutePaths.splash ? null : RoutePaths.splash;
      }
      if (skipLogin && !_launchPath(path)) {
        return null;
      }
      if (path == RoutePaths.personalize || isRoleOnboardingPath(path)) {
        return null;
      }
      if (_launchPath(path)) {
        return RoutePaths.role;
      }
      return null;
    case SessionPhase.ready:
      const authOnly = {
        RoutePaths.splash,
        RoutePaths.welcome,
        RoutePaths.login,
      };
      if (!authOnly.contains(path)) {
        return null;
      }
      if (resume != null && resume.isNotEmpty) {
        return resume;
      }
      return RoutePaths.home;
  }
}

/// Home, search, More, and a listing page stay open before anyone registers.
bool isPublicBrowse(String path) {
  const open = {
    RoutePaths.home,
    RoutePaths.explore,
    RoutePaths.flats,
    RoutePaths.searchStart,
    RoutePaths.deepSearch,
    RoutePaths.searchMatches,
    RoutePaths.filters,
    RoutePaths.more,
    RoutePaths.about,
    RoutePaths.services,
    RoutePaths.serviceInfo,
    RoutePaths.myServices,
    RoutePaths.roommate,
    RoutePaths.roommates,
    RoutePaths.office,
    RoutePaths.officeSaved,
    RoutePaths.matchCommute,
    RoutePaths.priorities,
    RoutePaths.matchPriorities,
    RoutePaths.help,
  };
  if (open.contains(path) || path.startsWith('${RoutePaths.plans}/')) {
    return true;
  }
  return path.startsWith('/listing/');
}

String _pathOnly(String location) {
  final query = location.indexOf('?');
  if (query == -1) {
    return location;
  }
  return location.substring(0, query);
}

/// Role page and the short setups that follow it. Open with or without a session.
bool isRoleOnboardingPath(String path) {
  return path == RoutePaths.role ||
      path == RoutePaths.ownerSetup ||
      path == RoutePaths.partnerSetup ||
      path == RoutePaths.sharerSetup ||
      path == RoutePaths.roleReady ||
      path == RoutePaths.partnerHome;
}

/// True for the screens a cold start can sit on before a role is chosen.
bool _launchPath(String path) {
  return path.isEmpty ||
      path == '/' ||
      path == RoutePaths.splash ||
      path == RoutePaths.welcome ||
      path == RoutePaths.login;
}

String? _demoLaunchOrStay(String path, {String? resume}) {
  if (!_launchPath(path)) {
    return null;
  }
  if (path == RoutePaths.login && resume != null && resume.isNotEmpty) {
    return resume;
  }
  return RoutePaths.home;
}

/// Last step for staging web. [decided] may still be `/login` when a feature
/// redirect built that URL itself. Launch goes to Home. A `next` query, or
/// the page that was open, is the destination.
String? avoidLoginRedirect({
  required String? decided,
  required String path,
  required Map<String, String> query,
}) {
  final decidedUri = decided == null ? null : Uri.tryParse(decided);
  final decidedPath = decidedUri?.path;
  final toLogin = decidedPath == RoutePaths.login || path == RoutePaths.login;
  if (!toLogin) {
    return decided;
  }
  final next = _safeInternal(
    query['next'] ?? decidedUri?.queryParameters['next'],
  );
  if (next != null) {
    return next;
  }
  if (decidedPath != null &&
      decidedPath != RoutePaths.login &&
      decidedPath != RoutePaths.personalize) {
    return decided;
  }
  if (!_launchPath(path)) {
    return null;
  }
  return RoutePaths.home;
}

String? _safeInternal(String? raw) {
  if (raw == null || raw.isEmpty) {
    return null;
  }
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.host.isNotEmpty) {
    return null;
  }
  final path = uri.path;
  if (!path.startsWith('/') ||
      path.contains('..') ||
      path == RoutePaths.login) {
    return null;
  }
  if (path == RoutePaths.welcome || path == RoutePaths.splash || path == '/') {
    return null;
  }
  if (!uri.hasQuery) {
    return path;
  }
  return '$path?${uri.query}';
}
