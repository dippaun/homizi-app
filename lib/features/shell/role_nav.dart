import 'package:flutter/material.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// Shell branch order. Paths stay stable so deep links do not depend on role.
abstract final class ShellBranch {
  static const home = 0;
  static const explore = 1;
  static const roommates = 2;
  static const discover = 3;
  static const matches = 4;
  static const saved = 5;
  static const seekers = 6;
  static const listings = 7;
  static const profile = 8;
}

class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.path,
    this.signedOutPath,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
  final String? signedOutPath;

  String pathFor(SessionState session) {
    if (!sessionIsSignedIn(session) && signedOutPath != null) {
      return signedOutPath!;
    }
    return path;
  }

  bool matches(String location) {
    final path = location.split('?').first;
    if (path == this.path || path == signedOutPath) {
      return true;
    }
    return switch (label) {
      'Search' =>
        path == RoutePaths.explore ||
            path == RoutePaths.deepSearch ||
            path == RoutePaths.searchStart ||
            path == RoutePaths.searchMatches ||
            path == RoutePaths.filters,
      'Homes' => path == RoutePaths.flats || path == RoutePaths.explore,
      'Roommate' || 'Roommates' =>
        path == RoutePaths.roommates ||
            path == RoutePaths.roommate ||
            path.startsWith('${RoutePaths.roomie}/') ||
            path.startsWith('/flatmate'),
      'Priorities' =>
        path == RoutePaths.priorities ||
            path == RoutePaths.prioritiesSaved ||
            path.startsWith('${RoutePaths.priorities}/'),
      'Seekers' =>
        path == RoutePaths.seekers ||
            path == RoutePaths.matches ||
            path.startsWith('${RoutePaths.seekers}/'),
      'My Listings' =>
        path == RoutePaths.ownerDashboard ||
            path.startsWith('${RoutePaths.ownerDashboard}/'),
      'Matches' =>
        path == RoutePaths.hostTopMatches ||
            path.startsWith('${RoutePaths.hostTopMatches}/') ||
            path == RoutePaths.matches ||
            path == RoutePaths.seekers ||
            path.startsWith('${RoutePaths.seekers}/'),
      'Listings' =>
        path == RoutePaths.brokerListings ||
            path.startsWith('${RoutePaths.brokerListings}/'),
      'Leads' =>
        path == RoutePaths.brokerLeads ||
            path.startsWith('${RoutePaths.brokerLeads}/'),
      'My PG' => path == RoutePaths.postPg || path == RoutePaths.pgSeekers,
      'Enquiries' => path == RoutePaths.pgEnquiries,
      'Chat' || 'Chats' => isChatPath(path),
      'Likes' => path == RoutePaths.likes,
      'Profile' =>
        path == RoutePaths.profile ||
            path == RoutePaths.profileMe ||
            path == RoutePaths.more ||
            path == RoutePaths.settings,
      _ => false,
    };
  }
}

/// The chat inbox and any chat page under it.
bool isChatPath(String location) {
  final path = location.split('?').first;
  return path == RoutePaths.chats || path.startsWith('${RoutePaths.chats}/');
}

/// A chat thread under the inbox: `/chats/<id>` or `/chats/with`.
bool isChatThreadPath(String location) {
  final path = location.split('?').first;
  return path.startsWith('/chats/') && path != RoutePaths.chats;
}

/// The chats section of a seeker: the inbox, a chat page, or Likes.
bool isChatSectionPath(String location) {
  final path = location.split('?').first;
  return isChatPath(path) || path == RoutePaths.likes;
}

/// Tenant looking for a home only. Priorities goes once it is saved.
const seekerDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Search',
    icon: Icons.search,
    selectedIcon: Icons.search,
    path: RoutePaths.explore,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Priorities',
    icon: Icons.low_priority_outlined,
    selectedIcon: Icons.low_priority,
    path: RoutePaths.priorities,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// Looking for a flatmate only. People, no flats.
const flatmateDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Roommate',
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    path: RoutePaths.roommate,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// Tenant who is also looking for a flatmate. Priorities goes once saved.
const tenantFlatmateDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Search',
    icon: Icons.search,
    selectedIcon: Icons.search,
    path: RoutePaths.explore,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Roommates',
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    path: RoutePaths.roommate,
  ),
  ShellDestination(
    label: 'Priorities',
    icon: Icons.low_priority_outlined,
    selectedIcon: Icons.low_priority,
    path: RoutePaths.priorities,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// Seekers on the chats section: the inbox, a chat, or Likes.
const chatSectionDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Likes',
    icon: Icons.favorite_border,
    selectedIcon: Icons.favorite,
    path: RoutePaths.likes,
  ),
];

/// Owner (host). Their listings, matching seekers, and chats.
const ownerDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'My Listings',
    icon: Icons.home_work_outlined,
    selectedIcon: Icons.home_work,
    path: RoutePaths.ownerDashboard,
  ),
  ShellDestination(
    label: 'Matches',
    icon: Icons.people_outline,
    selectedIcon: Icons.people,
    path: RoutePaths.hostTopMatches,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// Broker, on the desk and after posting. Listings, leads, and chats.
const brokerDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Listings',
    icon: Icons.home_work_outlined,
    selectedIcon: Icons.home_work,
    path: RoutePaths.brokerListings,
  ),
  ShellDestination(
    label: 'Leads',
    icon: Icons.inbox_outlined,
    selectedIcon: Icons.inbox,
    path: RoutePaths.brokerLeads,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// PG owner. Their PG, its enquiries (owner leads), and chats.
const pgOwnerDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'My PG',
    icon: Icons.meeting_room_outlined,
    selectedIcon: Icons.meeting_room,
    path: RoutePaths.postPg,
  ),
  ShellDestination(
    label: 'Enquiries',
    icon: Icons.inbox_outlined,
    selectedIcon: Icons.inbox,
    path: RoutePaths.pgEnquiries,
  ),
  ShellDestination(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

bool isPartnerDesk(String path) {
  final bare = path.split('?').first;
  return bare == RoutePaths.postPartnerHome ||
      bare == RoutePaths.postPartnerListings ||
      bare == RoutePaths.postPartnerEnquiries;
}

/// Home-sharer. Search Properties stays on the bar so they can still
/// find flats, the same as a tenant, across sessions.
const sharerDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Search',
    icon: Icons.search,
    selectedIcon: Icons.search,
    path: RoutePaths.explore,
  ),
  ShellDestination(
    label: 'Roommate',
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups,
    path: RoutePaths.roommate,
  ),
  ShellDestination(
    label: 'Chat',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// Signed-out chrome. Homes is the flats swipe deck. No Search, no Priorities.
const guestDestinations = <ShellDestination>[
  ShellDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    path: RoutePaths.home,
  ),
  ShellDestination(
    label: 'Homes',
    icon: Icons.apartment_outlined,
    selectedIcon: Icons.apartment,
    path: RoutePaths.flats,
  ),
  ShellDestination(
    label: 'Chat',
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    path: RoutePaths.chats,
  ),
  ShellDestination(
    label: 'Profile',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    path: RoutePaths.profile,
    signedOutPath: RoutePaths.more,
  ),
];

/// The bar for a signed-in or signed-out person.
///
/// [flatmate] is a flatmate-only search. [tenantFlatmate] (or [flatsAlso]) is
/// someone who searches homes and flatmates both. [chatSection] is true on the chats
/// pages and Likes: seekers get Home, Chats and Likes there, and every other
/// role keeps its own bar.
List<ShellDestination> destinationsFor(
  HomiziRole? role, {
  required bool signedIn,
  bool showPriorities = true,
  bool flatmate = false,
  bool tenantFlatmate = false,
  bool flatsAlso = false,
  bool chatSection = false,
}) {
  if (!signedIn) {
    return guestDestinations;
  }
  // A flatmate who also searches flats (flatsAlso) has the same bar as a
  // tenant who also looks for a flatmate.
  final both = tenantFlatmate || flatsAlso;
  final seeker =
      flatmate ||
      role == HomiziRole.tenant ||
      role == null ||
      (role == HomiziRole.roommate && both);
  if (seeker && chatSection) {
    return chatSectionDestinations;
  }
  if (flatmate) {
    return flatmateDestinations;
  }
  final destinations = switch (role) {
    // A signed-in account whose role has not loaded yet is a seeker, the
    // same as after sign-up, so the bar does not change between sessions.
    HomiziRole.tenant ||
    null => both ? tenantFlatmateDestinations : seekerDestinations,
    HomiziRole.host => ownerDestinations,
    HomiziRole.broker => brokerDestinations,
    HomiziRole.roommate when both => tenantFlatmateDestinations,
    HomiziRole.roommate => sharerDestinations,
  };
  if (showPriorities) {
    return destinations;
  }
  return [
    for (final destination in destinations)
      if (destination.label != 'Priorities') destination,
  ];
}

/// True for the seeker bars (tenant, flatmate, tenant and flatmate). Owners,
/// brokers, PG owners and signed-out visitors are not seekers here.
bool isSeekerBar(
  HomiziRole? role, {
  required bool signedIn,
  bool pgOwner = false,
  bool brokerDesk = false,
}) {
  if (!signedIn || pgOwner || brokerDesk) {
    return false;
  }
  return role == HomiziRole.tenant ||
      role == HomiziRole.roommate ||
      role == null;
}

/// Whether the bottom bar shows on [path], for this person. Seekers keep it
/// on chat threads; everyone else keeps threads without a bar.
bool showShellNav(
  String path, {
  required HomiziRole? role,
  required bool signedIn,
  bool pgOwner = false,
  bool brokerDesk = false,
}) {
  final seekerThread =
      isChatThreadPath(path) &&
      isSeekerBar(
        role,
        signedIn: signedIn,
        pgOwner: pgOwner,
        brokerDesk: brokerDesk,
      );
  return showHomiziNav(path, showThreadNav: seekerThread);
}

int selectedNavIndex(List<ShellDestination> destinations, String path) {
  final index = destinations.indexWhere(
    (destination) => destination.matches(path),
  );
  return index;
}

/// Category chrome. Home uses the same bar as the other tabs. Full-screen
/// flows keep their own bottom actions, so the bar stays off those routes.
bool showHomiziNav(String path, {bool showThreadNav = false}) {
  final bare = path.split('?').first;
  if (bare.isEmpty || bare == '/') {
    return false;
  }
  const hidden = {
    RoutePaths.splash,
    RoutePaths.welcome,
    RoutePaths.login,
    RoutePaths.personalize,
    RoutePaths.role,
    RoutePaths.ownerSetup,
    RoutePaths.partnerSetup,
    RoutePaths.sharerSetup,
    RoutePaths.roleReady,
    RoutePaths.demoDone,
    RoutePaths.registerFinish,
    RoutePaths.profileCreate,
    RoutePaths.profileRole,
    RoutePaths.flowTenant,
    RoutePaths.flowHost,
    RoutePaths.flowBroker,
    RoutePaths.flowListing,
    RoutePaths.listStart,
    RoutePaths.listingEditor,
    RoutePaths.listingPreview,
    RoutePaths.photoManager,
    RoutePaths.hostOnboard,
    RoutePaths.verifyIdentity,
    RoutePaths.matchSwipe,
    RoutePaths.requirement,
  };
  if (hidden.contains(bare)) {
    return false;
  }
  if (bare.startsWith('/flow/') || bare.startsWith('/register')) {
    return false;
  }
  if (bare.startsWith('/listing/')) {
    return false;
  }
  // Chat threads hide the bar. [showThreadNav] keeps it for seekers, who
  // get the chats bar there.
  if (isChatThreadPath(bare) && !showThreadNav) {
    return false;
  }
  if (bare.startsWith('/match/swipe')) {
    return false;
  }
  return true;
}
