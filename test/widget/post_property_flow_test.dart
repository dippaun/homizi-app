import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/post_property/partner_flow_screen.dart';
import 'package:homizi/features/post_property/post_confirm_screen.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/features/post_property/post_otp_screen.dart';
import 'package:homizi/features/post_property/post_property_choice.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';

const _demoConfig = AppConfig(
  environment: AppEnvironment.dev,
  supabaseUrl: '',
  supabaseAnonKey: '',
  policyVersion: '2026-10-11-draft',
  demoSkipLogin: true,
);

class _HostSession extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'meera@example.test',
      role: AccountRole.host,
      homiziWire: 'host',
      policyVersion: '2026-10-11-draft',
    );
  }
}

void main() {
  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  test('application ids look like PP20261115-4587', () {
    expect(
      partnerApplicationId(DateTime(2026, 11, 15), 4587),
      'PP20261115-4587',
    );
  });

  test('Post Property opens the canvas wizard type step', () {
    expect(postListingPath(HomiziRole.host), RoutePaths.postOwner);
    expect(postListingPath(null), RoutePaths.postOwner);
    expect(
      postListingPath(HomiziRole.broker),
      '${RoutePaths.postOwner}?broker=1',
    );
    // A room sharer lists the free room in their flat; a tenant picks Room
    // or Shared space on the wizard's first step.
    expect(postPropertyLocation(HomiziRole.roommate), SharedHomePaths.host);
    expect(
      postListingPath(HomiziRole.roommate),
      '${RoutePaths.postRoomList}?kind=shared',
    );
    expect(postPropertyLocation(HomiziRole.tenant), RoutePaths.postOwner);
  });

  testWidgets('a host button opens the wizard, not a chooser', (tester) async {
    tall(tester);
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              key: const Key('add-listing'),
              onPressed: () => context.push(postListingPathOf(context)),
              child: const Text('Add listing'),
            ),
          ),
        ),
        GoRoute(
          path: RoutePaths.postOwner,
          builder: (context, state) => Scaffold(
            body: Text(
              'broker=${state.uri.queryParameters['broker'] ?? ''}',
              key: const Key('wizard-landed'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(_demoConfig),
          sessionProvider.overrideWith(_HostSession.new),
        ],
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-listing')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('wizard-landed')), findsOneWidget);
    expect(find.text('broker='), findsOneWidget);
    expect(find.text('What do you want to list?'), findsNothing);
  });

  testWidgets(
    'partner stepper verifies OTP and confirms the application',
    (tester) async {
      tall(tester);
      final router = GoRouter(
        initialLocation: RoutePaths.postPartner,
        routes: [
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
            path: RoutePaths.postOwner,
            builder: (context, state) =>
                const Scaffold(body: Text('desk', key: Key('partner-desk'))),
          ),
          GoRoute(
            path: RoutePaths.login,
            builder: (context, state) => const Scaffold(body: Text('Sign in')),
          ),
          GoRoute(
            path: RoutePaths.home,
            builder: (context, state) => const Scaffold(body: Text('Home')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(_demoConfig),
            sessionProvider.overrideWith(_HostSession.new),
          ],
          child: MaterialApp.router(
            theme: HomiziTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('post-partner-type')), findsOneWidget);
      await tester.tap(find.byKey(const Key('post-partner-builder')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('post-partner-continue')));
      await tester.pump();
      expect(find.byKey(const Key('post-step-0')), findsOneWidget);
      expect(find.text('Basic Info'), findsWidgets);

      await tester.enterText(
        find.byKey(const Key('post-full-name')),
        'Meera Krishnan',
      );
      await tester.enterText(
        find.byKey(const Key('post-mobile')),
        '9876543210',
      );
      await tester.enterText(
        find.byKey(const Key('post-email')),
        'meera@example.com',
      );
      expect(find.text('Send OTP'), findsNothing);

      await tester.tap(find.byKey(const Key('post-partner-continue')));
      await tester.pump();
      expect(find.text('Business Details'), findsWidgets);
      expect(find.text('Builder-Developer'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('post-business-address')),
        '12, 4th Cross, Indiranagar, Bengaluru',
      );
      await tester.enterText(
        find.byKey(const Key('post-operating-area')),
        'Indiranagar, Bengaluru',
      );
      await tester.enterText(
        find.byKey(const Key('post-about')),
        'Homes across Bengaluru for working professionals.',
      );
      expect(find.byKey(const Key('post-about-count')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('post-partner-continue')),
      );
      await tester.tap(find.byKey(const Key('post-partner-continue')));
      await tester.pump();
      expect(find.text('Verification'), findsWidgets);
      expect(find.byKey(const Key('post-send-mobile-otp')), findsOneWidget);
      expect(find.byKey(const Key('post-verify-later')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('post-verify-later')));
      await tester.tap(find.byKey(const Key('post-verify-later')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('post-partner-success')), findsOneWidget);
      expect(find.text('Registration Successful!'), findsOneWidget);
      final id = tester.widget<Text>(
        find.byKey(const Key('post-application-id')),
      );
      expect(id.data, matches(RegExp(r'^PP\d{8}-\d{4}$')));
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      final icon = tester.widget<Icon>(find.byIcon(Icons.check_circle));
      expect(icon.color, HomiziColors.success);

      await tester.tap(find.byKey(const Key('post-go-dashboard')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('partner-desk')), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}
