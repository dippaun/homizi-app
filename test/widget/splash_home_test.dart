import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _NeedsRole extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.needsRole,
      contact: 'ananya.iyer@homizi.in',
      policyVersion: '2026-10-11-draft',
    );
  }
}

class _Ready extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'meera.nair@homizi.in',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
    );
  }
}

class _FirstVisit extends SessionController {
  @override
  SessionState build() => const SessionState(phase: SessionPhase.signedOut);
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(
  WidgetTester tester,
  SessionController Function()? session,
) async {
  _phone(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [if (session != null) sessionProvider.overrideWith(session)],
      child: const HomiziApp(),
    ),
  );
  await tester.pump();
}

void _expectHome(WidgetTester tester) {
  expect(find.byKey(const Key('home-screen')), findsOneWidget);
  // Tenants land on the full-screen feed; other roles keep the hub.
  expect(
    find.text('Find a place.').evaluate().length +
        find.byKey(const Key('home-kit')).evaluate().length,
    1,
  );
  expect(find.text('Create Your Profile'), findsNothing);
  expect(find.text('Explore rentals'), findsNothing);
  expect(find.byKey(const Key('home-rentals')), findsNothing);
  expect(find.byKey(const Key('splash-search')), findsNothing);
  expect(find.byKey(const Key('role-onboarding-screen')), findsNothing);
  expect(find.byKey(const Key('welcome-screen')), findsNothing);
  expect(find.byKey(const Key('contact-field')), findsNothing);
  expect(find.text('How will you use HOMIZI?'), findsNothing);
  expect(find.text('Agree and continue'), findsNothing);
}

void _expectWelcome(WidgetTester tester) {
  expect(find.byKey(const Key('splash-search')), findsOneWidget);
  expect(find.byKey(const Key('splash-wordmark')), findsOneWidget);
  expect(find.text('Find a home.'), findsOneWidget);
  expect(find.text('Find your people.'), findsOneWidget);
  expect(find.text('Verified listings'), findsOneWidget);
  expect(find.text('Smart match'), findsOneWidget);
  expect(find.text('Move-in ready'), findsWidgets);
  expect(find.textContaining('Zero brokerage'), findsNothing);
  expect(find.text('Get started'), findsOneWidget);
  expect(find.text('I already have an account'), findsOneWidget);
  expect(find.byKey(const Key('home-screen')), findsNothing);
  expect(find.byKey(const Key('contact-field')), findsNothing);
  expect(
    GoRouter.of(
      tester.element(find.byKey(const Key('splash-search'))),
    ).state.uri.path,
    RoutePaths.splash,
  );
}

Future<void> _expectLogin(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byKey(const Key('splash-search')), findsNothing);
  expect(find.byKey(const Key('contact-field')), findsOneWidget);
  expect(
    GoRouter.of(
      tester.element(find.byKey(const Key('contact-field'))),
    ).state.uri.path,
    RoutePaths.login,
  );
}

void main() {
  testWidgets('a guest stays on the welcome screen until Get started', (
    tester,
  ) async {
    await _pump(tester, null);
    await tester.pump(const Duration(seconds: 3));
    _expectWelcome(tester);

    await tester.tap(find.byKey(const Key('splash-sign-in')));
    await _expectLogin(tester);
  });

  testWidgets('I already have an account opens login', (tester) async {
    await _pump(tester, _FirstVisit.new);
    await tester.pump(const Duration(seconds: 3));
    _expectWelcome(tester);

    await tester.tap(find.byKey(const Key('splash-has-account')));
    await _expectLogin(tester);
  });

  testWidgets('splash opens Home when a role is still unset', (tester) async {
    await _pump(tester, _NeedsRole.new);
    await tester.pump(const Duration(milliseconds: 50));
    _expectHome(tester);
  });

  testWidgets('splash opens Home for a signed-in tenant', (tester) async {
    await _pump(tester, _Ready.new);
    await tester.pump(const Duration(milliseconds: 50));
    _expectHome(tester);
    expect(find.byKey(const Key('home-card-profile')), findsNothing);
    expect(find.byKey(const Key('home-kit')), findsOneWidget);
  });

  testWidgets('a signed-out guest waits on the welcome screen', (tester) async {
    await _pump(tester, _FirstVisit.new);
    await tester.pump(const Duration(seconds: 3));
    _expectWelcome(tester);
  });
}
