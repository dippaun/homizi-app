import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/registration/location_gate.dart';

Widget _app(Widget child) => ProviderScope(
  child: MaterialApp(theme: HomiziTheme.light(), home: child),
);

SignupLocationGate _gate({
  required List<CityFromLocation> reads,
  required List<String> saved,
  VoidCallback? onBack,
  String? savedCity,
  bool locationSupported = true,
  Future<void> Function(String city)? saveCity,
}) {
  var next = 0;
  return SignupLocationGate(
    savedCity: savedCity,
    locationSupported: locationSupported,
    readCity: () async {
      final at = next < reads.length ? next : reads.length - 1;
      next++;
      return reads[at];
    },
    saveCity:
        saveCity ??
        (city) async {
          saved.add(city);
        },
    onBack: onBack ?? () {},
    builder: (context, city) =>
        Scaffold(body: Text('questions for $city', key: const Key('after'))),
  );
}

void main() {
  testWidgets('asks for the location first and offers no way to skip', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_gate(reads: const [], saved: [])));
    expect(find.byKey(const Key('location-title')), findsOneWidget);
    expect(find.byKey(const Key('location-allow')), findsOneWidget);
    expect(find.text('Use my location'), findsOneWidget);
    expect(find.textContaining('Skip'), findsNothing);
    expect(find.textContaining('later'), findsNothing);
    // One Back button, and no city question.
    expect(find.byKey(const Key('location-back')), findsOneWidget);
    expect(find.byKey(const Key('location-city-input')), findsNothing);
    expect(find.byKey(const Key('after')), findsNothing);
  });

  testWidgets('a refused location says so and can be retried', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      _app(
        _gate(
          reads: const [
            CityFromLocation(CityFromLocationStatus.notAllowed),
            CityFromLocation(CityFromLocationStatus.found, 'Ahmedabad'),
          ],
          saved: saved,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('location-message')), findsOneWidget);
    expect(find.textContaining('needs your location to start'), findsOneWidget);
    expect(find.byKey(const Key('after')), findsNothing);
    expect(saved, isEmpty);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(saved, ['Ahmedabad']);
    expect(find.text('questions for Ahmedabad'), findsOneWidget);
    expect(find.byKey(const Key('location-allow')), findsNothing);
  });

  testWidgets('a refused location can type the city instead', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      _app(
        _gate(
          reads: const [CityFromLocation(CityFromLocationStatus.notAllowed)],
          saved: saved,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('location-type-city')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('location-city-input')), findsOneWidget);
    expect(find.text('Save city'), findsOneWidget);
  });

  testWidgets('a located city is saved, and only its name is passed on', (
    tester,
  ) async {
    final saved = <String>[];
    await tester.pumpWidget(
      _app(
        _gate(
          reads: const [CityFromLocation(CityFromLocationStatus.found, 'Pune')],
          saved: saved,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(saved, ['Pune']);
    expect(find.text('questions for Pune'), findsOneWidget);
  });

  testWidgets('a shared location with no city name asks for the city', (
    tester,
  ) async {
    final saved = <String>[];
    await tester.pumpWidget(
      _app(
        _gate(
          reads: const [CityFromLocation(CityFromLocationStatus.notNamed)],
          saved: saved,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('location-city-input')), findsOneWidget);
    expect(find.text('Save city'), findsOneWidget);

    // An empty city does not pass.
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(find.text('Type your city to continue.'), findsOneWidget);
    expect(saved, isEmpty);

    await tester.enterText(
      find.byKey(const Key('location-city-input')),
      'surat',
    );
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(saved, ['Surat']);
    expect(find.text('questions for Surat'), findsOneWidget);
  });

  testWidgets('a device with no location source types the city', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_gate(reads: const [], saved: [], locationSupported: false)),
    );
    expect(find.byKey(const Key('location-city-input')), findsOneWidget);
    expect(find.textContaining('cannot share its location'), findsOneWidget);
  });

  testWidgets('a save that fails keeps the page and says so', (tester) async {
    await tester.pumpWidget(
      _app(
        _gate(
          reads: const [
            CityFromLocation(CityFromLocationStatus.found, 'Rajkot'),
          ],
          saved: [],
          saveCity: (city) async =>
              throw Exception('Your city could not be saved.'),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('location-allow')));
    await tester.pumpAndSettle();
    expect(find.text('Your city could not be saved.'), findsOneWidget);
    expect(find.byKey(const Key('after')), findsNothing);
  });

  testWidgets('a city already read this session goes straight on', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_gate(reads: const [], saved: [], savedCity: 'Vadodara')),
    );
    expect(find.text('questions for Vadodara'), findsOneWidget);
    expect(find.byKey(const Key('location-allow')), findsNothing);
  });

  testWidgets('Back leaves the page', (tester) async {
    var back = 0;
    await tester.pumpWidget(
      _app(_gate(reads: const [], saved: [], onBack: () => back++)),
    );
    await tester.tap(find.byKey(const Key('location-back')));
    expect(back, 1);
  });
}
