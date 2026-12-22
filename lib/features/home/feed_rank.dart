import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/ranking/deck_rank.dart';

/// Homes the server's deck_rank marks not visible (failed the listing
/// quality check). Empty until deck_rank answers, or when it is missing.
Set<String> watchHiddenListings(WidgetRef ref, Iterable<String> ids) {
  final query = deckRankQuery('listing', ids);
  if (query.ids.isEmpty) {
    return const {};
  }
  final ranks = ref.watch(deckRankProvider(query)).asData?.value;
  if (ranks == null || ranks.isEmpty) {
    return const {};
  }
  return {
    for (final row in ranks.values)
      if (!row.visible) row.id,
  };
}

/// [homes] in the server's order: deck_rank when it answered, else the
/// flat_fit score, highest first. Homes deck_rank hides are dropped. Ties
/// and homes with no answer keep the order they came in.
List<Listing> watchRankedHomes(WidgetRef ref, List<Listing> homes) {
  final ids = [for (final home in homes) home.id];
  return applyDeckOrder(
    homes,
    (home) => home.id,
    watchListingOrder(ref, ids),
    hidden: watchHiddenListings(ref, ids),
  );
}
