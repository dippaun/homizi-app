import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/owner/owner_models.dart';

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
  final state = listing.chip == 'live' ? 'Live' : _chipLabel(listing.chip);
  final rent = formatInr(listing.rentInr);
  return '${listing.title} · $state · $rent a month';
}

String _chipLabel(String chip) => switch (chip) {
  'draft' => 'Draft',
  'in_review' => 'In review',
  'paused' => 'Paused',
  'rented' => 'Rented',
  'expired' => 'Expired',
  _ => chip,
};

/// Top of the owner's Home: greeting, headline and the HOMIZI owner art.
/// Every number comes from the owner's own listings.
class OwnerHomeHero extends StatelessWidget {
  const OwnerHomeHero({required this.listings, this.now, super.key});

  final List<OwnerListing> listings;

  /// Fixed clock for tests. Null means the phone's clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final listing = ownerHeroListing(listings);
    final line = ownerHeroLine(listing);
    return Padding(
      key: const Key('owner-home-hero'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, ownerGreeting(now ?? DateTime.now())),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: HomiziColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: homiziText(context, 'Find your next ')),
                      TextSpan(
                        text: homiziText(context, 'tenant'),
                        style: const TextStyle(
                          fontStyle: FontStyle.italic,
                          color: Color(0xFFD63E12),
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  homiziText(context, line),
                  key: const Key('owner-home-hero-line'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    height: 1.35,
                    color: HomiziColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Image.asset(
            'assets/images/choice/role_owner.webp',
            width: 112,
            height: 112,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stack) =>
                const SizedBox(width: 112, height: 112),
          ),
        ],
      ),
    );
  }
}
