import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationPlan _plan(List<RegistrationStep> steps, {String? nextKey}) {
  return RegistrationPlan(
    role: 'tenant',
    steps: steps,
    answered: 1,
    total: 3,
    nextStep: steps.first.key,
    nextKey: nextKey,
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

const _budgetStep = RegistrationStep(
  key: 'tenant_budget',
  title: 'Budget and move-in',
  fields: [
    RegistrationField(
      key: 'budget_max',
      label: 'Maximum monthly rent (₹)',
      input: 'money',
      required: true,
      state: 'empty',
      options: [],
    ),
    RegistrationField(
      key: 'budget_min',
      label: 'Minimum monthly rent (₹)',
      input: 'money',
      required: false,
      state: 'empty',
      options: [],
    ),
  ],
);

const _photoStep = RegistrationStep(
  key: 'basic',
  title: 'About you',
  fields: [
    RegistrationField(
      key: 'public_name',
      label: 'Name on your profile',
      input: 'text',
      required: true,
      state: 'answered',
      value: 'Aarav',
      options: [],
    ),
    RegistrationField(
      key: 'languages',
      label: 'Languages you speak',
      input: 'multi_select',
      required: false,
      state: 'answered',
      value: ['english', 'gujarati'],
      options: [
        RegistrationOption(value: 'english', label: 'English'),
        RegistrationOption(value: 'hindi', label: 'Hindi'),
        RegistrationOption(value: 'gujarati', label: 'Gujarati'),
      ],
    ),
    RegistrationField(
      key: 'avatar',
      label: 'Profile photo',
      input: 'photo',
      required: false,
      state: 'empty',
      options: [],
    ),
  ],
);

void main() {
  testWidgets('rent is one slider card that saves both amounts', (
    tester,
  ) async {
    final plan = _plan(const [_budgetStep], nextKey: 'budget_max');
    final saved = <String, Object?>{};
    await _pump(
      tester,
      PlanStepper(
        flatmate: true,
        load: () async => plan,
        save: (key, value, acceptedDefault) async {
          saved[key] = value;
          return plan;
        },
        submit: () async => const [],
      ),
    );

    expect(find.byKey(const Key('plan-budget-card')), findsOneWidget);
    expect(find.text('Your share of the rent'), findsOneWidget);
    expect(find.text('a month'), findsOneWidget);
    expect(find.byKey(const Key('plan-input-budget_max')), findsNothing);
    expect(find.byKey(const Key('plan-input-budget_min')), findsNothing);

    await tester.drag(
      find.byKey(const Key('plan-budget-range')),
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('₹'), findsWidgets);

    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(saved.keys, containsAll(<String>['budget_min', 'budget_max']));
    expect(saved['budget_max'], isA<int>());
    expect(
      (saved['budget_max']! as int) >= (saved['budget_min']! as int),
      isTrue,
    );
  });

  testWidgets('flatmate photo step shows the live card and prompts', (
    tester,
  ) async {
    final plan = _plan(const [_photoStep], nextKey: 'avatar');
    await _pump(
      tester,
      PlanStepper(
        flatmate: true,
        areaCity: 'Pune',
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async => const [],
      ),
    );

    expect(find.byKey(const Key('plan-photo-choose-avatar')), findsOneWidget);
    expect(find.text('Main photo'), findsOneWidget);
    expect(find.text('Aarav'), findsWidgets);
    expect(find.textContaining('Pune'), findsWidgets);
    expect(find.byKey(const Key('plan-extra-photo-0')), findsOneWidget);
    expect(find.byKey(const Key('plan-extra-photo-1')), findsOneWidget);

    final prompt = find.byKey(const Key('plan-prompt-sunday_at_home'));
    await tester.scrollUntilVisible(
      prompt,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('plan-scroll-0')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(prompt);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-prompt-answer')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('plan-prompt-input')),
      'Chai and a long walk',
    );
    await tester.pumpAndSettle();
    expect(find.text('20 / 150'), findsOneWidget);
  });

  testWidgets('other roles keep the plain photo step', (tester) async {
    final plan = _plan(const [_photoStep], nextKey: 'avatar');
    await _pump(
      tester,
      PlanStepper(
        load: () async => plan,
        save: (key, value, acceptedDefault) async => plan,
        submit: () async => const [],
      ),
    );

    expect(find.byKey(const Key('plan-photo-choose-avatar')), findsOneWidget);
    expect(find.byKey(const Key('plan-prompt-card')), findsNothing);
    expect(find.text('About you'), findsWidgets);
  });
}
