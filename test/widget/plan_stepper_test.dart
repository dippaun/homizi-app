import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationPlan _plan({
  String? nextStep,
  String? nextKey,
  required List<RegistrationStep> steps,
}) {
  return RegistrationPlan(
    role: 'tenant',
    steps: steps,
    answered: 1,
    total: 3,
    nextStep: nextStep,
    nextKey: nextKey,
  );
}

RegistrationField _gender({String state = 'prefilled'}) {
  return RegistrationField(
    key: 'mate_gender',
    label: 'Flatmate gender',
    input: 'select',
    required: false,
    state: state,
    defaultValue: state == 'prefilled' ? 'women' : null,
    defaultSource: state == 'prefilled' ? 'Your profile: Woman' : null,
    value: state == 'answered' ? 'women' : null,
    options: const [
      RegistrationOption(value: 'women', label: 'Women only'),
      RegistrationOption(value: 'men', label: 'Men only'),
      RegistrationOption(value: 'any', label: 'Anyone'),
    ],
  );
}

Widget _app(PlanStepper stepper) {
  return MaterialApp(theme: HomiziTheme.light(), home: stepper);
}

void main() {
  testWidgets('a server suggestion is not selected or saved', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? savedValue;
    bool? accepted;
    final plan = _plan(
      nextStep: 'tenant_flatmate_wants',
      nextKey: 'mate_gender',
      steps: [
        RegistrationStep(
          key: 'tenant_flatmate_wants',
          title: 'Your ideal flatmate',
          fields: [_gender()],
        ),
      ],
    );
    await tester.pumpWidget(
      _app(
        PlanStepper(
          load: () async => plan,
          save: (key, value, acceptedDefault) async {
            savedValue = value?.toString();
            accepted = acceptedDefault;
            return _plan(
              steps: [
                RegistrationStep(
                  key: 'tenant_flatmate_wants',
                  title: 'Your ideal flatmate',
                  complete: true,
                  fields: [_gender(state: 'answered')],
                ),
              ],
            );
          },
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Women only'), findsOneWidget);
    expect(find.text('From your profile · Woman'), findsNothing);
    expect(find.byKey(const Key('plan-prefill-mate_gender')), findsNothing);
    expect(find.text('Anyone'), findsOneWidget);

    await tester.tap(find.byKey(const Key('plan-continue')));
    await tester.pumpAndSettle();
    expect(savedValue, isNull);
    expect(accepted, isNull);
  });

  testWidgets('resume opens the step named by the plan', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final plan = _plan(
      nextStep: 'tenant_budget',
      nextKey: 'budget_max',
      steps: [
        const RegistrationStep(
          key: 'basic',
          title: 'About you',
          complete: true,
          fields: [
            RegistrationField(
              key: 'first_name',
              label: 'First name',
              input: 'text',
              required: true,
              state: 'answered',
              value: 'Ananya',
              options: [],
            ),
          ],
        ),
        const RegistrationStep(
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
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      _app(
        PlanStepper(
          load: () async => plan,
          save: (key, value, acceptedDefault) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Budget and move-in'), findsWidgets);
    expect(find.text('About you'), findsNothing);
    expect(find.byKey(const Key('plan-field-budget_max')), findsOneWidget);
    expect(find.byKey(const Key('plan-back')), findsOneWidget);
  });

  testWidgets(
    'a server error is shown under the field',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final plan = _plan(
        nextStep: 'tenant_flatmate_wants',
        nextKey: 'mate_age_min',
        steps: [
          const RegistrationStep(
            key: 'tenant_flatmate_wants',
            title: 'Your ideal flatmate',
            fields: [
              RegistrationField(
                key: 'mate_age_min',
                label: 'Youngest age',
                input: 'number',
                required: true,
                state: 'empty',
                options: [],
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        _app(
          PlanStepper(
            load: () async => plan,
            save: (key, value, acceptedDefault) async {
              throw const RegistrationSaveException(
                '"Youngest age" must be between 18 and 80',
              );
            },
            submit: () async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plan-continue')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('plan-error-mate_age_min')), findsOneWidget);
      expect(
        find.text('"Youngest age" must be between 18 and 80'),
        findsOneWidget,
      );
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'a new role key loads that role\'s plan, not the previous one',
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tenant = _plan(
        nextStep: 'about',
        nextKey: 'first_name',
        steps: const [
          RegistrationStep(key: 'mobile', title: 'Your mobile', fields: []),
          RegistrationStep(
            key: 'terms',
            title: 'Terms and privacy',
            fields: [],
          ),
          RegistrationStep(
            key: 'about',
            title: 'About you',
            fields: [
              RegistrationField(
                key: 'first_name',
                label: 'First name',
                input: 'text',
                required: true,
                options: [],
                state: 'empty',
              ),
            ],
          ),
        ],
      );
      const owner = RegistrationPlan(
        role: 'owner',
        steps: [
          RegistrationStep(
            key: 'mobile',
            title: 'Your mobile',
            fields: [
              RegistrationField(
                key: 'mobile',
                label: 'Mobile number',
                input: 'phone',
                required: true,
                options: [],
                state: 'empty',
              ),
            ],
          ),
          RegistrationStep(
            key: 'terms',
            title: 'Terms and privacy',
            fields: [],
          ),
          RegistrationStep(key: 'about', title: 'About you', fields: []),
          RegistrationStep(
            key: 'property',
            title: 'You and your property',
            fields: [],
          ),
          RegistrationStep(
            key: 'tenants',
            title: 'Who you want to rent to',
            fields: [],
          ),
          RegistrationStep(
            key: 'verify',
            title: 'Verify your identity',
            fields: [],
          ),
        ],
        answered: 0,
        total: 6,
        nextStep: 'mobile',
        nextKey: 'mobile',
      );

      await tester.pumpWidget(
        _app(
          PlanStepper(
            key: const ValueKey('registration-plan-tenant'),
            load: () async => tenant,
            save: (key, value, acceptedDefault) async => tenant,
            submit: () async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('About you'), findsWidgets);
      expect(find.text('Step 3 of 3'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          PlanStepper(
            key: const ValueKey('registration-plan-owner'),
            load: () async => owner,
            save: (key, value, acceptedDefault) async => owner,
            submit: () async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your mobile'), findsWidgets);
      expect(find.text('Step 1 of 6'), findsOneWidget);
      expect(find.text('Step 3 of 3'), findsNothing);
    },
  );
  for (final value in <Object?>[true, 'true']) {
    testWidgets('flatmate toggle shows Yes for saved $value', (tester) async {
      final plan = _flatmatePlan(value: value);
      await tester.pumpWidget(
        _app(
          PlanStepper(
            load: () async => plan,
            save: (key, value, acceptedDefault) async => plan,
            submit: () async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_chipSelected(tester, 'yes'), isTrue);
      expect(_chipSelected(tester, 'no'), isFalse);
    });
  }

  testWidgets('flatmate toggle shows No for saved false', (tester) async {
    final plan = _flatmatePlan(value: false);
    await tester.pumpWidget(
      _app(
        PlanStepper(
          load: () async => plan,
          save: (key, value, acceptedDefault) async => plan,
          submit: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_chipSelected(tester, 'yes'), isFalse);
    expect(_chipSelected(tester, 'no'), isTrue);
  });

  testWidgets('the areas question searches inside the located city', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final plan = _plan(
      nextStep: 'tenant_search',
      nextKey: 'preferred_localities',
      steps: [
        RegistrationStep(
          key: 'tenant_search',
          title: 'What are you looking for?',
          fields: const [
            RegistrationField(
              key: 'preferred_localities',
              label: 'Preferred areas',
              input: 'locality_multi',
              options: [],
              required: true,
              state: 'empty',
            ),
          ],
        ),
      ],
    );
    Future<void> show({String? city}) async {
      await tester.pumpWidget(
        ProviderScope(
          child: _app(
            PlanStepper(
              areaCity: city,
              load: () async => plan,
              save: (key, value, acceptedDefault) async => plan,
              submit: () async => const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show();
    expect(find.text('Choose a city first, then add areas.'), findsOneWidget);

    await show(city: 'Ahmedabad');
    expect(find.text('Choose a city first, then add areas.'), findsNothing);
    expect(find.text('Search inside Ahmedabad'), findsWidgets);
  });
}

RegistrationPlan _flatmatePlan({Object? value, String state = 'answered'}) {
  return _plan(
    steps: [
      RegistrationStep(
        key: 'tenant_flatmate',
        title: 'Flatmate profile',
        complete: true,
        fields: [
          RegistrationField(
            key: 'discoverable_as_flatmate',
            label: 'Let other seekers find me as a flatmate',
            input: 'toggle',
            options: const [],
            required: false,
            state: state,
            value: value,
          ),
        ],
      ),
    ],
  );
}

bool? _chipSelected(WidgetTester tester, String option) {
  final chip = tester.widget<ChoiceChip>(
    find.byKey(Key('plan-toggle-discoverable_as_flatmate-$option')),
  );
  return chip.selected;
}
