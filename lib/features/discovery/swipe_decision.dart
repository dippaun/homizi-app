import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/nearby/nearby.dart';
import 'package:homizi/shared/widgets/homizi_property_card.dart';

/// What a swipe on the homes deck records: right is interested, left is
/// skip and up saves for later.
enum BestMatchSwipe { interested, skip, later }

/// Kinds shown on the card's icon row, in the reference order.
///
/// Train from [NearbyPlacesService] is labelled Station here. The full list,
/// including live Google rows, opens on [NearbyPlacesPage].
const _cardNearby = <(String serviceKind, String cardKind, String label)>[
  ('metro', 'metro', 'Metro'),
  ('train', 'station', 'Station'),
  ('supermarket', 'supermarket', 'Supermarket'),
  ('hospital', 'hospital', 'Hospital'),
  ('gym', 'gym', 'Gym'),
];

/// Icon row for one home. Host-saved distances stay when Google has not
/// returned a live measurement. Estimates fill a home that saved none.
List<HomiziNearbyPlace>? cardNearbyPlaces({
  required Listing listing,
  required List<NearbyCommuteRow>? rows,
}) {
  if (rows == null) {
    return null;
  }
  final live = rows.any((row) => row.live);
  final saved = listing.nearbyPlaces.where((place) => place.km > 0);
  if (!live && saved.isNotEmpty) {
    return null;
  }
  final byKind = {for (final row in rows) row.kind: row};
  final places = <HomiziNearbyPlace>[];
  for (final (serviceKind, cardKind, label) in _cardNearby) {
    final row = byKind[serviceKind];
    if (row == null || row.kmLabel.isEmpty) {
      continue;
    }
    places.add(
      HomiziNearbyPlace(
        kind: cardKind,
        label: label,
        distanceLabel: row.kmLabel,
      ),
    );
  }
  return places;
}
