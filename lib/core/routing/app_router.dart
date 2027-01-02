import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/homizi_page.dart';
import 'package:homizi/core/routing/role_gate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/session_redirect.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/admin/admin_post_screen.dart';
import 'package:homizi/features/admin/admin_screens.dart';
import 'package:homizi/features/admin/official_posts.dart';
import 'package:homizi/features/agreements/agreements_screen.dart';
import 'package:homizi/features/auth/contact_otp_screen.dart';
import 'package:homizi/features/auth/login_confirm.dart';
import 'package:homizi/features/auth/login_screen.dart';
import 'package:homizi/features/auth/registration_finish_screen.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/bootstrap/splash_screen.dart';
import 'package:homizi/features/broker/broker_auth.dart';
import 'package:homizi/features/broker/broker_briefs_screen.dart';
import 'package:homizi/features/broker/broker_gates.dart';
import 'package:homizi/features/broker/broker_leads_screen.dart';
import 'package:homizi/features/broker/broker_listings_screen.dart';
import 'package:homizi/features/broker/broker_registration_screen.dart';
import 'package:homizi/features/broker/broker_visits_screen.dart';
import 'package:homizi/features/chat/chat_inbox_screen.dart';
import 'package:homizi/features/chat/chat_screen.dart';
import 'package:homizi/features/chat/direct_chat_screen.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/explore_screen.dart';
import 'package:homizi/features/discovery/flats_swipe_deck.dart';
import 'package:homizi/features/discovery/listing_detail_screen.dart';
import 'package:homizi/features/discovery/search_deck_screen.dart';
import 'package:homizi/features/explore/recently_viewed_screen.dart';
import 'package:homizi/features/explore/saved_searches_screen.dart';
import 'package:homizi/features/home/home_screen.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/host/host_intent.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/host/host_visits_screen.dart';
import 'package:homizi/features/host_flow/listing_flow.dart';
import 'package:homizi/features/legal/public_legal_pages.dart';
import 'package:homizi/features/likes/tenant_likes_screen.dart';
import 'package:homizi/features/listings/listing_draft_controller.dart';
import 'package:homizi/features/listings/listing_preview_screen.dart';
import 'package:homizi/features/matches/matches_screen.dart';
import 'package:homizi/features/matching/match_routes.dart';
import 'package:homizi/features/moderation/moderation_screen.dart';
import 'package:homizi/features/more/more_pages.dart';
import 'package:homizi/features/more/more_screen.dart';
import 'package:homizi/features/notifications/notifications_screen.dart';
import 'package:homizi/features/office/office_location_screen.dart';
import 'package:homizi/features/owner/for_owners_screen.dart';
import 'package:homizi/features/owner/listing_stats_screen.dart';
import 'package:homizi/features/owner/owner_listings_screen.dart';
import 'package:homizi/features/payments/payments_screen.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/personalize/personalize_screen.dart';
import 'package:homizi/features/pg_manage/pg_pages.dart';
import 'package:homizi/features/post_property/partner_flow_screen.dart';
import 'package:homizi/features/post_property/pg_add_screen.dart';
import 'package:homizi/features/post_property/pg_enquiries.dart';
import 'package:homizi/features/post_property/pg_owner_home.dart';
import 'package:homizi/features/post_property/pg_seekers.dart';
import 'package:homizi/features/post_property/post_confirm_screen.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/features/post_property/post_otp_screen.dart';
import 'package:homizi/features/premium/premium_screen.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_routes.dart';
import 'package:homizi/features/profile/designed_profile_page.dart';
import 'package:homizi/features/profile/profile_inquiries_screen.dart';
import 'package:homizi/features/profile/profile_me_screen.dart';
import 'package:homizi/features/profile/tenant_profile_screen.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/requirements/requirement_form_screen.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/partner_dashboard_screen.dart';
import 'package:homizi/features/roles/role_flow.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/seeker_matches_screen.dart';
import 'package:homizi/features/roommates/finder/roommate_routes.dart';
import 'package:homizi/features/roommates/flatmate_return.dart';
import 'package:homizi/features/roommates/mutual_interest_screen.dart';
import 'package:homizi/features/roommates/roommate_screen.dart';
import 'package:homizi/features/roommates/shared_rooms_screen.dart';
import 'package:homizi/features/safety/report_block_screen.dart';
import 'package:homizi/features/saved/saved_screen.dart';
import 'package:homizi/features/search_properties/filters_screen.dart';
import 'package:homizi/features/seekers/seeker_preview_screen.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_request_screen.dart';
import 'package:homizi/features/services/services_hub_screen.dart';
import 'package:homizi/features/services/staff_service_leads_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/settings/settings_screen.dart';
import 'package:homizi/features/shared_home/occupancy_search_screen.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_routes.dart';
import 'package:homizi/features/shell/home_shell.dart';
import 'package:homizi/features/support/help_screen.dart';
import 'package:homizi/features/tenant/tenant_intent.dart';
import 'package:homizi/features/tenant/tenant_search_screen.dart';
import 'package:homizi/features/tenant/tenant_visits_screen.dart';
import 'package:homizi/features/tenant_flow/tenant_flow_screen.dart';
import 'package:homizi/features/tools/agreement_screen.dart';
import 'package:homizi/features/tools/checklist_screen.dart';
import 'package:homizi/features/tools/deposit_screen.dart';
import 'package:homizi/features/tools/receipt_screen.dart';
import 'package:homizi/features/tools/smart_liver_screen.dart';
import 'package:homizi/features/tools/smart_move_screen.dart';
import 'package:homizi/features/tools/split_screen.dart';
import 'package:homizi/features/tools/tools_screen.dart';
import 'package:homizi/features/verification/kyc_screen.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_error_card.dart';

/// Root navigator. Interest and match dialogs use this so they sit above
/// the page that is open.
final homiziNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh();
  ref.listen(sessionProvider, (previous, next) => refresh.ping());
  ref.listen(splashDestinationProvider, (previous, next) => refresh.ping());
  ref.listen(loginConfirmHoldProvider, (previous, next) => refresh.ping());
  ref.listen(registrationGateProvider, (previous, next) => refresh.ping());
  ref.listen(signOutHomeProvider, (previous, next) => refresh.ping());
  ref.listen(hostIntentProvider, (previous, next) => refresh.ping());
  ref.listen(tenantIntentProvider, (previous, next) => refresh.ping());
  ref.listen(flatmateModeProvider, (previous, next) => refresh.ping());
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: homiziNavigatorKey,
    initialLocation: RoutePaths.splash,
    refreshListenable: refresh,
    observers: [HomiziToastRouteObserver()],
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final path = state.uri.path;
      // Looking for a flatmate: pages that list flats open the Roommate page.
      final toRoommate =
          session.phase == SessionPhase.ready &&
              ref.read(flatmateModeProvider) &&
              isFlatBrowsePath(path) &&
              // Home has its own roommate version (people and Homi Houses).
              path != RoutePaths.home
          ? RoutePaths.roommate
          : null;
      if (ref.read(signOutHomeProvider)) {
        if (path != RoutePaths.home && path != RoutePaths.splash) {
          return RoutePaths.home;
        }
        if (path == RoutePaths.home) {
          ref.read(signOutHomeProvider.notifier).clear();
        }
      }
      if (ref.read(registrationHomePassProvider)) {
        if (path == RoutePaths.home) {
          ref.read(registrationHomePassProvider.notifier).consume();
          return toRoommate;
        }
        return RoutePaths.home;
      }
      // The celebration stays on sign-in until the person leaves it.
      // The registration gate must not replace that screen.
      if (ref.read(loginConfirmHoldProvider) &&
          (state.uri.path == RoutePaths.login ||
              state.uri.path == RoutePaths.loginPhone)) {
        return null;
      }
      final gate = ref.read(registrationGateProvider);
      final forced = forcedRegistrationPath(
        bypass: ref.read(registrationBypassProvider),
        gateLoading: gate.isLoading,
        gateValue: gate.asData?.value,
        path: path,
      );
      if (forced != null) {
        ref.read(signInReturnPathProvider.notifier).clear();
        return forced;
      }
      final remembered =
          signInResumeTarget(state.uri.queryParameters['redirect']) ??
          signInResumeTarget(ref.read(signInReturnPathProvider));
      const returnFrom = {
        RoutePaths.login,
        RoutePaths.loginPhone,
        RoutePaths.welcome,
      };
      if (remembered != null &&
          sessionIsSignedIn(session) &&
          returnFrom.contains(state.uri.path)) {
        ref.read(signInReturnPathProvider.notifier).clear();
        return remembered;
      }
      final skipLogin = stagingWebSkipsLogin(
        ref.read(appConfigProvider),
        isWeb: kIsWeb,
      );
      // Guests stay on the welcome splash until they choose. Signed-in
      // sessions still open Home.
      if (path == RoutePaths.splash || path == '/') {
        if (session.phase == SessionPhase.booting) {
          return path == RoutePaths.splash ? null : RoutePaths.splash;
        }
        if (session.hasAccount) {
          return RoutePaths.home;
        }
        final opening = ref.read(splashDestinationProvider);
        if (opening != null &&
            opening.isNotEmpty &&
            path == RoutePaths.splash) {
          return opening;
        }
        return sessionRedirect(
          phase: session.phase,
          location: path,
          hasConsent: session.hasConsent,
          demoSkipLogin: ref.read(appConfigProvider).demoSkipLogin,
          skipLogin: skipLogin,
        );
      }
      if (skipLogin &&
          (session.phase == SessionPhase.signedOut ||
              session.phase == SessionPhase.needsConsent)) {
        unawaited(ref.read(sessionProvider.notifier).enterForcedDemo());
      }
      final pending = ref.read(flatmateReturnProvider);
      final roommate = session.homiziWire == 'roommate';
      if (session.phase == SessionPhase.ready &&
          roommate &&
          pending != null &&
          flatmateAuthGate(state.uri.path)) {
        return pending;
      }
      final fromQuery = hostResumePath(state.uri.queryParameters['next']);
      final hostResume = session.phase == SessionPhase.ready
          ? (fromQuery ?? ref.read(hostIntentProvider).afterAuth)
          : null;
      final decided = sessionRedirect(
        phase: session.phase,
        location: state.uri.path,
        hasConsent: session.hasConsent,
        resume: roommate ? fromQuery : hostResume,
        demoSkipLogin: ref.read(appConfigProvider).demoSkipLogin,
        skipLogin: skipLogin,
        holdLogin: ref.read(loginConfirmHoldProvider),
      );
      if (decided == RoutePaths.login &&
          session.phase == SessionPhase.signedOut &&
          session.hasConsent &&
          flatmateProfileTarget(state.uri)) {
        ref.read(flatmateReturnProvider.notifier).setPath(state.uri.toString());
        if (!skipLogin) {
          return RoutePaths.login;
        }
      }
      final brokered = brokerReturnRedirect(
        decided: decided,
        phase: session.phase,
        path: state.uri.path,
        query: state.uri.queryParameters,
      );
      final routed = tenantIntentRedirect(
        base: brokered,
        phase: session.phase,
        path: state.uri.path,
        profilePending: ref.read(tenantIntentProvider) == TenantIntent.profile,
      );
      final landing = !skipLogin
          ? routed
          : avoidLoginRedirect(
              decided: routed,
              path: state.uri.path,
              query: state.uri.queryParameters,
            );
      final target = (landing ?? state.uri.path).split('?').first;
      if (toRoommate != null && landing == null) {
        return toRoommate;
      }
      if (target == RoutePaths.login &&
          state.uri.path != RoutePaths.login &&
          state.uri.path != RoutePaths.loginPhone &&
          (landing == null || !landing.contains('?'))) {
        final safe = signInResumeTarget(state.uri.toString());
        if (safe != null) {
          ref.read(signInReturnPathProvider.notifier).remember(safe);
          return signInGateLogin(returnTo: safe, signup: false);
        }
      }
      if (target == RoutePaths.personalize) {
        final sessionWire = ref.read(sessionProvider).homiziWire;
        final stored = ref.read(personalizationProvider).roleWire;
        final wire = sessionWire != null && sessionWire.isNotEmpty
            ? sessionWire
            : stored;
        final swap = redirectPersonalizeForRole(wire);
        if (swap != null) {
          return swap;
        }
      }
      return landing;
    },
    // Error.dc.html: the centred card with a picture and one way home.
    errorBuilder: (context, state) => HomiziErrorPage(
      key: const Key('page-not-available'),
      back: const HomiziBackButton(),
      card: HomiziErrorCard(
        art: 'step_areas',
        title: 'Page not available',
        italic: 'available',
        body:
            'This link is old or the page has moved. Your homes, likes and chats are safe.',
        actionLabel: 'Go to Home',
        actionKey: const Key('page-not-available-home'),
        onAction: () => GoRouter.of(context).go(RoutePaths.home),
      ),
    ),
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const SplashScreen()),
      ),
      GoRoute(
        path: RoutePaths.demoDone,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          DemoSuccessScreen(
            title: state.uri.queryParameters['title'] ?? 'Saved',
            detail:
                state.uri.queryParameters['detail'] ??
                'This step is done for the demo.',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.welcome,
        redirect: (context, state) {
          final params = state.uri.queryParameters;
          if (params.isEmpty) {
            return RoutePaths.login;
          }
          return Uri(
            path: RoutePaths.login,
            queryParameters: params,
          ).toString();
        },
      ),
      GoRoute(
        path: RoutePaths.login,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const LoginScreen()),
      ),
      GoRoute(
        path: RoutePaths.registerFinish,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          RegistrationFinishScreen(
            ready: state.uri.queryParameters['ready'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.registerPlan,
        pageBuilder: (context, state) {
          final role = state.uri.queryParameters['role'] ?? 'tenant';
          final wire = RegistrationCodec.registrationRole(role) ?? role;
          return homiziTransitionPage(
            state,
            RegistrationPlanScreen(role: role),
            key: ValueKey('register-plan-$wire'),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.loginPhone,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ContactOtpScreen()),
      ),
      GoRoute(
        path: RoutePaths.verifyContact,
        pageBuilder: (context, state) {
          final channel = state.uri.queryParameters['channel'] == 'email'
              ? ContactChannel.email
              : ContactChannel.phone;
          return homiziTransitionPage(
            state,
            ContactOtpScreen(channel: channel, link: true),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.role,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.personalize,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PersonalizeScreen()),
      ),
      GoRoute(
        path: RoutePaths.ownerSetup,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.partnerSetup,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.sharerSetup,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.roleReady,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.partnerHome,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PartnerDashboardScreen()),
      ),
      GoRoute(
        path: RoutePaths.more,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const MoreScreen()),
      ),
      GoRoute(
        path: RoutePaths.about,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AboutHomiziScreen()),
      ),
      GoRoute(
        path: RoutePaths.office,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const OfficeLocationScreen()),
      ),
      GoRoute(
        path: RoutePaths.officeSaved,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          OfficeSavedScreen(
            label: state.uri.queryParameters['label'] ?? 'Office',
            mode: state.uri.queryParameters['mode'] ?? '',
            minutes: state.uri.queryParameters['minutes'] ?? '',
            remote: state.uri.queryParameters['remote'] == '1',
            mapsEnabled: state.uri.queryParameters['maps'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.deepSearch,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ExploreScreen()),
      ),
      // Old addresses of the pre-canvas search wizard and matches deck.
      // Links saved before Jan 2027 open the canvas Filters and Results.
      GoRoute(
        path: RoutePaths.searchStart,
        redirect: (context, state) => RoutePaths.filters,
      ),
      GoRoute(
        path: RoutePaths.searchMatches,
        redirect: (context, state) => RoutePaths.explore,
      ),
      GoRoute(
        path: RoutePaths.filters,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const FiltersScreen()),
      ),
      GoRoute(
        path: RoutePaths.recentlyViewed,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const RecentlyViewedScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.savedSearches,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const SavedSearchesScreen()),
        ),
      ),
      GoRoute(
        path: '/listing/:id',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ListingDetailScreen(listingId: state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: RoutePaths.likes,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const TenantLikesScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.chats,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const ChatInboxScreen()),
        ),
        routes: [
          GoRoute(
            path: 'with',
            pageBuilder: (context, state) {
              final query = state.uri.queryParameters;
              return homiziTransitionPage(
                state,
                guardPrivateRoute(
                  state,
                  DirectChatScreen(
                    otherUserId: query['user'] ?? '',
                    otherName: query['name'] ?? 'Chat',
                    avatarUrl: query['avatar'],
                    listingId: query['listing'],
                    listingTitle: query['title'],
                    place: query['place'],
                    suggestGreeting: query['greet'] == '1',
                    profilePath: query['profile'],
                    offerVisits: query['visits'] == '1',
                  ),
                ),
              );
            },
          ),
          GoRoute(
            path: ':matchId',
            pageBuilder: (context, state) => homiziTransitionPage(
              state,
              guardPrivateRoute(
                state,
                ChatScreen(
                  matchId: state.pathParameters['matchId'] ?? '',
                  otherName: state.uri.queryParameters['name'] ?? 'Match',
                  listingTitle: state.uri.queryParameters['title'],
                  otherUserId: state.uri.queryParameters['user'],
                  avatarUrl: state.uri.queryParameters['avatar'],
                ),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/matches/:matchId/chat',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            ChatScreen(
              matchId: state.pathParameters['matchId'] ?? '',
              otherName: state.uri.queryParameters['name'] ?? 'Match',
              listingTitle: state.uri.queryParameters['title'],
              otherUserId: state.uri.queryParameters['user'],
              avatarUrl: state.uri.queryParameters['avatar'],
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.settings,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const SettingsScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.notifications,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const NotificationsScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.help,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const HelpScreen()),
      ),
      GoRoute(
        path: RoutePaths.tools,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ToolsScreen()),
      ),
      GoRoute(
        path: RoutePaths.rentReceipt,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ReceiptScreen()),
      ),
      GoRoute(
        path: RoutePaths.rentSplit,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            SplitScreen(
              roommates: splitRoommatesFromQuery(
                state.uri.queryParameters['with'],
              ),
              initialBhk: state.uri.queryParameters['bhk'],
              initialLocality: state.uri.queryParameters['place'],
              initialRentInr: int.tryParse(
                state.uri.queryParameters['rent'] ?? '',
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.rentAgreement,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AgreementScreen()),
      ),
      GoRoute(
        path: RoutePaths.moveInChecklist,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ChecklistScreen()),
      ),
      GoRoute(
        path: RoutePaths.depositTracker,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const DepositScreen()),
      ),
      GoRoute(
        path: RoutePaths.smartLiver,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const SmartLiverScreen()),
      ),
      GoRoute(
        path: RoutePaths.smartMove,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const SmartMoveScreen()),
      ),
      GoRoute(
        path: RoutePaths.privacy,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PrivacyPolicyPage()),
      ),
      GoRoute(
        path: RoutePaths.terms,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const TermsPage()),
      ),
      GoRoute(
        path: RoutePaths.support,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const SupportSafetyPage()),
      ),
      GoRoute(
        path: RoutePaths.deleteAccount,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const DeleteAccountPage()),
      ),
      GoRoute(
        path: RoutePaths.tenantProfile,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const TenantProfileScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.tenantSetup,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.tenantVisits,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const TenantVisitsScreen()),
      ),
      GoRoute(
        path: RoutePaths.tenantSearch,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const TenantSearchScreen()),
      ),
      // Agent B replaces this line with the tenant flow.
      GoRoute(
        path: RoutePaths.flowTenant,
        // This walk-through is built on sample homes and people. A build on
        // the hosted database shows only real accounts, so it opens Search.
        redirect: (context, state) =>
            ref.read(appConfigProvider).connectsToSupabase &&
                !ref.read(forceDemoModeProvider)
            ? RoutePaths.tenantSearch
            : null,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const TenantFlowScreen()),
      ),
      GoRoute(
        path: RoutePaths.flowBroker,
        redirect: (context, state) => RoutePaths.partnerSetup,
      ),
      GoRoute(
        path: RoutePaths.flowHost,
        redirect: (context, state) => readyLocation('host'),
      ),
      GoRoute(
        path: RoutePaths.flowListing,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ListingFlow(
            propertyId: state.uri.queryParameters['id'],
            fresh: state.uri.queryParameters['fresh'] != '0',
            brokerMode: state.uri.queryParameters['broker'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.tenantHome,
        redirect: (context, state) => RoutePaths.home,
      ),
      // Agent B replaces this line.
      GoRoute(
        path: RoutePaths.profileCreate,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.profileMe,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const ProfileMeScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.profileInquiries,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const ProfileInquiriesScreen()),
        ),
      ),
      // Agent D replaces this line.
      GoRoute(
        path: RoutePaths.listStart,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ListingFlow(
            propertyId: state.uri.queryParameters['id'],
            fresh: state.uri.queryParameters['fresh'] != '0',
            brokerMode: state.uri.queryParameters['broker'] == '1',
          ),
        ),
      ),
      // The old "What do you want to list?" chooser is gone: the canvas
      // wizard asks it on its first step.
      GoRoute(
        path: RoutePaths.postProperty,
        redirect: (context, state) =>
            postPropertyLocation(ref.read(currentRoleProvider)),
      ),
      GoRoute(
        path: RoutePaths.postOwner,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ListingFlow(
            postFlow: true,
            brokerMode: state.uri.queryParameters['broker'] == '1',
            fresh: state.uri.queryParameters['fresh'] != '0',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.postPg,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          state.uri.queryParameters['list'] == '1'
              ? const ListingFlow(postFlow: true, pgMode: true)
              : const PgOwnerHome(),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgAdd,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const PgAddScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgManage,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgRentPage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgRent,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgRentPage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgRoom,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgAddRoomPage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgAllocate,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgAllocatePage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
              bedId: state.uri.queryParameters['bed'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgVacate,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgVacatePage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
              bedId: state.uri.queryParameters['bed'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgUpdateRent,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgUpdateRentPage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgIssues,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            PgIssuesPage(
              propertyId: state.uri.queryParameters['id'] ?? '',
              title: state.uri.queryParameters['title'] ?? '',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgEnquiries,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const PgEnquiriesScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.pgSeekers,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const PgSeekersScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.postRoom,
        redirect: (context, state) =>
            postPropertyLocation(ref.read(currentRoleProvider)),
      ),
      GoRoute(
        path: RoutePaths.postRoomList,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ListingFlow(
            postFlow: true,
            roomSharerMode: true,
            initialIntent: state.uri.queryParameters['kind'] == 'full'
                ? 'whole_flat'
                : 'shared_space',
            initialPrivateRoom: state.uri.queryParameters['kind'] == 'private',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.postOwnerDone,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const OwnerPostedScreen()),
      ),
      GoRoute(
        path: RoutePaths.postPartner,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PartnerFlowScreen()),
      ),
      GoRoute(
        path: RoutePaths.postPartnerOtp,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PostOtpScreen()),
      ),
      GoRoute(
        path: RoutePaths.postPartnerDone,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PartnerSuccessScreen()),
      ),
      GoRoute(
        path: RoutePaths.postShared,
        redirect: (context, state) => SharedHomePaths.host,
      ),
      // Agent F: Set My Priorities. The saved confirmation is in priorityRoutes.
      GoRoute(
        path: RoutePaths.priorities,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          PrioritiesScreen(
            side: state.uri.queryParameters['side'],
            focus: state.uri.queryParameters['focus'],
            editing: state.uri.queryParameters['edit'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.profileRole,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      // Company and owner type are edited on the canvas profile.
      GoRoute(
        path: RoutePaths.hostProfile,
        redirect: (context, state) => RoutePaths.profileMe,
      ),
      GoRoute(
        path: RoutePaths.hostOnboard,
        redirect: (context, state) => readyLocation('host'),
      ),
      GoRoute(
        path: RoutePaths.requirement,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            RequirementFormScreen(
              seekerKind: state.uri.queryParameters['kind'],
              firstSearch: state.uri.queryParameters['setup'] == 'search',
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.flatmateMutual,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(state, const MutualInterestScreen()),
        ),
      ),
      GoRoute(
        path: RoutePaths.flatmateRooms,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          SharedRoomsScreen(
            entry: state.uri.queryParameters['entry'] == 'occupancy'
                ? OccupancyEntry.occupancy
                : OccupancyEntry.roomie,
          ),
        ),
      ),
      GoRoute(
        path: '/flatmate/person/:id',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          DesignedProfilePage(userId: state.pathParameters['id'] ?? ''),
        ),
      ),
      ...roommateFinderRoutes(),
      ...homiHouseRoutes(),
      ...sharedHomeRoutes(),
      GoRoute(
        path: RoutePaths.prioritiesSaved,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          PrioritiesSavedScreen(
            host: state.uri.queryParameters['side'] == 'host',
          ),
        ),
      ),
      // Agent G owns RoutePaths.matchSwipe inside intelligentMatchRoutes.
      ...intelligentMatchRoutes(),
      GoRoute(
        path: RoutePaths.hostHome,
        redirect: (context, state) => RoutePaths.ownerDashboard,
      ),
      GoRoute(
        path: RoutePaths.hostOptions,
        redirect: (context, state) => RoutePaths.hostHome,
      ),
      GoRoute(
        path: RoutePaths.hostLeads,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            const RoleGate(
              allowed: {
                HomiziRole.host,
                HomiziRole.broker,
                HomiziRole.roommate,
              },
              title: 'Host leads',
              message:
                  'Leads are for people who list homes. Switch role to open this desk.',
              child: HostLeadsScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.hostVisits,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          const RoleGate(
            allowed: {HomiziRole.host, HomiziRole.broker, HomiziRole.roommate},
            title: 'Host visits',
            message:
                'Visit requests are for people who list homes. Switch role to open this desk.',
            child: HostVisitsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.hostSeekers,
        redirect: (context, state) => RoutePaths.hostTopMatches,
      ),
      GoRoute(
        path: RoutePaths.hostTopMatches,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          guardPrivateRoute(
            state,
            const SeekerMatchesScreen(
              title: 'Top match profiles',
              topMatches: true,
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/seekers/preview/:id',
        pageBuilder: (context, state) {
          final extra = state.extra;
          return homiziTransitionPage(
            state,
            guardPrivateRoute(
              state,
              SeekerPreviewScreen(
                requirementId: state.pathParameters['id'] ?? '',
                args: extra is SeekerPreviewArgs ? extra : null,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.brokerRegister,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const BrokerRegistrationScreen()),
      ),
      GoRoute(
        path: RoutePaths.brokerProfile,
        redirect: (context, state) => RoutePaths.brokerRegister,
      ),
      GoRoute(
        path: RoutePaths.ownerRequests,
        redirect: (context, state) => SharedHomePaths.hostRequests,
      ),
      GoRoute(
        path: RoutePaths.ownerInquiries,
        redirect: (context, state) => RoutePaths.profileInquiries,
      ),
      GoRoute(
        path: RoutePaths.brokerSeekers,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          const SeekerMatchesScreen(
            title: 'Interested Seekers',
            showBrokerBadge: true,
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerHome,
        redirect: (context, state) => RoutePaths.partnerHome,
      ),
      GoRoute(
        path: RoutePaths.brokerBriefs,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const BrokerBriefsScreen()),
      ),
      GoRoute(
        path: '/broker/briefs/:requirementId',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          BrokerBriefScreen(
            requirementId: state.pathParameters['requirementId'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerListings,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const BrokerListingsScreen()),
      ),
      GoRoute(
        path: '/broker/listings/:listingId',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          BrokerListingScreen(
            listingId: state.pathParameters['listingId'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerLeads,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          const RoleGate(
            allowed: {HomiziRole.broker},
            title: 'Broker leads',
            message: 'This desk is for brokers. Switch role to open it.',
            child: BrokerLeadsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/broker/leads/:leadId',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          BrokerLeadScreen(leadId: state.pathParameters['leadId'] ?? ''),
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerVisits,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          const RoleGate(
            allowed: {HomiziRole.broker},
            title: 'Broker visits',
            message:
                'Broker visits are for the broker role. Switch role to open them.',
            child: BrokerVisitsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/broker/visits/:visitId',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          BrokerVisitScreen(visitId: state.pathParameters['visitId'] ?? ''),
        ),
      ),
      GoRoute(
        path: RoutePaths.listingEditor,
        pageBuilder: (context, state) {
          final id = state.uri.queryParameters['id'];
          final fresh = state.uri.queryParameters['fresh'] == '1';
          final broker = state.uri.queryParameters['broker'] == '1';
          final pg = state.uri.queryParameters['pg'] == '1';
          final photos = state.uri.queryParameters['photos'] == '1';
          return homiziTransitionPage(
            state,
            ListingFlow(
              propertyId: id,
              openPhotos: photos && id != null,
              fresh: fresh,
              brokerMode: broker,
              pgMode: pg,
              // Every listing is posted and edited in the canvas wizard.
              postFlow: true,
              showMarketing: false,
            ),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.forOwners,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ForOwnersScreen()),
      ),
      GoRoute(
        path: RoutePaths.ownerDashboard,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          const RoleGate(
            allowed: {HomiziRole.host, HomiziRole.broker, HomiziRole.roommate},
            title: 'Owner dashboard',
            message:
                'The dashboard is for people who list homes. Switch role to open it.',
            child: OwnerListingsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/owner/stats/:id',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          RoleGate(
            allowed: const {
              HomiziRole.host,
              HomiziRole.broker,
              HomiziRole.roommate,
            },
            title: 'Listing stats',
            message:
                'Listing stats are for people who list homes. Switch role to open them.',
            child: ListingStatsScreen(
              propertyId: state.pathParameters['id'] ?? '',
            ),
          ),
        ),
      ),
      // Photos are the canvas wizard's photo step (WizardPhotos.dc.html).
      GoRoute(
        path: RoutePaths.photoManager,
        redirect: (context, state) {
          final id =
              state.uri.queryParameters['id'] ??
              ref.read(listingDraftProvider).id;
          return id == null || id.isEmpty
              ? '${RoutePaths.listingEditor}?fresh=0'
              : '${RoutePaths.listingEditor}?id=$id&photos=1';
        },
      ),
      GoRoute(
        path: RoutePaths.listingPreview,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ListingPreviewScreen()),
      ),
      GoRoute(
        path: RoutePaths.moderation,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ModerationScreen()),
      ),
      GoRoute(
        path: RoutePaths.adminHome,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AdminHomeScreen()),
      ),
      GoRoute(
        path: RoutePaths.adminUsers,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AdminUsersScreen()),
      ),
      GoRoute(
        path: RoutePaths.adminReview,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AdminReviewScreen()),
      ),
      GoRoute(
        path: RoutePaths.adminPost,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AdminPostScreen()),
      ),
      GoRoute(
        path: RoutePaths.adminPosted,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          AdminPostedScreen(
            post: state.extra is OfficialPost
                ? state.extra! as OfficialPost
                : null,
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.services,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const ServicesHubScreen()),
      ),
      GoRoute(
        path: RoutePaths.serviceInfo,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ServiceInfoScreen(id: state.uri.queryParameters['id'] ?? 'appliance'),
        ),
      ),
      GoRoute(
        path: RoutePaths.myServices,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const MyServicesScreen()),
      ),
      GoRoute(
        path: '${RoutePaths.plans}/:kind',
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ServiceInfoScreen(id: state.pathParameters['kind'] ?? 'residential'),
        ),
      ),
      GoRoute(
        path: RoutePaths.serviceRequest,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ServiceRequestScreen(
            kind:
                serviceKindFromWire(state.uri.queryParameters['kind']) ??
                ServiceKind.cleaning,
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.payments,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PaymentsScreen()),
      ),
      GoRoute(
        path: RoutePaths.premium,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const PremiumScreen()),
      ),
      GoRoute(
        path: RoutePaths.agreements,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const AgreementsScreen()),
      ),
      GoRoute(
        path: RoutePaths.verifyIdentity,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const KycScreen()),
      ),
      GoRoute(
        path: RoutePaths.staffServiceLeads,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const StaffServiceLeadsScreen()),
      ),
      GoRoute(
        path: RoutePaths.report,
        pageBuilder: (context, state) => homiziTransitionPage(
          state,
          ReportBlockScreen(
            targetType: state.uri.queryParameters['targetType'] ?? 'listing',
            targetId: state.uri.queryParameters['targetId'] ?? '',
            blockedUserId: state.uri.queryParameters['blockedUserId'],
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.flats,
        pageBuilder: (context, state) =>
            homiziTransitionPage(state, const FlatsSwipeScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return HomeShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.home,
                pageBuilder: (context, state) =>
                    homiziTransitionPage(state, const HomeScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.explore,
                pageBuilder: (context, state) =>
                    homiziTransitionPage(state, const SearchDeckScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.roommate,
                pageBuilder: (context, state) =>
                    homiziTransitionPage(state, const RoommateScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.matches,
                pageBuilder: (context, state) => homiziTransitionPage(
                  state,
                  guardPrivateRoute(state, const MatchesScreen()),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.saved,
                pageBuilder: (context, state) => homiziTransitionPage(
                  state,
                  guardPrivateRoute(state, const SavedScreen()),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.seekers,
                pageBuilder: (context, state) => homiziTransitionPage(
                  state,
                  guardPrivateRoute(state, const BrokerSeekersGate()),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.listings,
                pageBuilder: (context, state) =>
                    homiziTransitionPage(state, const BrokerListingsGate()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.profile,
                pageBuilder: (context, state) => homiziTransitionPage(
                  state,
                  guardPrivateRoute(state, const ProfileEntry()),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _SessionRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}
