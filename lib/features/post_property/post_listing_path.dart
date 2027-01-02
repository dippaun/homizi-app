import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';

/// "List a property" / "Add listing": the canvas wizard's first step,
/// "What are you listing?" (WizardType.dc.html). A broker lists in the same
/// wizard with brokerage and the Listed by Broker badge.
/// It opens signed out too; publishing asks for sign-in. A room sharer posts
/// the home they live in with the room-sharer wizard (address first, no
/// ownership check); "One person" or "Two people" for the free room is then
/// picked on Find a flatmate.
String postListingPath(HomiziRole? role) => switch (role) {
  HomiziRole.broker => '${RoutePaths.postOwner}?broker=1',
  HomiziRole.roommate => '${RoutePaths.postRoomList}?kind=shared',
  _ => RoutePaths.postOwner,
};

/// [postListingPath] for the signed-in role, read where a button is built.
String postListingPathOf(BuildContext context) => postListingPath(
  ProviderScope.containerOf(context, listen: false).read(currentRoleProvider),
);

/// Older Post Property links (`/post-property`, `/post-property/room`). A
/// room sharer opens "Find a flatmate" for the room in their flat
/// (HostSharedHome.dc.html); everyone else opens the wizard's type step.
String postPropertyLocation(HomiziRole? role) =>
    role == HomiziRole.roommate ? SharedHomePaths.host : postListingPath(role);
