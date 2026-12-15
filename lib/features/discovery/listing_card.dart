import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_badges.dart';
import 'package:homizi/features/discovery/poster_badge.dart';
import 'package:homizi/features/discovery/verification_chip.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/listings/published_search.dart';
import 'package:homizi/features/office/office_commute.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';

class ListingCard extends ConsumerWidget {
  const ListingCard({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(discoveryProvider).savedIds.contains(listing.id);
    PublishedHome? publishedHome;
    for (final home in ref.watch(publishedSearchProvider)) {
      if (home.listing.id == listing.id) {
        publishedHome = home;
      }
    }
    final busy = ref.watch(discoveryProvider).busy;
    final viewerCity = ref.watch(browsePlaceProvider).city;
    final otherCity = differentCityNote(listing.city, viewerCity);
    final place = listingCardPlaceLine(listing.locality, listing.city);
    final badges = listingBadges(listing, published: publishedHome);
    final pg = listing.pg;
    final verified = listingShowsVerified(
      hostVerified: badges.hostVerified,
      listingVerified: badges.verifiedListing,
      identityVerified: listing.trust.anyIdentity,
    );
    return HomiziMatchCard(
      cardKey: Key('listing-card-${listing.id}'),
      title: listing.title,
      price: pg?.lowest != null
          ? 'From ${formatInr(pg!.lowest!)}/bed'
          : '${formatInr(listing.rentInr)}/mo',
      locality: place,
      photos: listing.photoAssets,
      photoSeed: listing.id,
      verified: verified || badges.verifiedListing,
      onTap: () => context.push(RoutePaths.listing(listing.id)),
      matchBadge: ListingFitBadge(
        listingId: listing.id,
        badgeKey: Key('match-badge-${listing.id}'),
      ),
      chips: [
        if (otherCity != null)
          HomiziCardChip(
            otherCity,
            icon: Icons.location_city_outlined,
            chipKey: Key('different-city-${listing.id}'),
          ),
        HomiziCardChip('Deposit ${formatInr(listing.depositInr)}'),
        if (pg == null) ...[
          if (listing.specLine.isNotEmpty) HomiziCardChip(listing.specLine),
        ] else ...[
          HomiziCardChip(
            [
              'PG',
              listing.furnishingLabel,
            ].where((part) => part.trim().isNotEmpty).join(' · '),
            chipKey: Key('listing-card-pg-${listing.id}'),
          ),
          if (pg.genderLabel.isNotEmpty) HomiziCardChip(pg.genderLabel),
          if (pg.mealsLabel.isNotEmpty) HomiziCardChip(pg.mealsLabel),
        ],
        if (verified) const HomiziCardChip('Verified', verified: true),
        if (listing.trust.anyIdentity)
          const HomiziCardChip(
            'Aadhaar verified',
            chipKey: Key('listing-card-aadhaar-verified'),
            verified: true,
          ),
      ],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          OfficeCommuteLine(listing: listing),
          const SizedBox(height: 6),
          Row(
            children: [
              HostAvatar(
                name: listing.hostDisplayName,
                photoRef: listing.hostAvatarUrl,
                radius: 16,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  listing.hostDisplayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              PosterKindBadge(kind: listingPosterKind(listing)),
            ],
          ),
        ],
      ),
      actions: [
        HomiziCardAction(
          tooltip: saved ? 'Remove save' : 'Save',
          icon: saved ? Icons.favorite : Icons.favorite_border,
          filled: saved,
          onPressed: busy ? null : () => unawaited(_toggle(context, ref)),
        ),
        HomiziCardAction(
          actionKey: Key('card-interested-${listing.id}'),
          tooltip: 'Interested',
          icon: Icons.favorite,
          label: 'Interested',
          primary: true,
          onPressed: busy ? null : () => unawaited(_interest(context, ref)),
        ),
      ],
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final notice = await ref
        .read(discoveryProvider.notifier)
        .toggleSave(listing.id);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, notice.message))),
    );
  }

  Future<void> _interest(BuildContext context, WidgetRef ref) async {
    final notice = await ref.read(discoveryProvider.notifier).like(listing.id);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, notice.message))),
    );
  }
}

const _shortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String availableLabel(Listing listing) {
  final date = listing.availableOn;
  if (date == null) {
    return 'Available now';
  }
  return 'Available from ${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
}

/// Photo count from [Listing.photoCount], including zero.
String mediaCountLabel(int count) => '$count photos';

/// "Listed today" or "Listed 12 Oct". A previous year keeps the year.
/// Null when the home has no publish time.
String? listedOnLabel(DateTime? published, {DateTime? now}) {
  if (published == null) {
    return null;
  }
  final local = published.toLocal();
  final clock = now ?? DateTime.now();
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(clock.year, clock.month, clock.day);
  if (day == today) {
    return 'Listed today';
  }
  final month = _shortMonths[day.month - 1];
  if (day.year == today.year) {
    return 'Listed ${day.day} $month';
  }
  return 'Listed ${day.day} $month ${day.year}';
}

String posterLabel(Listing listing) {
  final kind = listing.hostKind.toLowerCase();
  if (kind.contains('broker')) {
    return 'Listed by Broker';
  }
  if (kind.contains('flatmate')) {
    return 'Flatmate';
  }
  if (kind.contains('owner')) {
    return 'Owner';
  }
  return listing.hostKind;
}

IconData amenityIcon(String name) {
  final key = name.toLowerCase();
  if (key.contains('lift') || key.contains('elevator')) {
    return Icons.elevator;
  }
  if (key.contains('power')) {
    return Icons.bolt;
  }
  if (key.contains('wifi') || key.contains('wi-fi')) {
    return Icons.wifi;
  }
  if (key.contains('park')) {
    return Icons.local_parking;
  }
  if (key.contains('wash')) {
    return Icons.local_laundry_service;
  }
  if (key.contains('gym')) {
    return Icons.fitness_center;
  }
  if (key.contains('security') || key.contains('cctv')) {
    return Icons.shield_outlined;
  }
  if (key.contains('balcony')) {
    return Icons.balcony;
  }
  if (key.contains('water')) {
    return Icons.water_drop_outlined;
  }
  if (key.contains('kitchen')) {
    return Icons.kitchen;
  }
  if (key.contains('gas')) {
    return Icons.local_fire_department_outlined;
  }
  if (key.contains('pool')) {
    return Icons.pool;
  }
  return Icons.check;
}
