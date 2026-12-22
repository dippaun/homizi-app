import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/ui/design/hz.dart';

/// Greeting for the time of day on the owner's phone.
String ownerGreeting(DateTime now) {
  if (now.hour < 12) {
    return 'Good morning';
  }
  if (now.hour < 17) {
    return 'Good afternoon';
  }
  return 'Good evening';
}

/// The listing the hero talks about: the first live one, else the first.
OwnerListing? ownerHeroListing(List<OwnerListing> rows) {
  for (final row in rows) {
    if (row.chip == 'live') {
      return row;
    }
  }
  return rows.isEmpty ? null : rows.first;
}

/// One line about [listing], or an invitation to list when there is none.
String ownerHeroLine(OwnerListing? listing) {
  if (listing == null) {
    return 'List your home free. Seekers who fit see it first.';
  }
  return '${listing.title} · ${formatInr(listing.rentInr)}';
}

/// The small capital label over the line: "Your listing · Live".
String ownerHeroLabel(OwnerListing? listing) {
  if (listing == null) {
    return 'Your listing';
  }
  final state = listing.chip == 'live' ? 'Live' : _chipLabel(listing.chip);
  return 'Your listing · $state';
}

String _chipLabel(String chip) => switch (chip) {
  'draft' => 'Draft',
  'in_review' => 'In review',
  'paused' => 'Paused',
  'rented' => 'Rented',
  'expired' => 'Expired',
  _ => chip,
};

/// Top of the owner's Home on the canvas: photo, greeting, "Find your next
/// tenant", the bell, then the owner's own listing line.
class OwnerHomeHero extends StatelessWidget {
  const OwnerHomeHero({
    required this.listings,
    this.now,
    this.leading,
    this.trailing,
    this.onListing,
    this.listingAction,
    super.key,
  });

  final List<OwnerListing> listings;

  /// Fixed clock for tests. Null means the phone's clock.
  final DateTime? now;

  /// The owner's photo.
  final Widget? leading;

  /// The bell.
  final Widget? trailing;

  /// Opens the listing line.
  final VoidCallback? onListing;

  /// The edit button after the listing line.
  final Widget? listingAction;

  @override
  Widget build(BuildContext context) {
    final listing = ownerHeroListing(listings);
    return Column(
      key: const Key('owner-home-hero'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, ownerGreeting(now ?? DateTime.now())),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                    Text(
                      homiziText(context, 'Find your next tenant'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(fontSize: 18),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 14, 0),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onListing,
                  child: SizedBox(
                    height: 46,
                    child: Row(
                      children: [
                        const HzArt('step_areas', size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                homiziText(
                                  context,
                                  ownerHeroLabel(listing),
                                ).toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.84,
                                  color: Color(0xFFCC3015),
                                ),
                              ),
                              Text(
                                homiziText(context, ownerHeroLine(listing)),
                                key: const Key('owner-home-hero-line'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Hz.display.copyWith(
                                  fontSize: listing == null ? 13 : 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0,
                                  color: listing == null ? Hz.muted : Hz.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ?listingAction,
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x1A172033), Color(0x00172033)],
            ),
          ),
        ),
      ],
    );
  }
}
