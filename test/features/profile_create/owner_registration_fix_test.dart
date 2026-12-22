import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/auth/registration_finish_screen.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/profile_create/role_questions.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

const _ownerKeys = {
  'owner_type',
  'relation_to_property',
  'properties_count',
  'preferred_tenant_types',
  'owner_response_time',
};

void main() {
  group('server roles read back as app roles', () {
    test('owner, PG owner, broker, and tenant map to an app role', () {
      expect(homiziWireForRegistrationRole('owner'), 'host');
      expect(homiziWireForRegistrationRole('pg_owner'), 'host');
      expect(homiziWireForRegistrationRole('broker'), 'broker');
      expect(homiziWireForRegistrationRole('tenant'), 'tenant');
      expect(homiziWireForRegistrationRole('unknown'), isNull);
      expect(homiziWireForRegistrationRole(null), isNull);
    });

    test('an owner with a name is not sent back to the role page', () {
      expect(
        registrationIsComplete(
          displayName: 'Preet Patel',
          roleWire: homiziWireForRegistrationRole('owner'),
        ),
        isTrue,
      );
    });
  });

  group('owner questions the server already holds', () {
    const draft = ProfileCreateDraft(roles: ['host']);

    test('hidden owner answers count, so Continue is not a dead end', () {
      const saved = RegistrationGaps(
        known: _ownerKeys,
        blank: {},
        uploaded: {'ownership_proof'},
      );
      expect(ownerRegistrationReady(draft), isFalse);
      expect(ownerRegistrationReady(draft, saved: saved), isTrue);
    });

    test('one saved answer plus typed answers on this device', () {
      const saved = RegistrationGaps(
        known: _ownerKeys,
        blank: {
          'relation_to_property',
          'properties_count',
          'preferred_tenant_types',
          'owner_response_time',
        },
      );
      final typed = draft.copyWith(
        tags: const [
          'owner_rel:self_owned',
          'owner_count:1',
          'owner_reply:within_24_hours',
          'owner_tenant:families',
          'owner_doc:uid/proof.jpg',
        ],
      );
      expect(ownerRegistrationReady(typed, saved: saved), isTrue);
    });

    test('a blank saved answer still has to be given', () {
      const saved = RegistrationGaps(
        known: _ownerKeys,
        blank: {'owner_response_time'},
        uploaded: {'ownership_proof'},
      );
      expect(ownerRegistrationReady(draft, saved: saved), isFalse);
    });

    test('broker answers on the server count the same way', () {
      const broker = ProfileCreateDraft(roles: ['partner']);
      const saved = RegistrationGaps(
        known: {
          'broker_type',
          'commission_model',
          'years_experience',
          'deals_in',
          'broker_cities',
          'broker_localities',
          'rera_registered',
        },
        blank: {},
      );
      expect(brokerRegistrationReady(broker), isFalse);
      expect(brokerRegistrationReady(broker, saved: saved), isTrue);
    });
  });

  test('verification items are not listed as wizard questions', () {
    expect(
      registrationAnswerableMissing(const [
        'kyc',
        'selfie',
        'consent_kyc',
        'mobile_verified',
        'owner_type',
      ]),
      ['owner_type'],
    );
  });

  test('a lister keeps the lister card on the role page', () {
    expect(finishRoleForStored(const ['tenant', 'host']), 'host');
    expect(finishRoleForStored(const ['tenant', 'partner']), 'partner');
    expect(finishRoleForStored(const ['tenant']), 'tenant');
    expect(finishRoleForStored(const []), isNull);
  });

  testWidgets('picking Owner replaces Tenant, so Owner is the role saved', (
    tester,
  ) async {
    final store = ProfileCreateStore(DemoAccountGateway())
      ..draft = const ProfileCreateDraft(roles: ['tenant']);
    final router = _router(RoutePaths.registerFinish);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _app(router, store, needsFinish: true, session: _NewAccount.new),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('registration-finish-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-role-host')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('registration-role-continue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(store.draft.roles, ['host']);
    expect(find.byKey(const Key('plan-stub')), findsOneWidget);
  });

  testWidgets('a saved role skips the role page and opens the next step', (
    tester,
  ) async {
    final store = ProfileCreateStore(DemoAccountGateway());
    final router = _router(RoutePaths.registerFinish);
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, store, needsFinish: true));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('What brings you to HOMIZI?'), findsNothing);
    expect(find.byKey(const Key('plan-stub')), findsOneWidget);
    expect(store.draft.roles, ['tenant']);
  });

  // The session role (tenant) wins over older device answers, so this is the
  // seeker CTA, "Show my matches". It now opens Explore, the Search tab,
  // rather than the matches route since #267 (5990252).
  testWidgets('registration ends on the confirmation, then opens search', (
    tester,
  ) async {
    final store = ProfileCreateStore(DemoAccountGateway())
      ..draft = const ProfileCreateDraft(
        nickname: 'Preet',
        surname: 'Patel',
        city: 'Ahmedabad',
        roles: ['host'],
      );
    final router = _router('${RoutePaths.registerFinish}?ready=1');
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, store, needsFinish: false));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('registration-success')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('registration-home')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('registration-home')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('explore-stub')), findsOneWidget);
    expect(find.byKey(const Key('home-screen')), findsNothing);
  });

  _priorityQuestionTests();
}

void _priorityQuestionTests() {
  testWidgets('seekers are asked about a match %, Yes opens Priorities', (
    tester,
  ) async {
    final store = ProfileCreateStore(DemoAccountGateway())
      ..draft = const ProfileCreateDraft(
        nickname: 'Ananya',
        city: 'Ahmedabad',
        roles: ['tenant'],
      );
    final router = _router('${RoutePaths.registerFinish}?ready=1');
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, store, needsFinish: false));
    await tester.pump();
    await tester.pump();

    expect(
      find.byKey(const Key('registration-match-question')),
      findsOneWidget,
    );
    expect(find.text('Do you want a match % on every card?'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('registration-priorities-yes')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('registration-priorities-yes')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('priorities-stub')), findsOneWidget);
  });
}

GoRouter _router(String initial) {
  return GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: RoutePaths.registerFinish,
        builder: (context, state) => RegistrationFinishScreen(
          ready: state.uri.queryParameters['ready'] == '1',
        ),
      ),
      GoRoute(
        path: RoutePaths.registerPlan,
        builder: (context, state) =>
            const Scaffold(key: Key('plan-stub'), body: Text('Plan')),
      ),
      GoRoute(
        path: RoutePaths.profileCreate,
        builder: (context, state) =>
            const Scaffold(key: Key('wizard-stub'), body: Text('Wizard')),
      ),
      GoRoute(
        path: RoutePaths.home,
        builder: (context, state) =>
            const Scaffold(key: Key('home-screen'), body: Text('Home')),
      ),
      GoRoute(
        path: RoutePaths.searchMatches,
        builder: (context, state) =>
            const Scaffold(key: Key('search-stub'), body: Text('Search')),
      ),
      GoRoute(
        path: RoutePaths.priorities,
        builder: (context, state) =>
            const Scaffold(key: Key('priorities-stub'), body: Text('Pri')),
      ),
      GoRoute(
        path: RoutePaths.explore,
        builder: (context, state) =>
            const Scaffold(key: Key('explore-stub'), body: Text('Explore')),
      ),
    ],
  );
}

Widget _app(
  GoRouter router,
  ProfileCreateStore store, {
  required bool needsFinish,
  SessionController Function() session = _Unnamed.new,
}) {
  return ProviderScope(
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
      sessionProvider.overrideWith(session),
      profileCreateStoreProvider.overrideWithValue(store),
      registrationGateProvider.overrideWith((ref) async => needsFinish),
    ],
    child: MaterialApp.router(theme: HomiziTheme.light(), routerConfig: router),
  );
}

/// Signed in, but no role has been saved yet.
class _NewAccount extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.needsRole,
      contact: 'preet@example.test',
      policyVersion: '2026-10-11-draft',
      userId: '11111111-1111-4111-8111-111111111111',
    );
  }
}

/// Signed in as a tenant with no public name yet.
class _Unnamed extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'preet@example.test',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
      userId: '11111111-1111-4111-8111-111111111111',
    );
  }
}
