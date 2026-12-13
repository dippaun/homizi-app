import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/plan_stepper.dart';

void main() {
  testWidgets('Profile > City opens the location page; Back returns', (
    tester,
  ) async {
    var left = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: HomiziTheme.light(),
        home: ProfileCityEdit(
          readCity: () async =>
              const CityFromLocation(CityFromLocationStatus.found, 'Pune'),
          saveCity: (_) async {},
          onLeave: () => left++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('location-allow')), findsOneWidget);
    await tester.tap(find.byKey(const Key('location-back')));
    await tester.pumpAndSettle();
    expect(left, 1);
  });

  testWidgets('Profile > City saves the located city and returns once', (
    tester,
  ) async {
    var left = 0;
    final saved = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: HomiziTheme.light(),
        home: ProfileCityEdit(
          readCity: () async =>
              const CityFromLocation(CityFromLocationStatus.found, 'Pune'),
          saveCity: (city) async => saved.add(city),
          onLeave: () => left++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(saved, ['Pune']);
    expect(left, 1);
  });
}
