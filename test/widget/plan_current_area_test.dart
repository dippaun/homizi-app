import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';
import 'package:homizi/features/registration/registration_plan.dart';

RegistrationPlan _plan(List<String> areas) {
  return RegistrationPlan(
    role: 'tenant',
    answered: 0,
    total: 1,
    steps: [
      RegistrationStep(
        key: 'tenant_search',
        title: 'What are you looking for?',
        fields: [
          RegistrationField(
            key: 'preferred_localities',
            label: 'Preferred areas',
            input: 'locality_multi',
            required: true,
            state: areas.isEmpty ? 'empty' : 'answered',
            value: areas.isEmpty ? null : areas,
            options: const [],
          ),
        ],
      ),
    ],
  );
}

void main() {
  testWidgets('Use my current location adds the area the phone is in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? askedCity;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: PlanStepper(
            city: 'Ahmedabad',
            locateArea: (city) async {
              askedCity = city;
              return 'Vastrapur';
            },
            load: () async => _plan(const []),
            save: (key, value, accepted) async => _plan(const []),
            submit: () async => const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The city comes from the location, so areas are searched inside it.
    expect(find.text('Choose a city first, then add areas.'), findsNothing);
    final here = find.byKey(const Key('plan-places-here-preferred_localities'));
    expect(here, findsOneWidget);
    await tester.tap(here);
    await tester.pumpAndSettle();
    expect(askedCity, 'Ahmedabad');
    expect(
      find.byKey(const Key('plan-chip-preferred_localities-Vastrapur')),
      findsOneWidget,
    );
  });

  testWidgets('no current-location button without a locator', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: PlanStepper(
            load: () async => _plan(const []),
            save: (key, value, accepted) async => _plan(const []),
            submit: () async => const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('plan-places-here-preferred_localities')),
      findsNothing,
    );
  });
}
