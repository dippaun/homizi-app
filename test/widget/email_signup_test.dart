import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/auth/auth_provider_settings.dart';
import 'package:homizi/features/auth/login_screen.dart';
import 'package:homizi/features/bootstrap/splash_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

/// A brand-new person signs up with a 6-digit email code.
///
/// The hosted gateway is faked here; the real Supabase Auth round trip was
/// run against a local Auth server for the PR. These tests pin the screens
/// and the calls the app makes on the way.
void main() {
  testWidgets('Get started opens Create account, not Sign in', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const Key('splash-sign-in')));
    await _settleRoute(tester);

    expect(find.byKey(const Key('contact-field')), findsOneWidget);
    expect(find.text('Create account'), findsWidgets);
    expect(find.text('Already on HOMIZI? Sign in'), findsOneWidget);
    expect(find.byKey(const Key('auth-open-signup')), findsNothing);
    final uri = GoRouter.of(
      tester.element(find.byKey(const Key('contact-field'))),
    ).state.uri;
    expect(uri.path, RoutePaths.login);
    expect(uri.queryParameters['panel'], 'signup');
    expect(find.byTooltip('Back'), findsOneWidget);
  });

  testWidgets('I already have an account still opens Sign in', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const Key('splash-has-account')));
    await _settleRoute(tester);

    expect(find.byKey(const Key('contact-field')), findsOneWidget);
    expect(find.byKey(const Key('auth-open-signup')), findsOneWidget);
    expect(find.text('Already on HOMIZI? Sign in'), findsNothing);
  });

  test('the Get started path is login on the signup panel', () {
    expect(signupEntryPath, '${RoutePaths.login}?panel=signup');
  });

  testWidgets('the email code screen talks about the email, not a number', (
    tester,
  ) async {
    await _frame(
      tester,
      _container(),
      const LoginScreen(
        previewCooldown: 42,
        previewContact: 'priya.shah@homizi.in',
        previewCode: '482913',
      ),
    );

    expect(find.text('Enter the email code'), findsOneWidget);
    expect(find.text('Change email'), findsOneWidget);
    expect(find.text('Change number'), findsNothing);
    expect(
      find.text('We never show your email to other people.'),
      findsOneWidget,
    );
    expect(
      find.text('We never show your number to other people.'),
      findsNothing,
    );
  });

  testWidgets('a new email gets a code, the code opens the role step', (
    tester,
  ) async {
    final gateway = _HostedEmailGateway();
    final container = _container(config: _stagingConfig, gateway: gateway);
    await _frame(tester, container, const LoginScreen());

    await tester.tap(find.byKey(const Key('auth-open-signup')));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('contact-field')),
      'rohan.desai@homizi.in',
    );
    await tester.ensureVisible(find.byKey(const Key('send-code')));
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(gateway.requested, ['rohan.desai@homizi.in']);
    expect(find.text('Enter the email code'), findsOneWidget);
    expect(find.text('Change email'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otp-field')), '123');
    await tester.ensureVisible(find.byKey(const Key('verify-code')));
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pump();
    expect(
      gateway.verified,
      isEmpty,
      reason: 'a short code never reaches Auth',
    );

    await tester.enterText(find.byKey(const Key('otp-field')), '482913');
    await tester.ensureVisible(find.byKey(const Key('verify-code')));
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(gateway.verified, ['rohan.desai@homizi.in:482913']);
    final session = container.read(sessionProvider);
    expect(session.userId, 'new-user-1');
    expect(session.phase, SessionPhase.needsRole);
    expect(session.contact, 'rohan.desai@homizi.in');
    expect(find.byKey(const Key('signup-confirmed')), findsOneWidget);
  });

  testWidgets('a refused mailer says no code was sent', (tester) async {
    final gateway = _HostedEmailGateway(refuse: true);
    final container = _container(config: _stagingConfig, gateway: gateway);
    await _frame(tester, container, const LoginScreen());

    await tester.tap(find.byKey(const Key('auth-open-signup')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('contact-field')),
      'kavya.iyer@homizi.in',
    );
    await tester.ensureVisible(find.byKey(const Key('send-code')));
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Enter the email code'), findsNothing);
    expect(find.textContaining('No code was sent'), findsWidgets);
  });
}

const _stagingConfig = AppConfig(
  environment: AppEnvironment.staging,
  supabaseUrl: 'https://staging.homizi.test',
  supabaseAnonKey: 'public-test-key',
  policyVersion: '2026-10-11-draft',
);

const _devConfig = AppConfig(
  environment: AppEnvironment.dev,
  supabaseUrl: '',
  supabaseAnonKey: '',
  policyVersion: '2026-10-11-draft',
);

/// Stands in for [SupabaseAccountGateway]: records the email code calls.
class _HostedEmailGateway extends DemoAccountGateway {
  _HostedEmailGateway({this.refuse = false});

  final bool refuse;
  final requested = <String>[];
  final verified = <String>[];

  @override
  Future<void> requestEmailOtp({required String email}) async {
    if (refuse) {
      throw const AccountFailure(
        'We could not email a code to this address yet. No code was sent. Please try again later.',
      );
    }
    requested.add(email);
  }

  @override
  Future<AccountSnapshot> verifyEmailOtp({
    required String email,
    required String code,
    required String policyVersion,
  }) async {
    verified.add('$email:$code');
    return AccountSnapshot(
      userId: 'new-user-1',
      contact: email,
      policyVersion: policyVersion,
      emailVerified: true,
    );
  }
}

class _FixedProviders extends AuthProviderSettingsController {
  @override
  AuthProviderSettings build() =>
      const AuthProviderSettings(google: false, phone: false);
}

class _FirstVisit extends SessionController {
  @override
  SessionState build() => const SessionState(phase: SessionPhase.signedOut);
}

ProviderContainer _container({
  AppConfig config = _devConfig,
  AccountGateway? gateway,
}) {
  return ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(config),
      accountGatewayProvider.overrideWithValue(gateway ?? DemoAccountGateway()),
      authProviderSettingsProvider.overrideWith(_FixedProviders.new),
    ],
  );
}

Future<void> _frame(
  WidgetTester tester,
  ProviderContainer container,
  Widget home,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  addTearDown(container.dispose);
  final session = container.read(sessionProvider.notifier);
  await session.finishBoot();
  await session.acceptConsent();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: HomiziTheme.light(), home: home),
    ),
  );
  await tester.pump();
}

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWith(_FirstVisit.new)],
      child: const HomiziApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 3));
  expect(find.byKey(const Key('splash-search')), findsOneWidget);
}

Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}
