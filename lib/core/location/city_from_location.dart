import 'package:flutter/foundation.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_service.dart';
import 'package:homizi/core/location/maps_transport.dart';
import 'package:homizi/core/location/maps_transport_create.dart';

/// How a city lookup from the device location ended.
enum CityFromLocationStatus {
  /// A city name was read.
  found,

  /// No location came back: permission refused, switched off, timed out, or
  /// this device has no location source. The person can try again.
  notAllowed,

  /// A location came back but no city could be named from it.
  notNamed,
}

class CityFromLocation {
  const CityFromLocation(this.status, [this.city = '']);

  final CityFromLocationStatus status;

  /// Set only when [status] is [CityFromLocationStatus.found].
  final String city;
}

/// Reads the device location once and returns only a city name.
///
/// The point is used for the lookup and dropped. It is never returned, saved
/// or logged. Google Geocoding names the city when the app has a maps key.
/// Without a key, or when Google cannot name it, OpenStreetMap's Nominatim
/// answers instead. That request carries the point rounded to about a
/// kilometre, and no account detail.
Future<CityFromLocation> readCityFromLocation(
  LocationService service, {
  MapsTransport? fallbackTransport,
}) async {
  final GeoFix? fix;
  try {
    fix = await service.currentPosition();
  } on Object {
    return const CityFromLocation(CityFromLocationStatus.notAllowed);
  }
  if (fix == null) {
    return const CityFromLocation(CityFromLocationStatus.notAllowed);
  }
  if (service.mapsEnabled) {
    try {
      final place = await service.reverseGeocode(fix);
      final name = cleanCityName(place?.city ?? '');
      if (name.isNotEmpty) {
        return CityFromLocation(CityFromLocationStatus.found, name);
      }
    } on Object {
      // Fall through to the no-key lookup.
    }
  }
  final name = await nominatimCity(
    fix,
    fallbackTransport ?? defaultMapsTransport(),
  );
  if (name.isNotEmpty) {
    return CityFromLocation(CityFromLocationStatus.found, name);
  }
  return const CityFromLocation(CityFromLocationStatus.notNamed);
}

/// "Pune City" and "pune" both become the catalogue's "Pune".
String cleanCityName(String raw) {
  final name = raw.trim();
  if (name.isEmpty) {
    return '';
  }
  return catalogCityName(name);
}

/// Nominatim reverse lookup. Empty when it cannot name a city.
Future<String> nominatimCity(GeoFix point, MapsTransport transport) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
    'format': 'jsonv2',
    'zoom': '12',
    'addressdetails': '1',
    'accept-language': 'en',
    // About one kilometre is enough to name a city.
    'lat': point.latitude.toStringAsFixed(2),
    'lon': point.longitude.toStringAsFixed(2),
  });
  try {
    final response = await transport.send(method: 'GET', uri: uri);
    final json = response.jsonMap;
    if (response.status != 200 || json == null) {
      return '';
    }
    return cityFromNominatim(json);
  } on Object catch (error) {
    debugPrint('city lookup: $error');
    return '';
  }
}

/// The city in a Nominatim payload.
///
/// Indian results often carry the city only as `state_district` ("Ahmedabad")
/// while `county` is a taluka ("Sabarmati Taluka") and `town` a suburb
/// ("Khadki"). A catalogue city found in any field wins, then the first of
/// city, state district, town, village.
String cityFromNominatim(Map<String, Object?> json) {
  final address = json['address'];
  if (address is! Map) {
    return '';
  }
  String field(String key) {
    final value = address[key];
    return value is String ? value.trim() : '';
  }

  const order = ['city', 'state_district', 'town', 'municipality', 'village'];
  final candidates = [
    for (final key in order)
      if (field(key).isNotEmpty) field(key),
  ];
  // The capital is listed as "Delhi" in the catalogue.
  final named = [
    for (final candidate in candidates)
      candidate.toLowerCase() == 'new delhi' ? 'Delhi' : candidate,
  ];
  for (final candidate in named) {
    for (final city in catalogCities) {
      if (candidate.toLowerCase() == city.toLowerCase()) {
        return city;
      }
    }
  }
  for (final candidate in named) {
    final lower = candidate.toLowerCase();
    for (final city in catalogCities) {
      if (lower.startsWith('${city.toLowerCase()} ')) {
        return city;
      }
    }
  }
  if (candidates.isEmpty) {
    return '';
  }
  final first = named.first.replaceFirst(
    RegExp(r'\s+(district|urban|rural|city)$', caseSensitive: false),
    '',
  );
  return cleanCityName(first);
}
