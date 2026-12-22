import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationField _field(
  String key,
  String input, {
  String state = 'empty',
  Object? value,
  bool required = true,
}) => RegistrationField(
  key: key,
  label: key,
  input: input,
  required: required,
  state: state,
  value: value,
  options: const [],
);

/// A new sign-up right after sign-in: the mobile step is done, and sign-in
/// stored Terms and Privacy (the session needs them), but not the contact
/// consent.
RegistrationPlan _plan({
  bool termsSaved = true,
  String contactState = 'empty',
  String nextStep = 'consent',
  String nextKey = 'consent_contact',
}) => RegistrationPlan(
  role: 'tenant',
  answered: 3,
  total: 6,
  nextStep: nextStep,
  nextKey: nextKey,
  steps: [
    RegistrationStep(
      key: 'account',
      title: 'Your mobile',
      complete: true,
      fields: [
        _field('mobile', 'phone', state: 'answered', value: '+919999999999'),
      ],
    ),
    RegistrationStep(
      key: 'consent',
      title: 'Terms and privacy',
      fields: [
        _field(
          'consent_terms',
          'consent',
          state: termsSaved ? 'answered' : 'empty',
          value: termsSaved ? true : null,
        ),
        _field(
          'consent_privacy',
          'consent',
          state: termsSaved ? 'answered' : 'empty',
          value: termsSaved ? true : null,
        ),
        _field(
          'consent_contact',
          'consent',
          state: contactState,
          value: contactState == 'answered' ? true : null,
        ),
      ],
    ),
    RegistrationStep(
      key: 'basic',
      title: 'About you',
      fields: [_field('first_name', 'text')],
    ),
  ],
);

Future<void> _pump(WidgetTester tester, PlanStepper stepper) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(theme: HomiziTheme.light(), home: stepper),
  );
  await tester.pumpAndSettle();
}

bool _selected(WidgetTester tester, String key) =>
    tester.widget<ChoiceChip>(find.byKey(Key(key))).selected;

void main() {
  test('only a finished mobile step counts as done by sign-in', () {
    expect(_plan().signInStepsDone, 1);
    final noMobile = RegistrationPlan(
      role: 'tenant',
      answered: 0,
      total: 1,
      steps: [
        RegistrationStep(
          key: 'account',
          title: 'Your mobile',
          fields: [_field('mobile', 'phone')],
        ),
      ],
    );
    expect(noMobile.signInStepsDone, 0);
  });

  testWidgets('a new sign-up opens on Step 1, not Step 2', (tester) async {
    final plan = _plan();
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async => const [],
      ),
    );

    expect(find.text('Terms and privacy'), findsWidgets);
    expect(find.text('STEP 1 OF 2'), findsWidgets);
    expect(find.text('STEP 2 OF 3'), findsNothing);
  });

  testWidgets('Terms and Privacy are not preselected Yes from sign-in', (
    tester,
  ) async {
    final saved = <String, Object?>{};
    final plan = _plan();
    final after = _plan(
      contactState: 'answered',
      nextStep: 'basic',
      nextKey: 'first_name',
    );
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async {
          saved[key] = value;
          return key == 'consent_contact' ? after : plan;
        },
        submit: () async => const [],
      ),
    );

    expect(_selected(tester, 'plan-toggle-consent_terms-yes'), isFalse);
    expect(_selected(tester, 'plan-toggle-consent_privacy-yes'), isFalse);

    // Continue without tapping asks for an answer and saves nothing.
    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-error-consent_terms')), findsOneWidget);
    expect(saved, isEmpty);

    for (final key in const [
      'consent_terms',
      'consent_privacy',
      'consent_contact',
    ]) {
      await tester.tap(find.byKey(Key('plan-toggle-$key-yes')));
      await tester.pumpAndSettle();
    }
    expect(_selected(tester, 'plan-toggle-consent_terms-yes'), isTrue);
    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(saved, {
      'consent_terms': true,
      'consent_privacy': true,
      'consent_contact': true,
    });
    expect(find.text('STEP 2 OF 2'), findsWidgets);
  });

  testWidgets(
    'Back from the first shown step does not reopen the mobile step',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final plan = _plan();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const Scaffold(body: Text('role picker')),
            routes: [
              GoRoute(
                path: 'plan',
                builder: (context, state) => PlanStepper(
                  load: () async => plan,
                  save: (key, value, acceptedDefault) async => plan,
                  submit: () async => const [],
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: HomiziTheme.light(), routerConfig: router),
      );
      unawaited(router.push('/plan'));
      await tester.pumpAndSettle();
      expect(find.text('STEP 1 OF 2'), findsWidgets);

      await tester.tap(find.byKey(const Key('plan-back')));
      await tester.pumpAndSettle();
      expect(find.text('Your mobile'), findsNothing);
      expect(find.text('role picker'), findsOneWidget);
    },
  );

  testWidgets('a profile edit still shows the saved Terms answer', (
    tester,
  ) async {
    final plan = _plan(contactState: 'answered');
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async => const [],
        standaloneEdit: true,
        focusLabel: 'consent_terms',
        onLeaveEdit: () {},
      ),
    );
    expect(_selected(tester, 'plan-toggle-consent_terms-yes'), isTrue);
  });
}
