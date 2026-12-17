import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationField _field(
  String key,
  String label, {
  String input = 'select',
  String state = 'answered',
  bool required = false,
  Object? value,
}) => RegistrationField(
  key: key,
  label: label,
  input: input,
  required: required,
  state: state,
  value: value,
  options: const [
    RegistrationOption(value: 'a', label: 'Option A'),
    RegistrationOption(value: 'b', label: 'Option B'),
  ],
);

/// One step that asks two questions, as the live "Budget and move-in" does.
RegistrationPlan _plan() => RegistrationPlan(
  role: 'tenant',
  answered: 3,
  total: 3,
  steps: [
    RegistrationStep(
      key: 'tenant_budget',
      title: 'Budget and move-in',
      complete: true,
      fields: [
        _field('budget_max', 'Max budget', input: 'money', value: 25000),
        _field('move_in_date', 'Move-in date', input: 'date'),
      ],
    ),
    RegistrationStep(
      key: 'tenant_about',
      title: 'You and your household',
      complete: true,
      fields: [_field('household_type', 'Household', value: 'a')],
    ),
  ],
);

Widget _host(PlanStepper stepper) => MaterialApp(
  theme: HomiziTheme.light(),
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: stepper),
  ),
);

void main() {
  Future<void> size(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('a Profile row opens one popup with only that question', (
    tester,
  ) async {
    await size(tester);
    final plan = _plan();
    await tester.pumpWidget(
      _host(
        PlanStepper(
          sheet: true,
          standaloneEdit: true,
          focusLabel: 'Max budget',
          onLeaveEdit: () {},
          load: () async => plan,
          save: (key, value, accepted) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-sheet')), findsOneWidget);
    expect(find.byKey(const Key('plan-field-budget_max')), findsOneWidget);
    // The other question on the same sign-up step is not shown.
    expect(find.byKey(const Key('plan-field-move_in_date')), findsNothing);
    // No sign-up page: no step counter, no progress bar.
    expect(find.byKey(const Key('plan-stepper')), findsNothing);
    expect(find.textContaining('Step '), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Save'), findsOneWidget);
  });

  testWidgets('Close leaves the popup without saving', (tester) async {
    await size(tester);
    final plan = _plan();
    var left = 0;
    var saved = 0;
    await tester.pumpWidget(
      _host(
        PlanStepper(
          sheet: true,
          standaloneEdit: true,
          focusLabel: 'Household',
          onLeaveEdit: () => left++,
          load: () async => plan,
          save: (key, value, accepted) async {
            saved++;
            return plan;
          },
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-sheet-close')));
    await tester.pumpAndSettle();
    expect(left, 1);
    expect(saved, 0);
  });

  testWidgets('Save in the popup saves the change and confirms', (
    tester,
  ) async {
    await size(tester);
    final plan = _plan();
    final keys = <String>[];
    var confirmed = 0;
    await tester.pumpWidget(
      _host(
        PlanStepper(
          sheet: true,
          standaloneEdit: true,
          focusLabel: 'Household',
          onLeaveEdit: () {},
          onConfirmed: (_) => confirmed++,
          load: () async => plan,
          save: (key, value, accepted) async {
            keys.add(key);
            return plan;
          },
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Option B'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(keys, ['household_type']);
    expect(confirmed, 1);
  });
}
