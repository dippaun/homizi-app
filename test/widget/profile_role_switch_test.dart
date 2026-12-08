import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/profile/profile_deep_page.dart';
import 'package:homizi/features/profile/profile_me_screen.dart';
import 'package:homizi/features/profile/profile_view_role.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(debugResetProfileViewRoles);

  test(
    'host completion drops tenant prompts and keeps each user choice',
    () async {
      final host = profileViewCompleteness(
        viewRole: profileViewHost,
        draft: _filledDraft,
        profile: const TenantProfile(),
        aadhaarVerified: false,
        preferredTenantReady: true,
      );
      expect(host.gaps.map((gap) => gap.field), ['listings']);
      expect(host.gaps.map((gap) => gap.field), isNot(contains('roommate')));
      expect(host.gaps.map((gap) => gap.field), isNot(contains('office')));
      expect(host.gaps.map((gap) => gap.field), isNot(contains('priorities')));

      final tenant = profileViewCompleteness(
        viewRole: profileViewTenant,
        draft: _filledDraft,
        profile: const TenantProfile(),
        aadhaarVerified: false,
      );
      expect(tenant.gaps.map((gap) => gap.field), contains('roommate'));

      await writeProfileViewRole('user-a', profileViewHost);
      await writeProfileViewRole('user-b', profileViewTenant);
      expect(await readProfileViewRole('user-a'), profileViewHost);
      expect(peekProfileViewRole('user-b'), profileViewTenant);
      expect(profileViewIsHost('owner'), isTrue);
      expect(profileViewIsHost('broker'), isTrue);
      // Trim 20261210: owner / broker business answers are no longer asked.
      expect(
        profilePropertyDetailLines(homes: const [], tags: _filledDraft.tags),
        isNot(
          containsAll([
            'You own as · Individual',
            'Deals in · Residential rent',
            'Cities · Ahmedabad',
          ]),
        ),
      );
      expect(profilePreferredTenantLines(tags: _filledDraft.tags), isEmpty);
    },
  );

  testWidgets('I use Homizi as is Tenant or Host and hides the other side', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var role = profileViewTenant;
    Future<void> pump() {
      return tester.pumpWidget(
        MaterialApp(
          theme: HomiziTheme.light(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                final host = role == profileViewHost;
                return ProfileDeepPage(
                  own: true,
                  name: 'Rohan Sharma',
                  role: role,
                  onRole: (id) => setState(
                    () => role = profileViewIsHost(id)
                        ? profileViewHost
                        : profileViewTenant,
                  ),
                  percent: host ? 100 : 80,
                  gaps: host
                      ? const []
                      : const ['Roommate requirements', 'Office'],
                  budgetMin: 8000,
                  budgetMax: 15000,
                  moveIn: '1 Jun 2026',
                  homeType: '2 BHK',
                  areas: 'Bodakdev',
                  homes: _home,
                  propertyDetails: const [
                    'Rent · ₹18,000 / month',
                    'You own as · Individual',
                    'Deals in · Residential rent',
                  ],
                  preferredTenants: const ['Families'],
                  hostPriorityLines: const [
                    'Tenant budget · ₹15,000 – ₹20,000 / month',
                  ],
                  leadLines: const ['2 interested', '1 visit request'],
                  life: const ['Vegetarian'],
                  quote: 'Quiet flatmate',
                );
              },
            ),
          ),
        ),
      );
    }

    await pump();
    expect(find.text('I USE HOMIZI AS'), findsOneWidget);
    expect(find.byKey(const Key('profile-use-as-tenant')), findsOneWidget);
    expect(find.byKey(const Key('profile-use-as-host')), findsOneWidget);
    expect(find.byKey(const Key('profile-use-as-owner')), findsNothing);
    expect(find.byKey(const Key('profile-use-as-broker')), findsNothing);
    expect(find.text('Owner'), findsNothing);
    expect(find.text('Broker'), findsNothing);
    expect(
      find.text('Showing your tenant details. Tap another role to switch.'),
      findsOneWidget,
    );
    expect(find.text('My move'), findsOneWidget);
    expect(find.text('1 Jun 2026'), findsOneWidget);
    expect(find.textContaining('₹8,000'), findsOneWidget);
    expect(find.text('Roommate requirements'), findsOneWidget);
    // Trim 20261210: the bio is no longer asked or shown.
    expect(find.textContaining('Quiet flatmate'), findsNothing);
    expect(find.text('My listings'), findsNothing);
    expect(find.text('Property details'), findsNothing);
    expect(find.text('Preferred tenant'), findsNothing);
    expect(find.text('Host priorities'), findsNothing);
    expect(find.text('Leads'), findsNothing);
    expect(find.text('2 answers make your matches sharper'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-use-as-host')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.text('Showing your host details. Tap another role to switch.'),
      findsOneWidget,
    );
    expect(find.text('My listings'), findsOneWidget);
    expect(find.text('Lake view'), findsOneWidget);
    expect(find.text('Property details'), findsOneWidget);
    expect(find.text('You own as · Individual'), findsNothing);
    expect(find.text('Deals in · Residential rent'), findsNothing);
    expect(find.text('Preferred tenant'), findsNothing);
    expect(find.text('Families'), findsNothing);
    expect(find.text('Host priorities'), findsOneWidget);
    expect(find.text('Leads'), findsWidgets);
    expect(find.text('2 interested'), findsOneWidget);
    expect(find.text('My move'), findsNothing);
    expect(find.text('1 Jun 2026'), findsNothing);
    expect(find.textContaining('₹8,000'), findsNothing);
    expect(find.text('Roommate requirements'), findsNothing);
    expect(find.text('Office'), findsNothing);
    expect(find.textContaining('Quiet flatmate'), findsNothing);
    expect(find.text('Vegetarian'), findsNothing);
    expect(find.text('Saved searches'), findsNothing);
    expect(find.byKey(const Key('profile-role-completion')), findsNothing);
    expect(find.text('Owner'), findsNothing);
    expect(find.text('Broker'), findsNothing);

    await tester.tap(find.byKey(const Key('profile-use-as-tenant')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('My move'), findsOneWidget);
    expect(find.text('My listings'), findsNothing);
    expect(find.text('Roommate requirements'), findsOneWidget);
  });

  testWidgets(
    'the Tenant or Host choice persists per user id',
    (tester) async {
      tester.view.physicalSize = const Size(390, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = ProfileCreateStore(DemoAccountGateway())
        ..draft = _filledDraft;

      await _pumpMe(tester, store, 'user-a');
      expect(
        find.text('Showing your tenant details. Tap another role to switch.'),
        findsOneWidget,
      );
      expect(find.text('My move'), findsOneWidget);
      expect(find.text('Roommate requirements'), findsOneWidget);
      expect(find.text('You own as · Individual'), findsNothing);

      await tester.tap(find.byKey(const Key('profile-use-as-host')));
      await tester.pumpAndSettle();
      expect(
        find.text('Showing your host details. Tap another role to switch.'),
        findsOneWidget,
      );
      expect(find.text('My move'), findsNothing);
      expect(find.text('Roommate requirements'), findsNothing);
      expect(find.text('You own as · Individual'), findsNothing);
      expect(find.text('Families'), findsNothing);
      expect(find.text('Deals in · Residential rent'), findsNothing);
      expect(find.text('My listings'), findsOneWidget);
      expect(find.text('1 Jun 2026'), findsNothing);

      await _pumpMe(tester, store, 'user-b');
      expect(
        find.text('Showing your tenant details. Tap another role to switch.'),
        findsOneWidget,
      );
      expect(find.text('My move'), findsOneWidget);
      expect(peekProfileViewRole('user-a'), profileViewHost);

      await _pumpMe(tester, store, 'user-a');
      expect(
        find.text('Showing your host details. Tap another role to switch.'),
        findsOneWidget,
      );
      expect(find.text('My move'), findsNothing);
      expect(find.text('Families'), findsNothing);
      expect(peekProfileViewRole('user-b'), isNull);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}

const _filledDraft = ProfileCreateDraft(
  nickname: 'Rohan',
  surname: 'Sharma',
  occupation: 'Working professional',
  roles: ['tenant', 'host', 'partner'],
  city: 'Ahmedabad',
  mobileVerified: true,
  emailVerified: true,
  email: 'rohan@homizi.in',
  gender: 'Man',
  birthYear: 1994,
  age: 32,
  about: 'I live and work in Ahmedabad.',
  sampleAvatar: 'assets/avatars/avatar_01.webp',
  moveInLabel: '1 Jun 2026',
  tags: [
    'owner_type:individual',
    'owner_tenant:families',
    'broker_deal:residential_rent',
    'broker_city:Ahmedabad',
  ],
);

const _home = [
  OwnerListing(
    id: 'home-1',
    title: 'Lake view',
    locality: 'Bodakdev',
    city: 'Ahmedabad',
    rentInr: 18000,
    status: 'published',
    chip: 'live',
    views: 4,
    saves: 1,
    interests: 2,
    visitRequests: 1,
  ),
];

class _Session extends SessionController {
  _Session(this.userId);

  final String userId;

  @override
  SessionState build() {
    return SessionState(
      phase: SessionPhase.ready,
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
      userId: userId,
    );
  }
}

Future<void> _pumpMe(
  WidgetTester tester,
  ProfileCreateStore store,
  String userId,
) async {
  final router = GoRouter(
    initialLocation: RoutePaths.profileMe,
    routes: [
      GoRoute(
        path: RoutePaths.profileMe,
        builder: (context, state) => const ProfileMeScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(
            environment: AppEnvironment.dev,
            supabaseUrl: '',
            supabaseAnonKey: '',
            policyVersion: '2026-10-11-draft',
            demoSkipLogin: true,
          ),
        ),
        sessionProvider.overrideWith(() => _Session(userId)),
        profileCreateStoreProvider.overrideWith((ref) => store),
      ],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
