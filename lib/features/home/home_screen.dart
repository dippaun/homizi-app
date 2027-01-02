import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/features/broker/broker_home_screen.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/office/commute_reask.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/post_property/pg_owner_home.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/features/roommates/roommate_home.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// Phone-width column for the landing page on a wide web window.
const homeHubMaxWidth = 480.0;

/// Landing home. Role homes stay on their own routes and in the menu.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
    if (ref.watch(publishedNoticeProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          return;
        }
        ref.read(publishedNoticeProvider.notifier).clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(homiziText(context, 'Published'))),
        );
      });
    }
    final role = ref.watch(currentRoleProvider);
    final host = _hostHome(
      role,
      pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
    );
    // Owners, PG owners and brokers get their canvas home (OwnerHome,
    // PgHome, PartnerHome and their empty pages), never the old hub header.
    if (host) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: homeHubMaxWidth),
          child: KeyedSubtree(
            key: const Key('home-screen'),
            child: HomiziErrorBoundary(
              child: hostCanvasHome(
                role,
                pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
              ),
            ),
          ),
        ),
      );
    }
    // Everyone else opens the canvas Home (Home.dc.html). A roommate account
    // is a seeker too: it opens the flatmate Home (canvas Landing). Visitors
    // get the same Home with a welcome line and Sign in in place of their
    // name, and no alerts bell.
    final flatmate = signedIn && ref.watch(flatmateModeProvider);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: homeHubMaxWidth),
        child: Scaffold(
          key: const Key('home-screen'),
          // The canvas Home sits on white; the flatmate Home keeps its own.
          backgroundColor: flatmate ? HomiziColors.soft : HomiziColors.white,
          body: HomiziErrorBoundary(
            child: SafeArea(
              bottom: false,
              // Looking for a flatmate only: a Home with roommate things
              // only (Homi House, open beds, roommates). No flats.
              child: flatmate
                  ? RoommateHome(
                      onNotifications: () => openAccountPath(
                        context,
                        ref.read(sessionProvider),
                        RoutePaths.notifications,
                      ),
                    )
                  : signedIn
                  ? CommuteReaskTrigger(
                      child: KitHome(
                        onNotifications: () => openAccountPath(
                          context,
                          ref.read(sessionProvider),
                          RoutePaths.notifications,
                        ),
                      ),
                    )
                  : const KitHome(signedIn: false),
            ),
          ),
        ),
      ),
    );
  }
}

/// The canvas home for a role that lists homes: PG owners first (their
/// mode wins over the saved role), then brokers, then owners.
Widget hostCanvasHome(HomiziRole? role, {required bool pgOwner}) {
  if (pgOwner) {
    return const PgOwnerHome();
  }
  if (role == HomiziRole.broker) {
    return const BrokerHomeScreen();
  }
  return const OwnerDashboardScreen();
}

bool _hostHome(HomiziRole? role, {required bool pgOwner}) {
  return pgOwner || role == HomiziRole.host || role == HomiziRole.broker;
}
