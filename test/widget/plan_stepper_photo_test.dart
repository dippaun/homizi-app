import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationPlan _photoPlan({
  String state = 'empty',
  Object? value,
  String? nextKey = 'avatar',
}) {
  return RegistrationPlan(
    role: 'tenant',
    answered: 1,
    total: 2,
    nextStep: nextKey == null ? null : 'basic',
    nextKey: nextKey,
    steps: [
      RegistrationStep(
        key: 'basic',
        title: 'About you',
        fields: [
          RegistrationField(
            key: 'avatar',
            label: 'Profile photo',
            help: 'A clear face photo builds trust',
            input: 'photo',
            required: false,
            state: state,
            value: value,
            options: const [],
          ),
        ],
      ),
    ],
  );
}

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

void main() {
  testWidgets('sign-up photo step offers a picker, not "add later"', (
    tester,
  ) async {
    final plan = _photoPlan();
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async => const [],
      ),
    );

    expect(find.byKey(const Key('plan-photo-avatar')), findsOneWidget);
    expect(find.byKey(const Key('plan-photo-choose-avatar')), findsOneWidget);
    expect(find.text('Add a photo later'), findsNothing);
  });

  testWidgets('no photo: Continue moves on, as the server allows', (
    tester,
  ) async {
    final plan = _photoPlan(nextKey: null);
    var submits = 0;
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async {
          submits++;
          return const [];
        },
      ),
    );

    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-error-avatar')), findsNothing);
    expect(submits, 1);
  });

  testWidgets('Skip for now leaves the photo step without a photo', (
    tester,
  ) async {
    final plan = _photoPlan(nextKey: null);
    var saves = 0;
    var submits = 0;
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async {
          saves++;
          return plan;
        },
        submit: () async {
          submits++;
          return const [];
        },
      ),
    );

    final skip = find.byKey(const Key('plan-photo-skip-avatar'));
    expect(skip, findsOneWidget);
    expect(find.text('Skip for now'), findsOneWidget);
    await tester.tap(skip);
    await tester.pumpAndSettle();
    expect(saves, 0);
    expect(submits, 1);
    expect(find.byKey(const Key('plan-error-avatar')), findsNothing);
  });

  testWidgets('a saved photo reads as Change photo', (tester) async {
    final plan = _photoPlan(
      state: 'answered',
      value:
          'https://example.supabase.co/storage/v1/object/public/avatars/u/avatar.png',
    );
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async => const [],
      ),
    );

    expect(find.text('Change photo'), findsOneWidget);
    expect(find.byKey(const Key('plan-photo-skip-avatar')), findsNothing);
  });
}
