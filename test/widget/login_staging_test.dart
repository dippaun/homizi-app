import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/auth/login_screen.dart';

void main() {
  testWidgets(
    'staging login asks for email and hides the development code',
    (tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              AppConfig.parse(
                rawEnvironment: 'staging',
                supabaseUrl: 'https://loraalfiuklespaldotd.supabase.co',
                supabaseAnonKey: 'sb_publishable_example',
                policyVersion: '2026-10-11-draft',
                stagingPasswordAuth: true,
              ),
            ),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );

      expect(find.textContaining('000000'), findsNothing);
      expect(
        find.text('Sign in or create your account in seconds.'),
        findsOneWidget,
      );
      expect(find.text('New to HOMIZI? Create account'), findsOneWidget);
      expect(find.byKey(const Key('contact-field')), findsOneWidget);
      expect(find.byKey(const Key('otp-field')), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Use mobile number instead'), findsNothing);
      expect(find.byKey(const Key('password-sign-in')), findsNothing);

      await tester.tap(find.byKey(const Key('staging-tools-link')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('password-sign-in')), findsOneWidget);
      expect(find.byKey(const Key('use-demo-mode')), findsNothing);
      expect(find.text('Enter the 6-digit code from the email.'), findsNothing);
      expect(find.textContaining('Optional'), findsNothing);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'the resend control counts down and stays disabled',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              AppConfig.parse(
                rawEnvironment: 'dev',
                supabaseUrl: '',
                supabaseAnonKey: '',
                policyVersion: '2026-10-11-draft',
              ),
            ),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );

      await tester.tap(find.byKey(const Key('auth-open-login')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('contact-field')),
        'ada@example.test',
      );
      await tester.tap(find.byKey(const Key('send-code')));
      await tester.pump();
      expect(find.text('Resend in 01:00'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('send-code')),
      );
      expect(button.onPressed, isNull);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Resend in 59s'), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}
