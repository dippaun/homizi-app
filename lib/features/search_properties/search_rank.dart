import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/search_properties/search_draft.dart';

/// One home that passed the same-city rule.
///
/// [score] is the `flat_fit` percent when the rules engine has returned it.
/// A missing score is not treated as 0. [distanceLabel] is
/// [distanceUnavailableLabel] unless a provider returned a measured commute.
class RankedHome {
  const RankedHome({
    required this.listing,
    this.score,
    this.distanceLabel = distanceUnavailableLabel,
  });

  final Listing listing;
  final int? score;
  final String distanceLabel;

  int? get percent => score;

  RankedHome withDistance(String label) {
    return RankedHome(listing: listing, score: score, distanceLabel: label);
  }
}

/// Every published home in the search city.
///
/// Hard filters do not drop a home. A 0% match in that city stays. Homes in
/// another city are left out. Order follows [scores] from `flat_fit`.
List<RankedHome> rankHomes({
  required List<Listing> listings,
  required PropertySearch search,
  Map<String, int> scores = const {},
}) {
  final viewer = search.toRequirement().city.trim();
  final ranked = <RankedHome>[
    for (final listing in listings)
      if (viewer.isEmpty || samePlaceCity(listing.city, viewer))
        RankedHome(listing: listing, score: scores[listing.id]),
  ];
  ranked.sort(_byScore);
  return ranked;
}

/// Re-sorts [homes] by the `flat_fit` scores in [scores].
List<RankedHome> rankedByMatch(
  List<RankedHome> homes,
  Map<String, int> scores,
) {
  final order = <String, int>{
    for (var i = 0; i < homes.length; i++) homes[i].listing.id: i,
  };
  final rescored = [
    for (final home in homes)
      RankedHome(
        listing: home.listing,
        score: scores[home.listing.id] ?? home.score,
        distanceLabel: home.distanceLabel,
      ),
  ];
  rescored.sort((a, b) {
    final byScore = _compareScore(a.score, b.score);
    if (byScore != 0) {
      return byScore;
    }
    return (order[a.listing.id] ?? 0).compareTo(order[b.listing.id] ?? 0);
  });
  return rescored;
}

int _byScore(RankedHome a, RankedHome b) => _compareScore(a.score, b.score);

int _compareScore(int? a, int? b) {
  if (a == null && b == null) {
    return 0;
  }
  if (a == null) {
    return 1;
  }
  if (b == null) {
    return -1;
  }
  return b.compareTo(a);
}

class RankedHomesController extends Notifier<List<RankedHome>> {
  @override
  List<RankedHome> build() => const [];

  void replace(List<RankedHome> homes) => state = homes;

  void update(String listingId, String distanceLabel) {
    state = [
      for (final home in state)
        if (home.listing.id == listingId)
          home.withDistance(distanceLabel)
        else
          home,
    ];
  }
}

final rankedHomesProvider =
    NotifierProvider<RankedHomesController, List<RankedHome>>(
      RankedHomesController.new,
    );
