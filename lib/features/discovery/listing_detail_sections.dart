import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/discovery/commute_route_map.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/host_profile_facts.dart';
import 'package:homizi/features/discovery/host_public_profile.dart';
import 'package:homizi/features/discovery/host_public_profile_page.dart';
import 'package:homizi/features/discovery/poster_badge.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/maps/listing_area_map.dart';
import 'package:homizi/features/nearby/nearby_art.dart';
import 'package:homizi/features/nearby/nearby_models.dart';
import 'package:homizi/features/nearby/nearby_places_page.dart';
import 'package:homizi/features/nearby/nearby_places_service.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Company and office place on one line. A company that repeats the place
/// is not printed twice.
String workplaceLine({required String officeLabel, String company = ''}) {
  final place = officeLabel.trim();
  final name = company.trim();
  if (name.length >= 2 && name.toLowerCase() != place.toLowerCase()) {
    return '$name · $place';
  }
  return place;
}

/// "18 min (5.8 km)" when a provider measured the drive. Otherwise the
/// shared unavailable label. Nothing here is guessed.
String formatOfficeCommute(CommuteEstimate estimate) {
  final meters = estimate.distanceMeters;
  final seconds = estimate.durationSeconds;
  if (!estimate.available ||
      meters == null ||
      seconds == null ||
      seconds <= 0) {
    return distanceUnavailableLabel;
  }
  final minutes = (seconds / 60).round();
  final km = meters / 1000;
  final raw = km >= 10 ? km.round().toString() : km.toStringAsFixed(1);
  final shown = raw.endsWith('.0') ? raw.substring(0, raw.length - 2) : raw;
  return '$minutes min ($shown km)';
}

/// Green-tick lines for older callers. Blank factors are skipped.
/// Commute is one line. A second "Close to office" row is not added.
List<String> whyThisMatches({
  required ListingMatch match,
  required Listing listing,
  int? commuteMinutes,
  int? maxCommuteMinutes,
}) {
  final picked = <String, String>{};
  for (final factor in match.factors) {
    if (!factor.matched) {
      continue;
    }
    final detail = factor.detail.trim();
    if (detail.startsWith('No ') || detail.startsWith('Any household')) {
      continue;
    }
    final line = _whyLine(factor, listing);
    if (line == null || line.isEmpty) {
      continue;
    }
    picked[factor.label] = line;
  }
  final ordered = <String>[];
  void add(String? line) {
    if (line == null || line.isEmpty || ordered.contains(line)) {
      return;
    }
    ordered.add(line);
  }

  add(picked['Budget']);
  add(picked['Commute']);
  add(picked['Property type']);
  add(picked['Occupancy']);
  add(picked['Furnishing']);
  add(picked['Locality']);
  add(picked['Home type']);
  add(picked['City']);
  add(picked['Move-in']);
  for (final entry in picked.entries) {
    if (entry.key.startsWith('Amenity')) {
      add(entry.value);
    }
  }
  if (ordered.length > 4) {
    return ordered.sublist(0, 4);
  }
  return ordered;
}

String? _whyLine(MatchFactor factor, Listing listing) {
  switch (factor.label) {
    case 'Budget':
      return 'Budget is ideal';
    case 'Location':
      final place = listing.locality.trim();
      return place.isEmpty ? 'Location matches' : 'In $place';
    case 'Furnishing':
      return listing.furnishing == 'furnished'
          ? 'Fully furnished'
          : 'Furnishing matches';
    case 'Locality':
      final place = listing.locality.trim();
      return place.isEmpty ? 'Locality matches' : 'In $place';
    case 'City':
      final city = listing.city.trim();
      return city.isEmpty ? 'City matches' : 'In $city';
    case 'Home type':
    case 'Property type':
      return '${listing.bhkLabel} matches';
    case 'Commute':
      if (factor.detail.contains('km from')) {
        return factor.detail;
      }
      final place = listing.locality.trim();
      return place.isEmpty ? factor.detail : 'In $place';
    case 'Occupancy':
    case 'Smoking':
    case 'Food':
    case 'Pets':
    case 'Gender':
    case 'Schedule':
    case 'Move-in':
      return factor.detail.startsWith('No ')
          ? 'Available for your move-in'
          : factor.detail;
    default:
      if (factor.label.startsWith('Amenity · ')) {
        return factor.label.substring('Amenity · '.length);
      }
      final detail = factor.detail.trim();
      return detail.isEmpty ? null : detail;
  }
}

/// Heading over the spec row: a room for room, shared and PG listings,
/// a home for whole flats and houses.
String listingAboutTitle(Listing listing) {
  const rooms = {'private_room', 'shared_room', 'pg'};
  return rooms.contains(listing.propertyType.trim()) || listing.pg != null
      ? 'About this room'
      : 'About this home';
}

String listingBathsValue(Listing listing) {
  final bath = listing.bathroom.trim().toLowerCase();
  switch (bath) {
    case 'attached':
      return 'Attached';
    case 'private':
      return 'Private';
    case 'shared':
      return 'Shared';
    case 'separate':
      return 'Separate';
    case '':
      break;
    default:
      return listing.bathroom.trim();
  }
  for (final amenity in listing.amenities) {
    if (amenity.toLowerCase().contains('bath')) {
      return amenity;
    }
  }
  return '—';
}

class ListingTitleBlock extends ConsumerWidget {
  const ListingTitleBlock({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selfId = ref.watch(sessionProvider).userId ?? '';
    final ownListing = selfId.isNotEmpty && listing.hostUserId == selfId;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            homiziText(context, listing.title),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        // The owner sees no fit % on their own home.
        if (!ownListing) ...[
          const SizedBox(width: 12),
          ListingFitBadge(
            listingId: listing.id,
            badgeKey: Key('match-badge-${listing.id}'),
          ),
        ],
      ],
    );
  }
}

class ListingPlaceRow extends StatelessWidget {
  const ListingPlaceRow({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.location_on, color: HomiziColors.logoOrange, size: 18),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            homiziText(
              context,
              listingPlaceLine(listing.locality, listing.city),
            ),
            key: const Key('listing-detail-place'),
            style: const TextStyle(
              color: HomiziColors.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class ListingPriceBlock extends StatelessWidget {
  const ListingPriceBlock({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('listing-price'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (listing.pg?.lowest != null)
                const TextSpan(
                  text: 'From ',
                  style: TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              TextSpan(
                text:
                    '₹ ${formatIndianDigits(listing.pg?.lowest ?? listing.rentInr)}',
                style: const TextStyle(
                  color: HomiziColors.logoOrange,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              TextSpan(
                text: listing.pg?.lowest != null
                    ? ' / bed / month'
                    : ' / month',
                style: const TextStyle(
                  color: HomiziColors.muted,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (listing.maintenanceInr > 0) ...[
          const SizedBox(height: 4),
          Text(
            homiziText(
              context,
              '+ Maintenance ${formatInr(listing.maintenanceInr)}',
            ),
            style: const TextStyle(
              color: HomiziColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

/// PG terms: price per sharing, meals, who it is for, curfew and rules.
class ListingPgDetails extends StatelessWidget {
  const ListingPgDetails({required this.pg, super.key});

  final ListingPg pg;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (pg.single != null) ('Single sharing', '${formatInr(pg.single!)}/mo'),
      if (pg.double != null) ('Double sharing', '${formatInr(pg.double!)}/mo'),
      if (pg.triple != null) ('Triple sharing', '${formatInr(pg.triple!)}/mo'),
      if (pg.mealsLabel.isNotEmpty) ('Meals', pg.mealsLabel),
      if (pg.genderLabel.isNotEmpty) ('For', pg.genderLabel),
      if (pg.curfew.isNotEmpty) ('Gate closes', pg.curfew),
    ];
    return HandoffSection(
      sectionKey: const Key('listing-pg-details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(homiziText(context, 'PG details'), style: handoffSectionTitle),
          const SizedBox(height: 10),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      homiziText(context, row.$1),
                      style: const TextStyle(color: HomiziColors.muted),
                    ),
                  ),
                  Text(
                    homiziText(context, row.$2),
                    style: const TextStyle(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          if (pg.rules.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              homiziText(context, 'House rules'),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              pg.rules,
              key: const Key('listing-pg-rules'),
              style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}

class ListingSpecRow extends StatelessWidget {
  const ListingSpecRow({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final area = listing.areaSqft;
    final tiles = <(IconData, String, String, Key)>[
      if (listing.bhkLabel.isNotEmpty)
        (
          Icons.bed_outlined,
          listing.bhkLabel,
          listing.pg != null || listing.propertyType == 'pg' ? 'Type' : 'BHK',
          const Key('listing-spec-bhk'),
        ),
      if (listing.furnishing.trim().isNotEmpty)
        (
          Icons.chair_outlined,
          listing.furnishingLabel,
          'Furnished',
          const Key('listing-spec-furnishing'),
        ),
      (
        Icons.bathtub_outlined,
        listingBathsValue(listing),
        'Baths',
        const Key('listing-spec-baths'),
      ),
      (
        Icons.square_foot,
        area == null || area <= 0 ? '—' : formatSqft(area),
        'sq ft',
        const Key('listing-spec-area'),
      ),
    ];
    return Row(
      key: const Key('listing-specs'),
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _SpecTile(
              icon: tiles[i].$1,
              value: tiles[i].$2,
              caption: tiles[i].$3,
              tileKey: tiles[i].$4,
            ),
          ),
        ],
      ],
    );
  }
}

class _SpecTile extends StatelessWidget {
  const _SpecTile({
    required this.icon,
    required this.value,
    required this.caption,
    required this.tileKey,
  });

  final IconData icon;
  final String value;
  final String caption;
  final Key tileKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: tileKey,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: HomiziColors.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, color: HomiziColors.logoOrange, size: 22),
          const SizedBox(height: 6),
          Text(
            homiziText(context, value),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            homiziText(context, caption),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: HomiziColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class ListingAmenityGrid extends StatelessWidget {
  const ListingAmenityGrid({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final tiles = amenityTiles(listing);
    return Column(
      key: const Key('listing-amenities'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Amenities'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        if (tiles.isEmpty)
          Text(
            homiziText(context, 'No amenities listed'),
            style: const TextStyle(color: HomiziColors.muted),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 560 ? 6 : 3;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: tiles.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                ),
                itemBuilder: (context, index) {
                  final tile = tiles[index];
                  return DecoratedBox(
                    key: Key('amenity-${tile.$2}'),
                    decoration: BoxDecoration(
                      color: HomiziColors.soft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(tile.$1, color: HomiziColors.logoOrange),
                          const SizedBox(height: 6),
                          Text(
                            homiziText(context, tile.$2),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: HomiziColors.ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

/// Icon and a short label for each amenity the home actually has.
List<(IconData, String)> amenityTiles(Listing listing) {
  final seen = <String>{};
  final tiles = <(IconData, String)>[];
  void add(String raw) {
    final label = amenityDisplayLabel(raw);
    final key = label.toLowerCase();
    if (key.isEmpty || !seen.add(key)) {
      return;
    }
    tiles.add((amenityIcon(label), label));
  }

  for (final amenity in listing.amenities) {
    add(amenity);
  }
  if (listing.parking) {
    add('Parking');
  }
  if (listing.petsAllowed) {
    add('Pets allowed');
  }
  if (listing.gatedSociety) {
    add('Security');
  }
  if (tiles.isEmpty) {
    for (final fallback in const ['Wi-Fi', 'Lift', 'Power Backup', 'Parking']) {
      add(fallback);
    }
  }
  const order = ['Wi-Fi', 'AC', 'Lift', 'Parking', 'Gym', 'Power Backup'];
  tiles.sort((a, b) {
    final left = order.indexOf(a.$2);
    final right = order.indexOf(b.$2);
    if (left == -1 && right == -1) {
      return a.$2.compareTo(b.$2);
    }
    if (left == -1) {
      return 1;
    }
    if (right == -1) {
      return -1;
    }
    return left.compareTo(right);
  });
  return tiles;
}

String amenityDisplayLabel(String raw) {
  final key = raw.trim().toLowerCase();
  if (key == 'wifi' || key == 'wi-fi' || key == 'wi fi') {
    return 'Wi-Fi';
  }
  if (key == 'ac' ||
      key == 'air conditioning' ||
      key.contains('air condition')) {
    return 'AC';
  }
  if (key == 'power backup') {
    return 'Power Backup';
  }
  if (key == 'parking' || key == 'covered parking') {
    return 'Parking';
  }
  if (key == 'gym' || key.contains('fitness')) {
    return 'Gym';
  }
  return raw.trim();
}

IconData amenityIcon(String label) {
  final key = label.toLowerCase();
  if (key.contains('wi-fi') || key.contains('wifi')) {
    return Icons.wifi;
  }
  if (key == 'ac' || key.contains('air')) {
    return Icons.ac_unit;
  }
  if (key.contains('lift') || key.contains('elevator')) {
    return Icons.elevator;
  }
  if (key.contains('parking')) {
    return Icons.local_parking;
  }
  if (key.contains('gym') || key.contains('fitness')) {
    return Icons.fitness_center;
  }
  if (key.contains('power')) {
    return Icons.bolt;
  }
  if (key.contains('wash')) {
    return Icons.local_laundry_service;
  }
  if (key.contains('balcony')) {
    return Icons.balcony;
  }
  if (key.contains('security')) {
    return Icons.security;
  }
  if (key.contains('water')) {
    return Icons.water_drop;
  }
  if (key.contains('kitchen')) {
    return Icons.kitchen;
  }
  return Icons.check_circle_outline;
}

typedef CommuteMeasured = void Function(int? minutes, int? maxMinutes);

class ListingPlaceCards extends StatelessWidget {
  const ListingPlaceCards({
    required this.listing,
    required this.point,
    required this.onCommute,
    super.key,
  });

  final Listing listing;
  final GeoPoint? point;
  final CommuteMeasured onCommute;

  @override
  Widget build(BuildContext context) {
    // Redesign 2026-12: two full-width cards, each led by its map.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListingOfficeCommute(
          point: point,
          place: listingPlaceLine(listing.locality, listing.city),
          onMeasured: onCommute,
        ),
        const SizedBox(height: 12),
        ListingNearbyMini(listing: listing, point: point),
      ],
    );
  }
}

class ListingOfficeCommute extends ConsumerStatefulWidget {
  const ListingOfficeCommute({
    required this.point,
    required this.place,
    required this.onMeasured,
    super.key,
  });

  final GeoPoint? point;
  final String place;
  final CommuteMeasured onMeasured;

  @override
  ConsumerState<ListingOfficeCommute> createState() =>
      _ListingOfficeCommuteState();
}

class _ListingOfficeCommuteState extends ConsumerState<ListingOfficeCommute> {
  OfficeLocation? _office;
  String _company = '';
  String? _line;
  int? _carMinutes;
  var _waiting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void didUpdateWidget(covariant ListingOfficeCommute oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.point?.latitude != widget.point?.latitude ||
        oldWidget.point?.longitude != widget.point?.longitude) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    try {
      await ref.read(officeRepositoryProvider).load();
    } on Object {
      // Tests and a missing store keep the add-office prompt.
    }
    if (!mounted) {
      return;
    }
    final office = ref.read(officeRepositoryProvider).primary;
    final tenant = await RegistrationRepository.ownTenant();
    final company = tenant?['organisation_name']?.toString().trim() ?? '';
    final point = widget.point;
    if (office == null || !office.hasCoordinates || point == null) {
      setState(() {
        _office = office;
        _company = company;
        _line = null;
        _carMinutes = null;
        _waiting = false;
      });
      widget.onMeasured(null, office?.maxCommuteMinutes);
      return;
    }
    setState(() {
      _office = office;
      _company = company;
      _waiting = true;
    });
    // Web: LocationService.commute calls Maps JavaScript DistanceMatrixService.
    // A referrer-restricted key rejects the legacy Distance Matrix REST URL.
    final estimate = await ref
        .read(locationServiceProvider)
        .commute(
          origin: office.endpoint,
          destination: PlaceEndpoint(
            label: widget.place,
            latitude: point.latitude,
            longitude: point.longitude,
          ),
          // The way they said they travel at sign-up.
          mode: office.transport,
        );
    if (!mounted) {
      return;
    }
    final seconds = estimate.durationSeconds;
    final minutes = estimate.available && seconds != null && seconds > 0
        ? (seconds / 60).round()
        : null;
    setState(() {
      _line = formatOfficeCommute(estimate);
      _carMinutes = minutes != null && minutes > 0 ? minutes : null;
      _waiting = false;
    });
    widget.onMeasured(
      minutes != null && minutes > 0 ? minutes : null,
      office.maxCommuteMinutes,
    );
  }

  Future<void> _addOffice() async {
    await context.push(RoutePaths.office);
    if (!mounted) {
      return;
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(officeRevisionProvider, (previous, next) {
      unawaited(_refresh());
    });
    final office = _office ?? ref.watch(officeRepositoryProvider).primary;
    final canMeasure = office != null && office.hasCoordinates;
    return Container(
      key: const Key('listing-office-commute'),
      padding: const EdgeInsets.all(12),
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, 'Commute to your office'),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: HomiziColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 16.5,
            ),
          ),
          const SizedBox(height: 8),
          if (canMeasure && widget.point != null) ...[
            Text(
              workplaceLine(officeLabel: office.label, company: _company),
              key: const Key('listing-saved-office'),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            _measuredLine(context, office.transport),
            const SizedBox(height: 8),
            CommuteRouteMap(
              mapsApiKey: ref.watch(appConfigProvider).mapsApiKey,
              home: GeoFix(
                latitude: widget.point!.latitude,
                longitude: widget.point!.longitude,
              ),
              office: GeoFix(
                latitude: office.latitude!,
                longitude: office.longitude!,
              ),
              carMinutes: _carMinutes,
            ),
          ] else
            Row(
              children: [
                const Icon(
                  Icons.directions_car_outlined,
                  color: HomiziColors.logoOrange,
                  size: 20,
                ),
                const SizedBox(width: 6),
                Expanded(child: _commuteBody(context, canMeasure)),
              ],
            ),
        ],
      ),
    );
  }

  /// "18 min (5.8 km) by Two Wheeler" from the office to this home.
  Widget _measuredLine(BuildContext context, TransportMode mode) {
    if (_waiting) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    final line = _line;
    final measured = line != null && line != distanceUnavailableLabel;
    return Row(
      children: [
        Icon(
          switch (mode) {
            TransportMode.twoWheeler => Icons.two_wheeler,
            TransportMode.publicTransport => Icons.directions_transit_outlined,
            TransportMode.walk => Icons.directions_walk,
            TransportMode.car => Icons.directions_car_outlined,
          },
          color: HomiziColors.logoOrange,
          size: 18,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            measured
                ? '${homiziText(context, line)} · ${homiziText(context, mode.label)}'
                : homiziText(context, line ?? distanceUnavailableLabel),
            key: const Key('listing-office-minutes'),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _commuteBody(BuildContext context, bool canMeasure) {
    final saved = _office ?? ref.read(officeRepositoryProvider).primary;
    if (!canMeasure && saved != null && saved.label.trim().isNotEmpty) {
      // A saved office with no map point cannot give a travel time. Say so
      // and offer the fix, instead of a box with only the office name.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            saved.label.trim(),
            key: const Key('listing-saved-office'),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextButton(
            key: const Key('listing-pin-office'),
            style: TextButton.styleFrom(
              foregroundColor: HomiziColors.primary,
              padding: EdgeInsets.zero,
              minimumSize: const Size(48, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => unawaited(_addOffice()),
            child: Text(
              homiziText(context, 'Pin it on the map for travel time'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    }
    if (!canMeasure) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const Key('listing-add-office'),
          style: TextButton.styleFrom(
            foregroundColor: HomiziColors.primary,
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => unawaited(_addOffice()),
          child: Text(
            homiziText(context, 'Add office'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      );
    }
    if (_waiting) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return Text(
      homiziText(context, _line ?? distanceUnavailableLabel),
      key: const Key('listing-office-minutes'),
      style: const TextStyle(
        color: HomiziColors.ink,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class ListingNearbyMini extends ConsumerStatefulWidget {
  const ListingNearbyMini({
    required this.listing,
    required this.point,
    super.key,
  });

  final Listing listing;
  final GeoPoint? point;

  @override
  ConsumerState<ListingNearbyMini> createState() => _ListingNearbyMiniState();
}

class _ListingNearbyMiniState extends ConsumerState<ListingNearbyMini> {
  List<NearbyCommuteRow> _rows = const [];

  @override
  void initState() {
    super.initState();
    final cached = ref
        .read(nearbyPlacesServiceProvider)
        .peek(
          cacheKey: widget.listing.id,
          latitude: widget.point?.latitude,
          longitude: widget.point?.longitude,
        );
    _rows = cached ?? const [];
    if (cached == null) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final rows = await ref
        .read(nearbyPlacesServiceProvider)
        .load(
          cacheKey: widget.listing.id,
          city: widget.listing.city,
          locality: widget.listing.locality,
          latitude: widget.point?.latitude,
          longitude: widget.point?.longitude,
        );
    if (!mounted) {
      return;
    }
    setState(() => _rows = rows);
  }

  void _open() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NearbyPlacesPage(
          cacheKey: widget.listing.id,
          city: widget.listing.city,
          locality: widget.listing.locality,
          latitude: widget.point?.latitude,
          longitude: widget.point?.longitude,
          listing: widget.listing,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Nothing measured yet: hide the section rather than show guesses.
    if (_rows.isEmpty) {
      return const SizedBox.shrink();
    }
    final picks = _nearbyPicks(_rows);
    return Material(
      color: HomiziColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: HomiziColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('listing-nearby-places'),
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ListingAreaMap(
                  listing: widget.listing,
                  height: 150,
                  showPin: true,
                  showCaption: false,
                  interactive: false,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                homiziText(context, 'Nearby Places'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 16.5,
                ),
              ),
              const SizedBox(height: 8),
              if (picks.isEmpty)
                Text(
                  homiziText(context, 'Looking up places…'),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 12,
                  ),
                )
              else
                for (final row in picks) _NearbyPlaceRow(row: row),
            ],
          ),
        ),
      ),
    );
  }
}

List<NearbyCommuteRow> _nearbyPicks(List<NearbyCommuteRow> rows) {
  const wanted = [
    'metro',
    'train',
    'mall',
    'hospital',
    'school',
    'bus',
    'supermarket',
    'park',
    'atm',
    'gym',
  ];
  final picks = <NearbyCommuteRow>[];
  for (final kind in wanted) {
    for (final row in rows) {
      if (row.kind == kind && (row.km != null || row.name.trim().isNotEmpty)) {
        picks.add(row);
        break;
      }
    }
  }
  if (picks.isNotEmpty) {
    return picks.take(4).toList();
  }
  return rows.take(4).toList();
}

class _NearbyPlaceRow extends StatelessWidget {
  const _NearbyPlaceRow({required this.row});

  final NearbyCommuteRow row;

  @override
  Widget build(BuildContext context) {
    final km = row.km;
    final drive = row.minutes ?? (km == null ? null : travelMinutes(km, 28));
    final walk = km == null ? null : travelMinutes(km, 4.8);
    final time = [
      if (walk != null) 'Walk $walk min',
      if (drive != null) 'Drive $drive min',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.soft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              if (NearbyArt.kinds.contains(row.kind))
                NearbyArt(kind: row.kind, size: 28)
              else
                Icon(
                  _nearbyIcon(row.kind),
                  size: 16,
                  color: HomiziColors.logoOrange,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    row.name.trim().isEmpty ? _nearbyShort(row.kind) : row.name,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              if (row.kmLabel.isNotEmpty)
                Text(
                  row.kmLabel,
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              if (time.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    homiziText(context, time),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HomiziColors.inkSoft,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

IconData _nearbyIcon(String kind) {
  return switch (kind) {
    'metro' => Icons.subway,
    'train' => Icons.train,
    'mall' => Icons.shopping_bag_outlined,
    'hospital' => Icons.local_hospital_outlined,
    'school' => Icons.school_outlined,
    'bus' => Icons.directions_bus_outlined,
    'supermarket' => Icons.local_grocery_store_outlined,
    'park' => Icons.park_outlined,
    'atm' || 'bank' => Icons.account_balance_outlined,
    'gym' => Icons.fitness_center,
    _ => Icons.place_outlined,
  };
}

String _nearbyShort(String kind) {
  return switch (kind) {
    'metro' => 'Metro',
    'mall' => 'Mall',
    'hospital' => 'Hospital',
    'train' => 'Train',
    'bus' => 'Bus',
    'airport' => 'Airport',
    'supermarket' => 'Grocery',
    'movie' => 'Cinema',
    'gym' => 'Gym',
    _ => nearbyKindLabel(kind),
  };
}

class ListingHostRow extends ConsumerWidget {
  const ListingHostRow({
    required this.listing,
    required this.verifiedHost,
    required this.replyLabel,
    super.key,
  });

  final Listing listing;
  final bool verifiedHost;
  final String? replyLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The host's real count of live homes from the database. Nothing is shown
    // while it is unknown.
    final count = ref
        .watch(hostListingCountProvider(listing.hostUserId))
        .asData
        ?.value;
    final listingsWord = count == 1 ? 'Listing' : 'Listings';
    final kind = listing.hostKind.trim();
    final meta = [
      if (kind.isNotEmpty && kind != 'Host') kind,
      if (count != null && count > 0) '$count $listingsWord',
    ].join(' • ');
    return Column(
      key: const Key('listing-host'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Hero(
              tag: hostAvatarHeroTag(listing.hostUserId),
              child: HostAvatar(
                name: listing.hostDisplayName,
                photoRef: listing.hostAvatarUrl,
                radius: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          homiziText(context, listing.hostDisplayName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: HomiziColors.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PosterKindBadge(kind: listingPosterKind(listing)),
                    ],
                  ),
                  // Only a real status shows. There is no "pending" record to
                  // read, so an unverified host shows no badge.
                  if (verifiedHost) ...[
                    const SizedBox(height: 4),
                    const _VerifiedHostBadge(),
                  ],
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      homiziText(context, meta),
                      key: const Key('listing-host-meta'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HomiziColors.muted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            key: const Key('listing-view-profile'),
            style: OutlinedButton.styleFrom(
              foregroundColor: HomiziColors.ink,
              backgroundColor: HomiziColors.white,
              side: const BorderSide(color: HomiziColors.line),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(48, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => openHostPublicProfile(context, listing),
            child: Text(
              homiziText(context, 'View Profile >'),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
        if (engineShowsDetail(EngineDetail.hostBusinessDetails) &&
            listing.hostOccupation.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            homiziText(context, listing.hostOccupation),
            style: const TextStyle(color: HomiziColors.inkSoft),
          ),
        ],
        if (engineShowsDetail(EngineDetail.hostBusinessDetails) &&
            replyLabel != null) ...[
          const SizedBox(height: 8),
          Text(
            homiziText(context, replyLabel!),
            key: const Key('owner-reply-badge'),
            style: const TextStyle(color: HomiziColors.inkSoft),
          ),
        ],
      ],
    );
  }
}

class _VerifiedHostBadge extends StatelessWidget {
  const _VerifiedHostBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('listing-verified-host'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: HomiziColors.success,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, size: 14, color: HomiziColors.onSuccess),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              homiziText(context, 'Verified Host'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: HomiziColors.onSuccess,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ListingWhyMatch extends ConsumerStatefulWidget {
  const ListingWhyMatch({required this.listing, super.key});

  final Listing listing;

  @override
  ConsumerState<ListingWhyMatch> createState() => _ListingWhyMatchState();
}

class _ListingWhyMatchState extends ConsumerState<ListingWhyMatch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  )..forward();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fit = watchListingFit(ref, widget.listing.id);
    final factors = fit?.factors ?? const <FitFactor>[];
    return Material(
      color: HomiziColors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        key: const Key('listing-why-match'),
        borderRadius: BorderRadius.circular(24),
        onTap: fit == null || !fit.hasScore
            ? null
            : () => showWhyThisMatch(context, fit),
        child: Semantics(
          label: widget.listing.title,
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: HomiziColors.line),
              boxShadow: const [
                BoxShadow(
                  color: HomiziColors.shadow,
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: FadeTransition(
              opacity: CurvedAnimation(parent: _motion, curve: Curves.easeOut),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ListingFitBadge(
                        listingId: widget.listing.id,
                        compact: false,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          homiziText(context, 'Why this matches?'),
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            color: HomiziColors.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Column(
                    key: const Key('why-match-icons'),
                    children: [
                      for (final factor in factors) FactorRow(factor: factor),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    homiziText(context, fit?.summaryLine ?? ''),
                    key: const Key('why-match-summary'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      color: HomiziColors.inkSoft,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ListingActionBar extends StatelessWidget {
  const ListingActionBar({
    required this.saved,
    required this.busy,
    required this.note,
    required this.onSkip,
    required this.onSave,
    required this.onInterested,
    this.price,
    this.deposit,
    this.interestSent = false,
    super.key,
  });

  /// The like is saved on the server. The button says so and stays off.
  final bool interestSent;
  final bool saved;
  final bool busy;
  final String? note;
  final String? price;
  final String? deposit;
  final VoidCallback? onSkip;
  final VoidCallback? onSave;
  final VoidCallback? onInterested;

  @override
  Widget build(BuildContext context) {
    final hasPrice = (price ?? '').trim().isNotEmpty;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: GlassSurface(
          key: const Key('listing-action-bar'),
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note != null) ...[
                Text(
                  homiziText(context, note!),
                  key: const Key('interest-note'),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  if (hasPrice)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                text: price,
                                children: [
                                  TextSpan(
                                    text: homiziText(context, ' /month'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: HomiziColors.inkSoft,
                                    ),
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: HomiziColors.ink,
                              ),
                            ),
                          ),
                          if ((deposit ?? '').isNotEmpty)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                homiziText(context, deposit!),
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: HomiziColors.inkSoft,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  // Save lives on the photo; the bar keeps text buttons
                  // only (UI kit, Dec 2026).
                  OutlinedButton(
                    key: const Key('listing-skip'),
                    onPressed: busy ? null : onSkip,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      foregroundColor: HomiziColors.ink,
                      side: const BorderSide(color: HomiziColors.hairline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(homiziText(context, 'Skip')),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    flex: hasPrice ? 0 : 1,
                    child: _InterestButton(
                      busy: busy,
                      sent: interestSent,
                      onPressed: busy || interestSent ? null : onInterested,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InterestButton extends StatelessWidget {
  const _InterestButton({
    required this.busy,
    required this.onPressed,
    this.sent = false,
  });

  final bool busy;
  final bool sent;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = busy
        ? 'Saving…'
        : sent
        ? 'Interest sent'
        : "I'm Interested";
    return Opacity(
      opacity: onPressed == null && !sent ? 0.5 : 1,
      child: Material(
        color: HomiziColors.clear,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('interested-button'),
          onTap: onPressed,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [HomiziColors.accent, HomiziColors.accent],
              ),
            ),
            child: SizedBox(
              height: 48,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          homiziText(context, label),
                          style: const TextStyle(
                            color: HomiziColors.onPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        if (!busy) ...[
                          const SizedBox(width: 6),
                          Icon(
                            sent ? Icons.check_circle : Icons.arrow_forward,
                            size: 18,
                            color: HomiziColors.onPrimary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
