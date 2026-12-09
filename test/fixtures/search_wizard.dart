import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_service.dart';

Future<void> tapSearch(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Finder searchOption(String label) => find.byKey(Key('search-option-$label'));

Future<void> searchContinue(WidgetTester tester) async {
  await tapSearch(tester, find.byKey(const Key('search-continue')));
  await tester.pump(const Duration(milliseconds: 50));
}

/// Places stand-in for the search wizard. Since #120 the Location step only
/// keeps a place picked from the suggestions, so tests that walk the wizard
/// override `locationServiceProvider` with this.
///
/// Every query comes back as one suggestion with the same label, resolved to
/// a known point (the first word decides it).
class WizardPlaces implements LocationService {
  static const points = <String, (double, double)>{
    'vastrapur': (23.0395, 72.5293),
    'kothrud': (18.5074, 73.8077),
  };

  @override
  bool get mapsEnabled => true;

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
  }) async => [PlaceSuggestion(label: query.trim(), placeId: 'wizard-place')];

  @override
  Future<PlaceSuggestion> resolvePlace(
    PlaceSuggestion suggestion, {
    String? sessionToken,
  }) async {
    final key = suggestion.label.split(RegExp('[ ,]')).first.toLowerCase();
    final point = points[key] ?? points['vastrapur']!;
    return suggestion.copyWith(latitude: point.$1, longitude: point.$2);
  }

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

/// Types [place] in the Location step and picks the first suggestion.
/// Needs [WizardPlaces] (or another Places fake) in the provider scope.
Future<void> pickSearchPlace(WidgetTester tester, String place) async {
  await tester.enterText(find.byKey(const Key('search-area-field')), place);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  await tapSearch(tester, find.byKey(const Key('place-suggestion-0')));
  await tester.pump();
}

/// Answers every required question and stops on Confirm.
/// [onLocation] runs on step 2 before Continue, for tests that pick a place
/// themselves. Otherwise [place] is typed and its suggestion picked.
Future<void> completeSearchWizard(
  WidgetTester tester, {
  String place = 'Vastrapur, Ahmedabad',
  Future<void> Function()? onLocation,
}) async {
  const any = 'Anything suitable to my budget';
  await tapSearch(tester, searchOption(any).first);
  await tapSearch(tester, searchOption(any).last);
  await searchContinue(tester);

  if (onLocation != null) {
    await onLocation();
  } else if (place.isNotEmpty) {
    await pickSearchPlace(tester, place);
  }
  await tapSearch(tester, searchOption('Flexible'));
  await searchContinue(tester);

  // #129 removed the "Any" gender answer; Male is the draft default.
  await tapSearch(tester, searchOption('Male'));
  await searchContinue(tester);

  await tapSearch(tester, searchOption(any));
  await tapSearch(tester, searchOption('No Preference').first);
  await tapSearch(tester, searchOption('No Preference').last);
  await searchContinue(tester);
}
