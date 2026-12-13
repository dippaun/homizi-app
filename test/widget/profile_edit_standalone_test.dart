import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationField _field(
  String key,
  String label, {
  String state = 'answered',
  String input = 'select',
  List<RegistrationOption> options = const [],
  Object? value,
}) {
  return RegistrationField(
    key: key,
    label: label,
    input: input,
    required: false,
    state: state,
    value: value,
    options: options,
  );
}

/// A finished tenant plan whose last step is the optional flatmate opt-in,
/// still without a saved answer (the live bug: Role opened this step).
RegistrationPlan _tenantPlan({String flatmateState = 'empty'}) {
  return RegistrationPlan(
    role: 'tenant',
    answered: 5,
    total: 6,
    steps: [
      RegistrationStep(
        key: 'basic',
        title: 'About you',
        complete: true,
        fields: [
          _field('public_name', 'Name on your profile', input: 'text'),
          _field('gender', 'Gender'),
        ],
      ),
      RegistrationStep(
        key: 'tenant_search',
        title: 'What are you looking for?',
        complete: true,
        fields: [
          _field(
            'looking_for',
            'I am looking for',
            input: 'multi_select',
            value: const ['entire_home'],
            options: const [
              RegistrationOption(value: 'entire_home', label: 'A whole home'),
              RegistrationOption(value: 'flatmate', label: 'A flatmate'),
            ],
          ),
        ],
      ),
      RegistrationStep(
        key: 'tenant_lifestyle',
        title: 'How you live',
        complete: true,
        fields: [_field('food', 'Food')],
      ),
      RegistrationStep(
        key: 'tenant_commute',
        title: 'Office commute',
        complete: true,
        fields: [_field('office', 'Office or college area', input: 'text')],
      ),
      RegistrationStep(
        key: 'tenant_flatmate',
        title: 'Flatmate profile',
        complete: flatmateState == 'answered',
        fields: [
          _field(
            'discoverable_as_flatmate',
            'Let other seekers find me as a flatmate',
            input: 'toggle',
            state: flatmateState,
            value: flatmateState == 'answered' ? false : null,
          ),
        ],
      ),
    ],
  );
}

Widget _app(PlanStepper stepper) =>
    MaterialApp(theme: HomiziTheme.light(), home: stepper);

void main() {
  Future<void> size(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Profile > Role opens the looking-for question, not step 9', (
    tester,
  ) async {
    await size(tester);
    final plan = _tenantPlan();
    await tester.pumpWidget(
      _app(
        PlanStepper(
          focusLabel: 'Role',
          standaloneEdit: true,
          onLeaveEdit: () {},
          load: () async => plan,
          save: (key, value, accepted) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-field-looking_for')), findsOneWidget);
    expect(find.text('Flatmate profile'), findsNothing);
  });

  testWidgets('Back in a Profile edit returns straight to Profile', (
    tester,
  ) async {
    await size(tester);
    final plan = _tenantPlan(flatmateState: 'answered');
    var left = 0;
    await tester.pumpWidget(
      _app(
        PlanStepper(
          focusLabel: 'Food',
          standaloneEdit: true,
          onLeaveEdit: () => left++,
          load: () async => plan,
          save: (key, value, accepted) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-field-food')), findsOneWidget);
    await tester.tap(find.byKey(const Key('plan-back')));
    await tester.pumpAndSettle();
    expect(left, 1);
    // Still on the edited question: no earlier wizard step was shown.
    expect(find.byKey(const Key('plan-field-food')), findsOneWidget);
  });

  testWidgets('Save in a Profile edit returns to Profile', (tester) async {
    await size(tester);
    final plan = _tenantPlan(flatmateState: 'answered');
    var left = 0;
    var submitted = 0;
    await tester.pumpWidget(
      _app(
        PlanStepper(
          focusLabel: 'Find me as a flatmate',
          standaloneEdit: true,
          onLeaveEdit: () => left++,
          load: () async => plan,
          save: (key, value, accepted) async => plan,
          submit: () async {
            submitted++;
            return const [];
          },
          onConfirmed: (_) => left++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('plan-field-discoverable_as_flatmate')),
      findsOneWidget,
    );
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(submitted, 1);
    expect(left, 1);
    expect(find.text('Office commute'), findsNothing);
  });

  testWidgets('a Profile row with no plan question goes straight back', (
    tester,
  ) async {
    await size(tester);
    final plan = _tenantPlan();
    var left = 0;
    await tester.pumpWidget(
      _app(
        PlanStepper(
          focusLabel: 'Email',
          standaloneEdit: true,
          onLeaveEdit: () => left++,
          load: () async => plan,
          save: (key, value, accepted) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(left, 1);
  });

  testWidgets('after switching role only unsaved questions are asked', (
    tester,
  ) async {
    await size(tester);
    final plan = _tenantPlan();
    var left = 0;
    await tester.pumpWidget(
      _app(
        PlanStepper(
          standaloneEdit: true,
          onLeaveEdit: () => left++,
          load: () async => plan,
          save: (key, value, accepted) async => plan,
          submit: () async => const [],
          onConfirmed: (_) => left++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Flatmate profile'), findsWidgets);
    await tester.tap(find.byKey(const Key('plan-back')));
    await tester.pumpAndSettle();
    expect(left, 1);
  });
}
