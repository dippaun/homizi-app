import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/live_account_sync.dart';
import 'package:homizi/features/browse/viewer_city.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

const browsePlaceStoreKey = 'flutter.homizi.browse_place';

/// City, locality chips, and a radius the rest of the app filters with.
class BrowsePlace {
  const BrowsePlace({
    this.city = 'Ahmedabad',
    this.localities = const [],
    this.radiusKm = 8,
  });

  final String city;
  final List<String> localities;

  /// Used when a chip does not match the name but the place is nearby.
  final double radiusKm;

  bool get isSet => city.trim().isNotEmpty;

  BrowsePlace copyWith({
    String? city,
    List<String>? localities,
    double? radiusKm,
  }) {
    return BrowsePlace(
      city: city ?? this.city,
      localities: localities ?? this.localities,
      radiusKm: radiusKm ?? this.radiusKm,
    );
  }

  Map<String, dynamic> toJson() => {
    'city': city,
    'localities': localities,
    'radiusKm': radiusKm,
  };

  static BrowsePlace fromJson(Map<String, dynamic> json) {
    final raw = json['localities'];
    final places = raw is List
        ? [
            for (final item in raw)
              if (item.toString().trim().isNotEmpty) item.toString().trim(),
          ]
        : const <String>[];
    final radius = json['radiusKm'];
    return BrowsePlace(
      city: json['city'] is String && (json['city'] as String).trim().isNotEmpty
          ? (json['city'] as String).trim()
          : 'Ahmedabad',
      localities: places,
      radiusKm: radius is num ? radius.toDouble().clamp(2, 40) : 8,
    );
  }
}

final browsePlaceProvider =
    NotifierProvider<BrowsePlaceController, BrowsePlace>(
      BrowsePlaceController.new,
    );

class BrowsePlaceController extends Notifier<BrowsePlace> {
  @override
  BrowsePlace build() {
    unawaited(_restore());
    return const BrowsePlace();
  }

  Future<void> _restore() async {
    final raw = await readDeviceString(browsePlaceStoreKey);
    if (!ref.mounted) {
      return;
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          state = BrowsePlace.fromJson(Map<String, dynamic>.from(decoded));
          return;
        }
      } on Object {
        // Keep the header city when the stored row is unreadable.
      }
    }
    final personal = ref.read(personalizationProvider).city.trim();
    if (personal.isNotEmpty) {
      state = BrowsePlace(city: personal);
    }
  }

  Future<void> setPlace(BrowsePlace place) async {
    final city = place.city.trim().isEmpty ? state.city : place.city.trim();
    final next = place.copyWith(city: city);
    state = next;
    await writeDeviceString(browsePlaceStoreKey, jsonEncode(next.toJson()));
    final places = [next.city, ...next.localities];
    await LiveAccountSync.browseLocalities(places);
  }
}

/// Homes, posts, and demo rows in [place]. An empty city shows nothing.
List<Listing> listingsInBrowsePlace(List<Listing> listings, BrowsePlace place) {
  return [
    for (final listing in listings)
      if (listingInBrowsePlace(listing, place)) listing,
  ];
}

bool listingInBrowsePlace(Listing listing, BrowsePlace place) {
  return placeFits(
    place: place,
    city: listing.city,
    localities: [listing.locality],
    latitude: listing.approxLatitude,
    longitude: listing.approxLongitude,
  );
}

bool traitsInBrowsePlace(RoommateTraits traits, BrowsePlace place) {
  final home = traits.localities.isEmpty ? '' : traits.localities.first;
  final point = _point(traits.city, home);
  return placeFits(
    place: place,
    city: traits.city,
    localities: traits.localities,
    latitude: point?.latitude,
    longitude: point?.longitude,
  );
}

bool placeFits({
  required BrowsePlace place,
  required String city,
  required List<String> localities,
  double? latitude,
  double? longitude,
}) {
  if (!place.isSet || !samePlaceCity(city, place.city)) {
    return false;
  }
  final chips = [
    for (final name in place.localities)
      if (name.trim().isNotEmpty) name.trim(),
  ];
  if (chips.isEmpty) {
    return true;
  }
  final spots = [city, ...localities];
  for (final chip in chips) {
    final key = chip.toLowerCase();
    for (final spot in spots) {
      final have = spot.trim().toLowerCase();
      if (have.isNotEmpty && (have.contains(key) || key.contains(have))) {
        return true;
      }
    }
  }
  if (latitude == null || longitude == null) {
    return false;
  }
  final here = GeoFix(latitude: latitude, longitude: longitude);
  for (final chip in chips) {
    final pin = _point(place.city, chip);
    if (pin == null) {
      continue;
    }
    final km = distanceKmBetween(
      here,
      GeoFix(latitude: pin.latitude, longitude: pin.longitude),
    );
    if (km <= place.radiusKm) {
      return true;
    }
  }
  return false;
}

bool samePlaceCity(String a, String b) {
  final left = a.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final right = b.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  if (left.isEmpty || right.isEmpty) {
    return false;
  }
  return left == right || left.contains(right) || right.contains(left);
}

GeoPoint? _point(String city, String locality) {
  if (locality.trim().isNotEmpty) {
    final named = localityCentroids[localityKey(city, locality)];
    if (named != null) {
      return named;
    }
  }
  final centre = cityCentreFor(city);
  if (centre == null) {
    return null;
  }
  return GeoPoint(centre.latitude, centre.longitude);
}

/// Other cities are omitted from every list, so there is no label for them.
String? differentCityNote(String itemCity, String viewerCity) {
  return null;
}

/// Homes in [viewerCity]. A 0% match in that city stays.
///
/// An empty [viewerCity] keeps the list, because the account city is not
/// known yet. [matchScores] reorders the remaining homes.
List<Listing> orderListingsByCity(
  List<Listing> listings,
  String viewerCity, {
  Map<String, int> matchScores = const {},
  Map<String, int> tieBreaks = const {},
}) {
  final city = viewerCity.trim();
  final local = [
    for (final listing in listings)
      if (city.isEmpty || samePlaceCity(listing.city, city)) listing,
  ];
  if (matchScores.isNotEmpty) {
    local.sort((a, b) {
      final byScore = (matchScores[b.id] ?? 0).compareTo(
        matchScores[a.id] ?? 0,
      );
      if (byScore != 0) {
        return byScore;
      }
      final byTie = (tieBreaks[b.id] ?? 0).compareTo(tieBreaks[a.id] ?? 0);
      if (byTie != 0) {
        return byTie;
      }
      return 0;
    });
  }
  return local;
}

/// Saved account or profile city. The browse header's Ahmedabad default is
/// not used, so a person who has not saved a city is not filtered to it.
final feedCityProvider = Provider<String>((ref) {
  return ref.watch(viewerCityProvider).trim();
});

/// Feed the home, explore, and swipe decks actually paint.
///
/// Live rows win when the gateway returned any. Homes in another city are
/// left out. A same-city 0% stays.
final locatedListingsProvider = Provider<List<Listing>>((ref) {
  final discovery = ref.watch(discoveryProvider);
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final session = ref.watch(sessionProvider);
  final signedIn =
      session.phase == SessionPhase.ready && (session.userId ?? '').isNotEmpty;
  final offline =
      !config.connectsToSupabase || forceDemo || config.demoSkipLogin;
  // A signed-in feed that is still empty is empty. Demo cards cannot be
  // liked on the server, and liking them used to say the like stayed on
  // this device.
  final source = discovery.listings.isNotEmpty
      ? discovery.listings
      : (!signedIn || offline || discovery.sample)
      ? DemoCatalog.listings
      : const <Listing>[];
  return orderListingsByCity(source, ref.watch(feedCityProvider));
});
