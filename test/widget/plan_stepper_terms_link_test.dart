import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationField _consent(String key, String label) => RegistrationField(
  key: key,
  label: label,
  input: 'consent',
  required: true,
  state: 'empty',
  options: const [],
);

void main() {
  testWidgets('terms and privacy consents link to the text they accept', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final plan = RegistrationPlan(
      role: 'owner',
      answered: 0,
      total: 3,
      nextStep: 'terms',
      nextKey: 'terms',
      steps: [
        RegistrationStep(
          key: 'terms',
          title: 'Terms and privacy',
          fields: [
            _consent('consent_terms', 'I agree to the Terms'),
            _consent('consent_privacy', 'I accept the Privacy Policy'),
            _consent('contact_sharing', 'Share my number only after a match'),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: HomiziTheme.light(),
        home: PlanStepper(
          load: () async => plan,
          save: (key, value, acceptedDefault) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plan-read-consent_terms')), findsOneWidget);
    expect(find.byKey(const Key('plan-read-consent_privacy')), findsOneWidget);
    expect(find.byKey(const Key('plan-read-contact_sharing')), findsNothing);
    expect(find.text('Read the Terms'), findsOneWidget);
  });
}
