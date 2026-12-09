import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/location/location_service.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/theme/homizi_theme.dart';

/// No Maps key: the live web build before a key is set.
class _NoMaps implements LocationService {
  @override
  bool get mapsEnabled => false;

  @override
  GeoFix? get lastKnownPoint => null;

  @override
  Future<LocationAccess> requestAccess() async => LocationAccess.granted;

  @override
  Future<GeoFix?> currentPosition() async => null;

  @override
  Future<PlaceSuggestion?> reverseGeocode(GeoFix point) async => null;

  @override
  Future<List<PlaceSuggestion>> searchPlaces(
    String query, {
    GeoFix? near,
    String? sessionToken,
    List<String> includedPrimaryTypes = const [],
    double? biasRadiusMeters,
  }) async => const [];

  @override
  Future<PlaceSuggestion> resolvePlace(
    PlaceSuggestion suggestion, {
    String? sessionToken,
  }) async => suggestion;

  @override
  Future<NearbyResult> nearbyPlaces(
    GeoFix? origin, {
    double radiusMeters = 1500,
  }) async => NearbyResult.manual;

  @override
  Future<CommuteEstimate> commute({
    required PlaceEndpoint origin,
    required PlaceEndpoint destination,
    required TransportMode mode,
  }) async => CommuteEstimate.unavailable(mode);
}

Future<void> _pump(WidgetTester tester, Widget field) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [locationServiceProvider.overrideWithValue(_NoMaps())],
      child: MaterialApp(
        theme: HomiziTheme.light(),
        home: Scaffold(body: SingleChildScrollView(child: field)),
      ),
    ),
  );
}

void main() {
  test('catalogue lookups ignore case', () {
    expect(catalogCityName('ahmedabad'), 'Ahmedabad');
    expect(catalogCityName(' AHMEDABAD '), 'Ahmedabad');
    expect(catalogCityName('Pune City'), 'Pune');
    expect(catalogCityName('Unknownpur'), 'Unknownpur');
    final areas = catalogLocalitySuggestions('ahmedabad');
    expect(areas.map((place) => place.label), contains('Bodakdev'));
    expect(areas.first.city, 'Ahmedabad');
  });

  testWidgets('area search suggests catalogue areas with no Maps key', (
    tester,
  ) async {
    final controller = TextEditingController();
    PlaceSuggestion? picked;
    await _pump(
      tester,
      PlaceAutocompleteField(
        controller: controller,
        fieldKey: const Key('areas'),
        pickOnly: true,
        allowTyped: true,
        commitLabel: false,
        includedPrimaryTypes: const ['sublocality', 'neighborhood'],
        restrictToCity: 'ahmedabad',
        onSelected: (place) => picked = place,
      ),
    );
    await tester.enterText(find.byKey(const Key('areas')), 'bod');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bodakdev'), findsOneWidget);
    await tester.tap(find.text('Bodakdev'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(picked?.label, 'Bodakdev');
  });

  testWidgets('city search suggests Indian cities with no Maps key', (
    tester,
  ) async {
    final controller = TextEditingController();
    PlaceSuggestion? picked;
    await _pump(
      tester,
      PlaceAutocompleteField(
        controller: controller,
        fieldKey: const Key('city'),
        pickOnly: true,
        allowTyped: true,
        includedPrimaryTypes: const ['(cities)'],
        onSelected: (place) => picked = place,
      ),
    );
    await tester.enterText(find.byKey(const Key('city')), 'AHMED');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Ahmedabad'), findsWidgets);
    await tester.tap(find.text('Ahmedabad').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(picked?.label, 'Ahmedabad');
  });

  testWidgets('typed text is accepted when nothing matches', (tester) async {
    final controller = TextEditingController();
    PlaceSuggestion? picked;
    await _pump(
      tester,
      PlaceAutocompleteField(
        controller: controller,
        fieldKey: const Key('areas'),
        pickOnly: true,
        allowTyped: true,
        commitLabel: false,
        restrictToCity: 'Ahmedabad',
        onSelected: (place) => picked = place,
      ),
    );
    await tester.enterText(find.byKey(const Key('areas')), 'Zzyx Society');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('office-use-typed')), findsOneWidget);
    await tester.tap(find.byKey(const Key('office-use-typed')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(picked?.label, 'Zzyx Society');
    expect(picked?.manual, isTrue);
  });

  testWidgets('the list closes after a city is picked', (tester) async {
    final controller = TextEditingController();
    await _pump(
      tester,
      PlaceAutocompleteField(
        controller: controller,
        fieldKey: const Key('city'),
        includedPrimaryTypes: const ['(cities)'],
        onSelected: (place) => controller.text = place.label,
      ),
    );
    await tester.enterText(find.byKey(const Key('city')), 'ahmed');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Ahmedabad').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.text, 'Ahmedabad');
    expect(find.text('Nearby locality'), findsNothing);
  });
}
