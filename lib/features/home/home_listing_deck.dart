import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';

/// Homes shown on the landing deck. Photo listings only, capped at [limit].
/// A couple-friendly home is kept in the second slot when the catalog has one.
List<Listing> homeSwipeListings(List<Listing> source, {int limit = 8}) {
  final photos = [
    for (final listing in source)
      if (listing.photoAssets.isNotEmpty) listing,
  ];
  photos.sort((a, b) {
    final city = _rankCity(b.city).compareTo(_rankCity(a.city));
    if (city != 0) {
      return city;
    }
    final rooms = a.bedrooms.compareTo(b.bedrooms);
    if (rooms != 0) {
      return rooms;
    }
    return a.rentInr.compareTo(b.rentInr);
  });
  final cap = limit < 1 ? 1 : limit;
  final picked = photos.length <= cap ? [...photos] : photos.sublist(0, cap);
  Listing? tagged;
  for (final listing in photos) {
    if (listing.friendlyTags.contains('couple_friendly')) {
      tagged = listing;
      break;
    }
  }
  final deck = <Listing>[...picked];
  final chosen = tagged;
  if (chosen != null) {
    deck.removeWhere((listing) => listing.id == chosen.id);
    if (deck.length >= cap) {
      deck.removeLast();
    }
    final at = deck.isEmpty ? 0 : 1;
    deck.insert(at, chosen);
  }
  final present = {for (final listing in deck) listingPosterKind(listing)};
  for (final kind in posterKindOrder) {
    if (present.contains(kind)) {
      continue;
    }
    Listing? extra;
    for (final listing in photos) {
      if (listingPosterKind(listing) == kind) {
        extra = listing;
        break;
      }
    }
    if (extra == null) {
      continue;
    }
    if (deck.length >= cap && deck.length > 2) {
      deck.removeLast();
    }
    deck.add(extra);
    present.add(kind);
  }
  return deck;
}

int _rankCity(String city) => city == 'Ahmedabad' ? 1 : 0;
