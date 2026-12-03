import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/role_gate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/session_redirect.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/admin/admin_screens.dart';
import 'package:homizi/features/agreements/agreements_screen.dart';
import 'package:homizi/features/auth/contact_otp_screen.dart';
import 'package:homizi/features/auth/login_confirm.dart';
import 'package:homizi/features/auth/login_screen.dart';
import 'package:homizi/features/auth/registration_finish_screen.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/bootstrap/splash_screen.dart';
import 'package:homizi/features/broker/broker_auth.dart';
import 'package:homizi/features/broker/broker_briefs_screen.dart';
import 'package:homizi/features/broker/broker_chats_screen.dart';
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
import 'package:homizi/features/explore/recently_viewed_screen.dart';
import 'package:homizi/features/explore/saved_searches_screen.dart';
import 'package:homizi/features/find_roomie/find_roomie_routes.dart';
import 'package:homizi/features/home/home_screen.dart';
import 'package:homizi/features/host/host_intent.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/host/host_visits_screen.dart';
import 'package:homizi/features/host_flow/listing_flow.dart';
import 'package:homizi/features/interest/swipe_screen.dart';
import 'package:homizi/features/legal/public_legal_pages.dart';
import 'package:homizi/features/likes/tenant_likes_screen.dart';
import 'package:homizi/features/listings/listing_preview_screen.dart';
import 'package:homizi/features/listings/photo_manager_screen.dart';
import 'package:homizi/features/matches/matches_screen.dart';
import 'package:homizi/features/matching/match_routes.dart';
import 'package:homizi/features/moderation/moderation_screen.dart';
import 'package:homizi/features/more/more_pages.dart';
import 'package:homizi/features/more/more_screen.dart';
import 'package:homizi/features/notifications/notifications_screen.dart';
import 'package:homizi/features/office/office_location_screen.dart';
import 'package:homizi/features/owner/for_owners_screen.dart';
import 'package:homizi/features/owner/listing_stats_screen.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_overview_screen.dart';
import 'package:homizi/features/payments/payments_screen.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/personalize/personalize_screen.dart';
import 'package:homizi/features/post_property/partner_dashboard_screen.dart'
    as post_partner;
import 'package:homizi/features/post_property/partner_flow_screen.dart';
import 'package:homizi/features/post_property/pg_owner_home.dart';
import 'package:homizi/features/post_property/post_confirm_screen.dart';
import 'package:homizi/features/post_property/post_otp_screen.dart';
import 'package:homizi/features/post_property/room_share_start.dart';
import 'package:homizi/features/premium/premium_screen.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_routes.dart';
import 'package:homizi/features/profile/host_profile_screen.dart';
import 'package:homizi/features/profile/profile_inquiries_screen.dart';
import 'package:homizi/features/profile/profile_me_screen.dart';
import 'package:homizi/features/profile/tenant_profile_screen.dart';
import 'package:homizi/features/profile_create/profile_create_screen.dart';
import 'package:homizi/features/requirements/requirement_form_screen.dart';
import 'package:homizi/features/roles/partner_dashboard_screen.dart';
import 'package:homizi/features/roles/role_flow.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/role_ready_screen.dart';
import 'package:homizi/features/roles/role_setup_screens.dart';
import 'package:homizi/features/roles/seeker_matches_screen.dart';
import 'package:homizi/features/roommates/finder/roommate_routes.dart';
import 'package:homizi/features/roommates/flatmate_return.dart';
import 'package:homizi/features/roommates/mutual_interest_screen.dart';
import 'package:homizi/features/roommates/roommate_detail_screen.dart';
import 'package:homizi/features/roommates/roommate_screen.dart';
import 'package:homizi/features/roommates/shared_rooms_screen.dart';
import 'package:homizi/features/safety/report_block_screen.dart';
import 'package:homizi/features/saved/saved_screen.dart';
import 'package:homizi/features/search_properties/search_entry.dart';
import 'package:homizi/features/search_properties/search_properties_screen.dart';
import 'package:homizi/features/seekers/host_match_deck.dart';
import 'package:homizi/features/seekers/seeker_preview_screen.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_request_screen.dart';
import 'package:homizi/features/services/services_hub_screen.dart';
import 'package:homizi/features/services/staff_service_leads_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shared_home/host_shared_home_screen.dart';
import 'package:homizi/features/shared_home/occupancy_search_screen.dart';
import 'package:homizi/features/shared_home/shared_home_routes.dart';
import 'package:homizi/features/shell/home_shell.dart';
import 'package:homizi/features/support/help_screen.dart';
import 'package:homizi/features/tenant/tenant_intent.dart';
import 'package:homizi/features/tenant/tenant_search_screen.dart';
import 'package:homizi/features/tenant/tenant_setup_screen.dart';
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

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh();
  ref.listen(sessionProvider, (previous, next) => refresh.ping());
  ref.listen(loginConfirmHoldProvider, (previous, next) => refresh.ping());
  ref.listen(registrationGateProvider, (previous, next) => refresh.ping());
  ref.listen(signOutHomeProvider, (previous, next) => refresh.ping());
  ref.listen(hostIntentProvider, (previous, next) => refresh.ping());
  ref.listen(tenantIntentProvider, (previous, next) => refresh.ping());
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: RoutePaths.splash,
    refreshListenable: refresh,
    observers: [HomiziToastRouteObserver()],
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final path = state.uri.path;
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
          return null;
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
      // Splash is only the opening mark. Home is the next page for everyone.
      if (state.uri.path == RoutePaths.splash || state.uri.path == '/') {
        if (session.phase == SessionPhase.booting) {
          return state.uri.path == RoutePaths.splash ? null : RoutePaths.splash;
        }
        return RoutePaths.home;
      }
      final skipLogin = stagingWebSkipsLogin(
        ref.read(appConfigProvider),
        isWeb: kIsWeb,
      );
      if (skipLogin &&
          (session.phase == SessionPhase.signedOut ||
              session.phase == SessionPhase.needsConsent)) {
        unawaited(ref.read(sessionProvider.notifier).enterForcedDemo());
      }
      final choice = ref.read(splashDestinationProvider);
      if (choice != null &&
          choice.isNotEmpty &&
          state.uri.path == RoutePaths.splash) {
        if (session.phase == SessionPhase.ready) {
          return choice;
        }
        return null;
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
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const HomiziBackButton(),
        title: Text(homiziText(context, 'Page not available')),
      ),
      body: Center(
        child: Text(
          homiziText(context, state.error?.toString() ?? 'Unknown route'),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        builder: (context, state) => const FadeUp(child: SplashScreen()),
      ),
      GoRoute(
        path: RoutePaths.demoDone,
        builder: (context, state) => DemoSuccessScreen(
          title: state.uri.queryParameters['title'] ?? 'Saved',
          detail:
              state.uri.queryParameters['detail'] ??
              'This step is done for the demo.',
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
        builder: (context, state) => const FadeUp(child: LoginScreen()),
      ),
      GoRoute(
        path: RoutePaths.registerFinish,
        builder: (context, state) => FadeUp(
          child: RegistrationFinishScreen(
            ready: state.uri.queryParameters['ready'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.loginPhone,
        builder: (context, state) => const ContactOtpScreen(),
      ),
      GoRoute(
        path: RoutePaths.verifyContact,
        builder: (context, state) {
          final channel = state.uri.queryParameters['channel'] == 'email'
              ? ContactChannel.email
              : ContactChannel.phone;
          return ContactOtpScreen(channel: channel, link: true);
        },
      ),
      GoRoute(
        path: RoutePaths.role,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.personalize,
        builder: (context, state) => const PersonalizeScreen(),
      ),
      GoRoute(
        path: RoutePaths.ownerSetup,
        redirect: (context, state) => readyLocation('host'),
      ),
      GoRoute(
        path: RoutePaths.partnerSetup,
        builder: (context, state) => const PartnerSetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.sharerSetup,
        builder: (context, state) => const SharerSetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.roleReady,
        builder: (context, state) => RoleReadyScreen(
          role: state.uri.queryParameters['role'] ?? 'tenant',
        ),
      ),
      GoRoute(
        path: RoutePaths.partnerHome,
        builder: (context, state) => const PartnerDashboardScreen(),
      ),
      GoRoute(
        path: RoutePaths.more,
        builder: (context, state) => const MoreScreen(),
      ),
      GoRoute(
        path: RoutePaths.about,
        builder: (context, state) => const AboutHomiziScreen(),
      ),
      GoRoute(
        path: RoutePaths.office,
        builder: (context, state) => const OfficeLocationScreen(),
      ),
      GoRoute(
        path: RoutePaths.officeSaved,
        builder: (context, state) => OfficeSavedScreen(
          label: state.uri.queryParameters['label'] ?? 'Office',
          mode: state.uri.queryParameters['mode'] ?? '',
          minutes: state.uri.queryParameters['minutes'] ?? '',
          remote: state.uri.queryParameters['remote'] == '1',
          mapsEnabled: state.uri.queryParameters['maps'] == '1',
        ),
      ),
      GoRoute(
        path: RoutePaths.searchStart,
        builder: (context, state) =>
            SearchEntry(editing: state.uri.queryParameters['edit'] == '1'),
      ),
      GoRoute(
        path: RoutePaths.searchMatches,
        builder: (context, state) => const SearchMatchesScreen(),
      ),
      GoRoute(
        path: RoutePaths.filters,
        redirect: (context, state) => RoutePaths.searchStart,
      ),
      GoRoute(
        path: RoutePaths.recentlyViewed,
        builder: (context, state) =>
            guardPrivateRoute(state, const RecentlyViewedScreen()),
      ),
      GoRoute(
        path: RoutePaths.savedSearches,
        builder: (context, state) =>
            guardPrivateRoute(state, const SavedSearchesScreen()),
      ),
      GoRoute(
        path: '/listing/:id',
        builder: (context, state) =>
            FadeUp(
              child: ListingDetailScreen(
                listingId: state.pathParameters['id'] ?? '',
              ),
            ),
      ),
      GoRoute(
        path: RoutePaths.likes,
        builder: (context, state) =>
            guardPrivateRoute(
              state,
              const FadeUp(child: TenantLikesScreen()),
            ),
      ),
      GoRoute(
        path: RoutePaths.chats,
        builder: (context, state) =>
            guardPrivateRoute(
              state,
              const FadeUp(child: ChatInboxScreen()),
            ),
        routes: [
          GoRoute(
            path: 'with',
            builder: (context, state) {
              final query = state.uri.queryParameters;
              return guardPrivateRoute(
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
                ),
              );
            },
          ),
          GoRoute(
            path: ':matchId',
            builder: (context, state) => guardPrivateRoute(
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
        ],
      ),
      GoRoute(
        path: '/matches/:matchId/chat',
        builder: (context, state) => guardPrivateRoute(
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
      GoRoute(
        path: RoutePaths.settings,
        redirect: (context, state) => RoutePaths.profileMe,
      ),
      GoRoute(
        path: RoutePaths.notifications,
        builder: (context, state) =>
            guardPrivateRoute(state, const NotificationsScreen()),
      ),
      GoRoute(
        path: RoutePaths.help,
        builder: (context, state) => const HelpScreen(),
      ),
      GoRoute(
        path: RoutePaths.tools,
        builder: (context, state) => const ToolsScreen(),
      ),
      GoRoute(
        path: RoutePaths.rentReceipt,
        builder: (context, state) => const ReceiptScreen(),
      ),
      GoRoute(
        path: RoutePaths.rentSplit,
        builder: (context, state) => guardPrivateRoute(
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
      GoRoute(
        path: RoutePaths.rentAgreement,
        builder: (context, state) => const AgreementScreen(),
      ),
      GoRoute(
        path: RoutePaths.moveInChecklist,
        builder: (context, state) => const ChecklistScreen(),
      ),
      GoRoute(
        path: RoutePaths.depositTracker,
        builder: (context, state) => const DepositScreen(),
      ),
      GoRoute(
        path: RoutePaths.smartLiver,
        builder: (context, state) => const SmartLiverScreen(),
      ),
      GoRoute(
        path: RoutePaths.smartMove,
        builder: (context, state) => const SmartMoveScreen(),
      ),
      GoRoute(
        path: RoutePaths.privacy,
        builder: (context, state) => const PrivacyPolicyPage(),
      ),
      GoRoute(
        path: RoutePaths.terms,
        builder: (context, state) => const TermsPage(),
      ),
      GoRoute(
        path: RoutePaths.support,
        builder: (context, state) => const SupportSafetyPage(),
      ),
      GoRoute(
        path: RoutePaths.deleteAccount,
        builder: (context, state) => const DeleteAccountPage(),
      ),
      GoRoute(
        path: RoutePaths.tenantProfile,
        builder: (context, state) =>
            guardPrivateRoute(state, const TenantProfileScreen()),
      ),
      GoRoute(
        path: RoutePaths.tenantSetup,
        builder: (context, state) => const TenantSetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.tenantVisits,
        builder: (context, state) => const TenantVisitsScreen(),
      ),
      GoRoute(
        path: RoutePaths.tenantSearch,
        builder: (context, state) => const TenantSearchScreen(),
      ),
      // Agent B replaces this line with the tenant flow.
      GoRoute(
        path: RoutePaths.flowTenant,
        builder: (context, state) => const TenantFlowScreen(),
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
        builder: (context, state) => ListingFlow(
          propertyId: state.uri.queryParameters['id'],
          fresh: state.uri.queryParameters['fresh'] != '0',
          brokerMode: state.uri.queryParameters['broker'] == '1',
        ),
      ),
      GoRoute(
        path: RoutePaths.tenantHome,
        redirect: (context, state) => RoutePaths.home,
      ),
      // Agent B replaces this line.
      GoRoute(
        path: RoutePaths.profileCreate,
        builder: (context, state) => FadeUp(
          child: ProfileCreateScreen(
            registrationFinish: state.uri.queryParameters['registration'] == '1',
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.profileMe,
        builder: (context, state) =>
            guardPrivateRoute(state, const ProfileMeScreen()),
      ),
      GoRoute(
        path: RoutePaths.profileInquiries,
        builder: (context, state) =>
            guardPrivateRoute(state, const ProfileInquiriesScreen()),
      ),
      // Agent D replaces this line.
      GoRoute(
        path: RoutePaths.listStart,
        builder: (context, state) => ListingFlow(
          propertyId: state.uri.queryParameters['id'],
          fresh: state.uri.queryParameters['fresh'] != '0',
          brokerMode: state.uri.queryParameters['broker'] == '1',
        ),
      ),
      GoRoute(
        path: RoutePaths.postProperty,
        builder: (context, state) => const PostPropertyEntry(),
      ),
      GoRoute(
        path: RoutePaths.postOwner,
        builder: (context, state) => ListingFlow(
          postFlow: true,
          brokerMode: state.uri.queryParameters['broker'] == '1',
          fresh: state.uri.queryParameters['fresh'] != '0',
        ),
      ),
      GoRoute(
        path: RoutePaths.postPg,
        builder: (context, state) => state.uri.queryParameters['list'] == '1'
            ? const ListingFlow(postFlow: true, pgMode: true)
            : const PgOwnerHome(),
      ),
      GoRoute(
        path: RoutePaths.postRoom,
        builder: (context, state) => const RoomShareStart(),
      ),
      GoRoute(
        path: RoutePaths.postRoomList,
        builder: (context, state) => ListingFlow(
          postFlow: true,
          roomSharerMode: true,
          initialIntent: state.uri.queryParameters['kind'] == 'full'
              ? 'whole_flat'
              : 'shared_space',
        ),
      ),
      GoRoute(
        path: RoutePaths.postOwnerDone,
        builder: (context, state) => const OwnerPostedScreen(),
      ),
      GoRoute(
        path: RoutePaths.postPartner,
        builder: (context, state) => const PartnerFlowScreen(),
      ),
      GoRoute(
        path: RoutePaths.postPartnerOtp,
        builder: (context, state) => const PostOtpScreen(),
      ),
      GoRoute(
        path: RoutePaths.postPartnerDone,
        builder: (context, state) => const PartnerSuccessScreen(),
      ),
      GoRoute(
        path: RoutePaths.postPartnerHome,
        builder: (context, state) =>
            const post_partner.PartnerDashboardScreen(),
      ),
      GoRoute(
        path: RoutePaths.postPartnerListings,
        builder: (context, state) => const post_partner.PartnerListingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.postPartnerEnquiries,
        builder: (context, state) =>
            const post_partner.PartnerEnquiriesScreen(),
      ),
      GoRoute(
        path: RoutePaths.postShared,
        builder: (context, state) =>
            const HostSharedHomeScreen(postChrome: true),
      ),
      // Agent F: Set My Priorities. The saved confirmation is in priorityRoutes.
      GoRoute(
        path: RoutePaths.priorities,
        builder: (context, state) => PrioritiesScreen(
          side: state.uri.queryParameters['side'],
          editing: state.uri.queryParameters['edit'] == '1',
        ),
      ),
      GoRoute(
        path: RoutePaths.profileRole,
        redirect: (context, state) => RoutePaths.registerFinish,
      ),
      GoRoute(
        path: RoutePaths.hostProfile,
        builder: (context, state) =>
            guardPrivateRoute(state, const HostProfileScreen()),
      ),
      GoRoute(
        path: RoutePaths.hostOnboard,
        redirect: (context, state) => readyLocation('host'),
      ),
      GoRoute(
        path: RoutePaths.requirement,
        builder: (context, state) => guardPrivateRoute(
          state,
          RequirementFormScreen(seekerKind: state.uri.queryParameters['kind']),
        ),
      ),
      GoRoute(
        path: RoutePaths.flatmateMutual,
        builder: (context, state) =>
            guardPrivateRoute(state, const MutualInterestScreen()),
      ),
      GoRoute(
        path: RoutePaths.flatmateRooms,
        builder: (context, state) => SharedRoomsScreen(
          entry: state.uri.queryParameters['entry'] == 'occupancy'
              ? OccupancyEntry.occupancy
              : OccupancyEntry.roomie,
        ),
      ),
      GoRoute(
        path: '/flatmate/person/:id',
        builder: (context, state) =>
            RoommateDetailScreen(seekerId: state.pathParameters['id'] ?? ''),
      ),
      ...roommateFinderRoutes(),
      ...findRoomieRoutes(),
      ...sharedHomeRoutes(),
      GoRoute(
        path: RoutePaths.prioritiesSaved,
        builder: (context, state) => PrioritiesSavedScreen(
          host: state.uri.queryParameters['side'] == 'host',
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
        builder: (context, state) => guardPrivateRoute(
          state,
          const RoleGate(
            allowed: {HomiziRole.host, HomiziRole.broker},
            title: 'Host leads',
            message:
                'Leads are for hosts and brokers. Switch role to open this desk.',
            child: HostLeadsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: RoutePaths.hostVisits,
        builder: (context, state) => const RoleGate(
          allowed: {HomiziRole.host, HomiziRole.broker},
          title: 'Host visits',
          message:
              'Visit requests are for hosts and brokers. Switch role to open this desk.',
          child: HostVisitsScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.hostSeekers,
        builder: (context, state) =>
            guardPrivateRoute(state, const HostMatchDeck()),
      ),
      GoRoute(
        path: RoutePaths.hostTopMatches,
        builder: (context, state) => guardPrivateRoute(
          state,
          const SeekerMatchesScreen(
            title: 'Top match profiles',
            topMatches: true,
          ),
        ),
      ),
      GoRoute(
        path: '/seekers/preview/:id',
        builder: (context, state) {
          final extra = state.extra;
          return guardPrivateRoute(
            state,
            SeekerPreviewScreen(
              requirementId: state.pathParameters['id'] ?? '',
              args: extra is SeekerPreviewArgs ? extra : null,
            ),
          );
        },
      ),
      GoRoute(
        path: RoutePaths.brokerRegister,
        builder: (context, state) => const BrokerRegistrationScreen(),
      ),
      GoRoute(
        path: RoutePaths.brokerSeekers,
        builder: (context, state) => const SeekerMatchesScreen(
          title: 'Interested Seekers',
          showBrokerBadge: true,
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerHome,
        redirect: (context, state) => RoutePaths.partnerHome,
      ),
      GoRoute(
        path: RoutePaths.brokerBriefs,
        builder: (context, state) => const BrokerBriefsScreen(),
      ),
      GoRoute(
        path: '/broker/briefs/:requirementId',
        builder: (context, state) => BrokerBriefScreen(
          requirementId: state.pathParameters['requirementId'] ?? '',
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerListings,
        builder: (context, state) => const BrokerListingsScreen(),
      ),
      GoRoute(
        path: '/broker/listings/:listingId',
        builder: (context, state) => BrokerListingScreen(
          listingId: state.pathParameters['listingId'] ?? '',
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerLeads,
        builder: (context, state) => const RoleGate(
          allowed: {HomiziRole.broker},
          title: 'Broker leads',
          message: 'This desk is for brokers. Switch role to open it.',
          child: BrokerLeadsScreen(),
        ),
      ),
      GoRoute(
        path: '/broker/leads/:leadId',
        builder: (context, state) =>
            BrokerLeadScreen(leadId: state.pathParameters['leadId'] ?? ''),
      ),
      GoRoute(
        path: RoutePaths.brokerChats,
        builder: (context, state) => const RoleGate(
          allowed: {HomiziRole.broker},
          title: 'Broker chats',
          message:
              'Broker chats are for the broker role. Switch role to open them.',
          child: BrokerChatsScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.brokerVisits,
        builder: (context, state) => const RoleGate(
          allowed: {HomiziRole.broker},
          title: 'Broker visits',
          message:
              'Broker visits are for the broker role. Switch role to open them.',
          child: BrokerVisitsScreen(),
        ),
      ),
      GoRoute(
        path: '/broker/visits/:visitId',
        builder: (context, state) =>
            BrokerVisitScreen(visitId: state.pathParameters['visitId'] ?? ''),
      ),
      GoRoute(
        path: RoutePaths.listingEditor,
        builder: (context, state) {
          final id = state.uri.queryParameters['id'];
          final fresh = state.uri.queryParameters['fresh'] == '1';
          return ListingFlow(
            propertyId: id,
            fresh: fresh,
            brokerMode: state.uri.queryParameters['broker'] == '1',
            showMarketing: fresh && id == null,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.forOwners,
        builder: (context, state) => const ForOwnersScreen(),
      ),
      GoRoute(
        path: RoutePaths.ownerDashboard,
        builder: (context, state) => const RoleGate(
          allowed: {HomiziRole.host, HomiziRole.broker},
          title: 'Owner dashboard',
          message:
              'The owner dashboard is for hosts and brokers. Switch role to open it.',
          child: OwnerDashboardScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.ownerOverview,
        builder: (context, state) => const RoleGate(
          allowed: {HomiziRole.host, HomiziRole.broker},
          title: 'Owner overview',
          message:
              'Owner tools are for hosts and brokers. Switch role to open them.',
          child: OwnerOverviewScreen(),
        ),
      ),
      GoRoute(
        path: '/owner/stats/:id',
        builder: (context, state) =>
            ListingStatsScreen(propertyId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: RoutePaths.photoManager,
        builder: (context, state) => const PhotoManagerScreen(),
      ),
      GoRoute(
        path: RoutePaths.listingPreview,
        builder: (context, state) => const ListingPreviewScreen(),
      ),
      GoRoute(
        path: RoutePaths.moderation,
        builder: (context, state) => const ModerationScreen(),
      ),
      GoRoute(
        path: RoutePaths.adminHome,
        builder: (context, state) => const AdminHomeScreen(),
      ),
      GoRoute(
        path: RoutePaths.adminUsers,
        builder: (context, state) => const AdminUsersScreen(),
      ),
      GoRoute(
        path: RoutePaths.adminReview,
        builder: (context, state) => const AdminReviewScreen(),
      ),
      GoRoute(
        path: RoutePaths.services,
        builder: (context, state) => const ServicesHubScreen(),
      ),
      GoRoute(
        path: RoutePaths.serviceInfo,
        builder: (context, state) => ServiceInfoScreen(
          id: state.uri.queryParameters['id'] ?? 'appliance',
        ),
      ),
      GoRoute(
        path: RoutePaths.myServices,
        builder: (context, state) => const MyServicesScreen(),
      ),
      GoRoute(
        path: '${RoutePaths.plans}/:kind',
        builder: (context, state) => ServiceInfoScreen(
          id: state.pathParameters['kind'] ?? 'residential',
        ),
      ),
      GoRoute(
        path: RoutePaths.serviceRequest,
        builder: (context, state) => ServiceRequestScreen(
          kind:
              serviceKindFromWire(state.uri.queryParameters['kind']) ??
              ServiceKind.cleaning,
        ),
      ),
      GoRoute(
        path: RoutePaths.payments,
        builder: (context, state) => const PaymentsScreen(),
      ),
      GoRoute(
        path: RoutePaths.premium,
        builder: (context, state) => const PremiumScreen(),
      ),
      GoRoute(
        path: RoutePaths.agreements,
        builder: (context, state) => const AgreementsScreen(),
      ),
      GoRoute(
        path: RoutePaths.verifyIdentity,
        builder: (context, state) => const KycScreen(),
      ),
      GoRoute(
        path: RoutePaths.staffServiceLeads,
        builder: (context, state) => const StaffServiceLeadsScreen(),
      ),
      GoRoute(
        path: RoutePaths.report,
        builder: (context, state) => ReportBlockScreen(
          targetType: state.uri.queryParameters['targetType'] ?? 'listing',
          targetId: state.uri.queryParameters['targetId'] ?? '',
          blockedUserId: state.uri.queryParameters['blockedUserId'],
        ),
      ),
      GoRoute(
        path: RoutePaths.flats,
        builder: (context, state) => const FlatsSwipeScreen(),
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
                builder: (context, state) => const FadeUp(child: HomeScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.explore,
                builder: (context, state) =>
                    const FadeUp(child: ExploreScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.roommate,
                builder: (context, state) =>
                    const FadeUp(child: RoommateScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.discover,
                builder: (context, state) => const SwipeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.matches,
                builder: (context, state) =>
                    guardPrivateRoute(state, const MatchesScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.saved,
                builder: (context, state) =>
                    guardPrivateRoute(state, const SavedScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.seekers,
                builder: (context, state) =>
                    guardPrivateRoute(state, const BrokerSeekersGate()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.listings,
                builder: (context, state) => const BrokerListingsGate(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.profile,
                builder: (context, state) =>
                    guardPrivateRoute(state, const ProfileEntry()),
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
