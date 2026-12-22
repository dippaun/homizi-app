import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

const _flex = <String, String>{
  'exact_date': 'Exact Date',
  'within_15_days': 'Within 15 Days',
  'within_30_days': 'Within 30 Days',
  'flexible': 'Flexible',
};

RegistrationField _budget({Object? value}) => RegistrationField(
  key: 'budget_max',
  label: 'Rent up to (₹)',
  input: 'money',
  required: true,
  state: value == null ? 'empty' : 'answered',
  value: value,
  options: const [],
  validation: const {'min': 1000, 'max': 1000000},
);

RegistrationField _moveIn() => const RegistrationField(
  key: 'move_in_date',
  label: 'Move-in date',
  input: 'date',
  required: true,
  state: 'answered',
  value: '2027-03-15',
  options: [],
);

RegistrationField _flexibility({Object? value}) => RegistrationField(
  key: 'move_in_flexibility',
  label: 'How flexible is that date?',
  input: 'select',
  required: true,
  state: value == null ? 'empty' : 'answered',
  value: value,
  options: [
    for (final entry in _flex.entries)
      RegistrationOption(value: entry.key, label: entry.value),
  ],
);

const _lifestyle = RegistrationStep(
  key: 'tenant_lifestyle',
  title: 'How you live',
  fields: [
    RegistrationField(
      key: 'food',
      label: 'Food',
      input: 'select',
      required: true,
      state: 'empty',
      options: [
        RegistrationOption(value: 'veg', label: 'Veg'),
        RegistrationOption(value: 'non_veg', label: 'Non-veg'),
      ],
    ),
  ],
);

RegistrationPlan _plan(Map<String, Object?> saved) {
  final flex = saved['move_in_flexibility'];
  return RegistrationPlan(
    role: 'tenant',
    answered: 2,
    total: 4,
    nextStep: flex == null ? 'tenant_budget' : 'tenant_lifestyle',
    nextKey: flex == null ? 'move_in_flexibility' : 'food',
    steps: [
      RegistrationStep(
        key: 'tenant_budget',
        title: 'Budget and move-in',
        fields: [
          _budget(value: saved['budget_max']),
          _moveIn(),
          _flexibility(value: flex),
        ],
      ),
      _lifestyle,
    ],
  );
}

Future<Map<String, Object?>> _pumpAndPick(
  WidgetTester tester, {
  required bool flatmate,
  required String value,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final saved = <String, Object?>{};
  await tester.pumpWidget(
    MaterialApp(
      theme: HomiziTheme.light(),
      home: PlanStepper(
        flatmate: flatmate,
        load: () async => _plan(saved),
        save: (key, answer, acceptedDefault) async {
          saved[key] = answer;
          return _plan(saved);
        },
        submit: () async => const [],
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('Budget and move-in'), findsWidgets);

  // The rent slider card writes the rent answer.
  await tester.drag(
    find.byKey(const Key('plan-budget-slider')),
    const Offset(40, 0),
  );
  await tester.pumpAndSettle();

  final tile = find.byKey(Key('plan-option-move_in_flexibility-$value'));
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
  // The picked tile shows its check.
  expect(
    find.descendant(of: tile, matching: find.byIcon(Icons.check_circle)),
    findsOneWidget,
  );

  await tester.tap(find.byKey(const Key('plan-continue')));
  await tester.pumpAndSettle();
  return saved;
}

void main() {
  for (final flatmate in [false, true]) {
    final who = flatmate ? 'flatmate' : 'tenant';
    for (final value in _flex.keys) {
      testWidgets('$who: "${_flex[value]}" selects and Continue advances', (
        tester,
      ) async {
        final saved = await _pumpAndPick(
          tester,
          flatmate: flatmate,
          value: value,
        );
        expect(find.text('Pick an answer.'), findsNothing);
        expect(saved['move_in_flexibility'], value);
        expect(saved['budget_max'], isA<int>());
        expect(find.text('How you live'), findsWidgets);
      });
    }
  }
}
